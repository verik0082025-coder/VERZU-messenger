-- VERZU Messenger: username discovery and safe direct-chat creation.
alter table public.profiles
  add column if not exists username text;

create unique index if not exists profiles_username_lower_unique
  on public.profiles (lower(username))
  where username is not null;

create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $body$
declare
  chosen_username text;
begin
  chosen_username := lower(regexp_replace(
    coalesce(
      nullif(new.raw_user_meta_data ->> 'username', ''),
      split_part(coalesce(new.email, ''), '@', 1),
      'verzu'
    ),
    '[^a-zA-Z0-9_]', '', 'g'
  ));
  if chosen_username = '' then
    chosen_username := 'verzu';
  end if;

  insert into public.profiles (id, display_name, username)
  values (
    new.id,
    coalesce(nullif(new.raw_user_meta_data ->> 'display_name', ''),
             nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
             'VERZU user'),
    chosen_username || '_' || substr(replace(new.id::text, '-', ''), 1, 5)
  )
  on conflict (id) do nothing;
  return new;
end;
$body$;

create or replace function public.create_direct_conversation(target_username text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $body$
declare
  current_user_id uuid := auth.uid();
  target_user_id uuid;
  new_conversation_id uuid;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;

  select p.id into target_user_id
  from public.profiles p
  where lower(p.username) = lower(trim(target_username))
    and p.id <> current_user_id
  limit 1;

  if target_user_id is null then
    raise exception 'Пользователь с таким username не найден';
  end if;

  select c.id into new_conversation_id
  from public.conversations c
  where c.kind = 'direct'
    and exists (
      select 1 from public.conversation_members a
      where a.conversation_id = c.id and a.user_id = current_user_id
    )
    and exists (
      select 1 from public.conversation_members b
      where b.conversation_id = c.id and b.user_id = target_user_id
    )
  limit 1;

  if new_conversation_id is not null then
    return new_conversation_id;
  end if;

  insert into public.conversations(kind, created_by)
  values ('direct', current_user_id)
  returning id into new_conversation_id;

  insert into public.conversation_members(conversation_id, user_id)
  values
    (new_conversation_id, current_user_id),
    (new_conversation_id, target_user_id);

  return new_conversation_id;
end;
$body$;

revoke all on function public.create_direct_conversation(text) from public;
grant execute on function public.create_direct_conversation(text) to authenticated;
