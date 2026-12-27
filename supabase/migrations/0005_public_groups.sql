-- VERZU Messenger: discoverable public groups with server-side developer-code verification.
alter table public.conversations
  add column if not exists is_discoverable boolean not null default false;

create index if not exists idx_public_group_directory
  on public.conversations (created_at desc)
  where kind = 'group' and is_discoverable = true;

create table if not exists private.developer_access (
  singleton boolean primary key default true check (singleton),
  code_sha256 text not null
);

revoke all on private.developer_access from public, anon, authenticated;
insert into private.developer_access(singleton, code_sha256)
values (true, 'b49ef7228bfc4e83742fc6e06c59f8eb19d18ad7c99f00a09ad7305282452128')
on conflict (singleton) do update
set code_sha256 = excluded.code_sha256;

drop policy if exists "Anyone can discover public groups" on public.conversations;
create policy "Anyone can discover public groups"
on public.conversations for select to authenticated
using (kind = 'group' and is_discoverable = true);

create or replace function private.create_public_group(
  p_title text,
  p_code text
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $body$
declare
  current_user_id uuid := auth.uid();
  clean_title text := trim(coalesce(p_title, ''));
  expected_hash text;
  new_conversation_id uuid;
begin
  if current_user_id is null then
    raise exception 'Сначала войди в VERZU';
  end if;
  if char_length(clean_title) < 2 or char_length(clean_title) > 80 then
    raise exception 'Название группы должно содержать от 2 до 80 символов';
  end if;

  select d.code_sha256 into expected_hash
  from private.developer_access d
  where d.singleton = true;

  if expected_hash is null
     or encode(extensions.digest(convert_to(coalesce(p_code, ''), 'UTF8'), 'sha256'), 'hex') <> expected_hash then
    raise exception 'Неверный код разработчика';
  end if;

  insert into public.conversations(kind, title, created_by, is_discoverable)
  values ('group', clean_title, current_user_id, true)
  returning id into new_conversation_id;

  insert into public.conversation_members(conversation_id, user_id)
  values (new_conversation_id, current_user_id);

  return new_conversation_id;
end;
$body$;

revoke all on function private.create_public_group(text, text) from public, anon;
grant execute on function private.create_public_group(text, text) to authenticated;

create or replace function public.create_public_group(
  p_title text,
  p_code text
)
returns uuid
language sql
security invoker
set search_path = ''
as $body$
  select private.create_public_group(p_title, p_code);
$body$;

revoke all on function public.create_public_group(text, text) from public, anon;
grant execute on function public.create_public_group(text, text) to authenticated;

create or replace function private.join_public_group(p_conversation_id uuid)
returns void
language plpgsql
security definer
set search_path = ''
as $body$
declare
  current_user_id uuid := auth.uid();
begin
  if current_user_id is null then
    raise exception 'Сначала войди в VERZU';
  end if;

  if not exists (
    select 1
    from public.conversations c
    where c.id = p_conversation_id
      and c.kind = 'group'
      and c.is_discoverable = true
  ) then
    raise exception 'Эта открытая группа не найдена';
  end if;

  insert into public.conversation_members(conversation_id, user_id)
  values (p_conversation_id, current_user_id)
  on conflict (conversation_id, user_id) do nothing;
end;
$body$;

revoke all on function private.join_public_group(uuid) from public, anon;
grant execute on function private.join_public_group(uuid) to authenticated;

create or replace function public.join_public_group(p_conversation_id uuid)
returns void
language sql
security invoker
set search_path = ''
as $body$
  select private.join_public_group(p_conversation_id);
$body$;

revoke all on function public.join_public_group(uuid) from public, anon;
grant execute on function public.join_public_group(uuid) to authenticated;
