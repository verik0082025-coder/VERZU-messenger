-- Add a direct PostgREST relationship for conversation member profiles.
alter table public.conversation_members
  add constraint conversation_members_profile_fkey
  foreign key (user_id) references public.profiles(id) on delete cascade;

-- Backfill profiles for accounts that existed before the profile trigger.
insert into public.profiles (id, display_name, username)
select
  u.id,
  coalesce(
    nullif(u.raw_user_meta_data ->> 'display_name', ''),
    nullif(split_part(coalesce(u.email, ''), '@', 1), ''),
    'VERZU user'
  ),
  lower(regexp_replace(
    coalesce(nullif(split_part(coalesce(u.email, ''), '@', 1), ''), 'verzu'),
    '[^a-zA-Z0-9_]', '', 'g'
  )) || '_' || substr(replace(u.id::text, '-', ''), 1, 5)
from auth.users u
on conflict (id) do nothing;
