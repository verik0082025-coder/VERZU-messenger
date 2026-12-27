-- VERZU Messenger: safe group conversation creation.
create or replace function private.create_group_conversation(
  p_title text,
  p_usernames text[]
)
returns uuid
language plpgsql
security definer
set search_path = ''
as $body$
declare
  current_user_id uuid := auth.uid();
  clean_title text := trim(coalesce(p_title, ''));
  target_ids uuid[];
  requested_count integer;
  new_conversation_id uuid;
begin
  if current_user_id is null then
    raise exception 'Authentication required';
  end if;
  if char_length(clean_title) < 2 or char_length(clean_title) > 80 then
    raise exception 'Название группы должно содержать от 2 до 80 символов';
  end if;
  if coalesce(array_length(p_usernames, 1), 0) < 1 then
    raise exception 'Добавь хотя бы одного участника';
  end if;

  select count(distinct lower(trim(u)))
    into requested_count
  from unnest(p_usernames) as u
  where trim(u) <> '';

  select array_agg(distinct p.id)
    into target_ids
  from public.profiles p
  where lower(p.username) in (
    select distinct lower(trim(u))
    from unnest(p_usernames) as u
    where trim(u) <> ''
  )
  and p.id <> current_user_id;

  if coalesce(array_length(target_ids, 1), 0) <> requested_count then
    raise exception 'Один или несколько VERZU username не найдены';
  end if;

  insert into public.conversations(kind, title, created_by)
  values ('group', clean_title, current_user_id)
  returning id into new_conversation_id;

  insert into public.conversation_members(conversation_id, user_id)
  select new_conversation_id, current_user_id
  union all
  select new_conversation_id, unnest(target_ids);

  return new_conversation_id;
end;
$body$;

revoke all on function private.create_group_conversation(text, text[]) from public;
grant execute on function private.create_group_conversation(text, text[]) to authenticated;

create or replace function public.create_group_conversation(
  p_title text,
  p_usernames text[]
)
returns uuid
language sql
security invoker
set search_path = ''
as $body$
  select private.create_group_conversation(p_title, p_usernames);
$body$;

revoke all on function public.create_group_conversation(text, text[]) from public;
grant execute on function public.create_group_conversation(text, text[]) to authenticated;
