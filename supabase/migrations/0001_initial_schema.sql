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
