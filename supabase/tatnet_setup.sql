-- VERZU Messenger schema for a NEW TatNet Supabase database.
-- Run this once in the TatNet Studio SQL Editor on an empty database.
-- Keep the existing Supabase project intact. This script creates the schema only;
-- it does not copy existing users, passwords, chats, or messages.


-- ============================================================================
-- supabase/migrations/0001_initial_schema.sql
-- ============================================================================
-- VERZU Messenger initial schema
-- Apply to a NEW, dedicated Supabase project. Do not run on verzu-music.

create extension if not exists pgcrypto;

create schema if not exists private;
revoke all on schema private from public, anon, authenticated;

create table if not exists public.profiles (
  id uuid primary key references auth.users(id) on delete cascade,
  display_name text not null default 'VERZU user',
  username text unique,
  avatar_url text,
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now()
);

create table if not exists public.conversations (
  id uuid primary key default gen_random_uuid(),
  kind text not null check (kind in ('direct', 'group')),
  title text,
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now(),
  last_message_at timestamptz not null default now()
);

create table if not exists public.conversation_members (
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (conversation_id, user_id)
);

create table if not exists public.messages (
  id uuid primary key default gen_random_uuid(),
  conversation_id uuid not null references public.conversations(id) on delete cascade,
  sender_id uuid not null references auth.users(id) on delete restrict,
  body text not null check (char_length(body) between 1 and 10000),
  created_at timestamptz not null default now(),
  edited_at timestamptz,
  deleted_at timestamptz
);

-- Create a profile row automatically after successful sign-up.
create or replace function private.handle_new_user()
returns trigger
language plpgsql
security definer
set search_path = ''
as $body$
begin
  insert into public.profiles (id, display_name)
  values (
    new.id,
    coalesce(
      nullif(new.raw_user_meta_data ->> 'display_name', ''),
      nullif(split_part(coalesce(new.email, ''), '@', 1), ''),
      'VERZU user'
    )
  )
  on conflict (id) do nothing;
  return new;
end;
$body$;

revoke all on function private.handle_new_user() from public;

drop trigger if exists on_auth_user_created on auth.users;
create trigger on_auth_user_created
after insert on auth.users
for each row execute function private.handle_new_user();

create index if not exists idx_members_user on public.conversation_members(user_id, conversation_id);
create index if not exists idx_messages_conversation_created on public.messages(conversation_id, created_at desc);
create index if not exists idx_conversations_last_message on public.conversations(last_message_at desc);

create or replace function private.is_conversation_member(target_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversation_members cm
    where cm.conversation_id = target_id
      and cm.user_id = (select auth.uid())
  );
$$;

create or replace function private.is_conversation_creator(target_id uuid)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select exists (
    select 1
    from public.conversations c
    where c.id = target_id
      and c.created_by = (select auth.uid())
  );
$$;

revoke all on function private.is_conversation_member(uuid) from public;
revoke all on function private.is_conversation_creator(uuid) from public;
grant usage on schema private to authenticated;
grant execute on function private.is_conversation_member(uuid) to authenticated;
grant execute on function private.is_conversation_creator(uuid) to authenticated;

alter table public.profiles enable row level security;
alter table public.conversations enable row level security;
alter table public.conversation_members enable row level security;
alter table public.messages enable row level security;

grant select, insert, update on public.profiles to authenticated;
grant select, insert, update on public.conversations to authenticated;
grant select, insert, delete on public.conversation_members to authenticated;
grant select, insert, update on public.messages to authenticated;

create policy "Profiles are visible to signed-in users"
on public.profiles for select to authenticated using (true);

create policy "Users create their own profile"
on public.profiles for insert to authenticated
with check ((select auth.uid()) = id);

create policy "Users update their own profile"
on public.profiles for update to authenticated
using ((select auth.uid()) = id)
with check ((select auth.uid()) = id);

create policy "Members read their conversations"
on public.conversations for select to authenticated
using (private.is_conversation_member(id));

create policy "Users create conversations"
on public.conversations for insert to authenticated
with check ((select auth.uid()) = created_by);

create policy "Creators update conversations"
on public.conversations for update to authenticated
using ((select auth.uid()) = created_by)
with check ((select auth.uid()) = created_by);

create policy "Members see conversation membership"
on public.conversation_members for select to authenticated
using (private.is_conversation_member(conversation_id));

create policy "Creators add conversation members"
on public.conversation_members for insert to authenticated
with check (private.is_conversation_creator(conversation_id));

create policy "Creators remove conversation members"
on public.conversation_members for delete to authenticated
using (private.is_conversation_creator(conversation_id));

create policy "Members read messages"
on public.messages for select to authenticated
using (private.is_conversation_member(conversation_id));

create policy "Members send as themselves"
on public.messages for insert to authenticated
with check (
  (select auth.uid()) = sender_id
  and private.is_conversation_member(conversation_id)
);

create policy "Senders edit their own messages"
on public.messages for update to authenticated
using (
  (select auth.uid()) = sender_id
  and private.is_conversation_member(conversation_id)
)
with check (
  (select auth.uid()) = sender_id
  and private.is_conversation_member(conversation_id)
);

-- Keep the conversation preview timestamp in sync with new messages.
create or replace function private.bump_conversation_last_message()
returns trigger
language plpgsql
security definer
set search_path = ''
as $$
begin
  update public.conversations
  set last_message_at = new.created_at
  where id = new.conversation_id;
  return new;
end;
$$;

revoke all on function private.bump_conversation_last_message() from public;

drop trigger if exists messages_bump_conversation on public.messages;
create trigger messages_bump_conversation
after insert on public.messages
for each row execute function private.bump_conversation_last_message();

-- Add messages to Realtime publication if not already present.
do $$
begin
  if not exists (
    select 1 from pg_publication_tables
    where pubname = 'supabase_realtime'
      and schemaname = 'public'
      and tablename = 'messages'
  ) then
    alter publication supabase_realtime add table public.messages;
  end if;
end $$;

-- ============================================================================
-- supabase/migrations/0002_usernames_and_direct_chats.sql
-- ============================================================================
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

-- ============================================================================
-- supabase/migrations/0003_profile_relationship_and_backfill.sql
-- ============================================================================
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

-- ============================================================================
-- supabase/migrations/0004_group_conversations.sql
-- ============================================================================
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

-- ============================================================================
-- supabase/migrations/0005_public_groups.sql
-- ============================================================================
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
