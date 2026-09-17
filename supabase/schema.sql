-- ============================================================================
-- TMessage · Supabase schema (v2 — public.users: phone + username + email)
-- Run in: Dashboard -> SQL Editor -> (paste) -> Run
--
-- public.users — профиль мессенджера (1:1 с auth.users):
--   id         uuid  == auth.users.id (заполняет приложение после OTP)
--   phone      текст, уникальный
--   name       отображаемое имя
--   username   @ник, уникальный, латиница/цифры/«_»
--   bio        «о себе» (необязательно)
--   email      почта — привязывается ПОЖЕЛАНИЮ, позже ('' по умолчанию)
--   created_at время создания
--
-- NOTE on phone login (dashboard, not SQL):
--   Authentication -> Providers -> Phone -> enable (SMS via Twilio/Vonage etc.)
--   That handles real SMS OTP codes. This SQL only covers data tables.
-- ============================================================================

create table if not exists public.users (
  id         uuid primary key references auth.users (id) on delete cascade,
  phone      text not null,
  name       text not null default '',
  username   text unique,
  bio        text not null default '',
  email      text not null default '',   -- привязка почты — по желанию, позже
  created_at timestamptz not null default now(),
  constraint username_format check (username is null or username ~ '^[a-z0-9_]{5,32}$')
);

-- быстрые выборки: по номеру и по @ник
create unique index if not exists idx_users_phone    on public.users (phone);
create index        if not exists idx_users_username on public.users (username);

-- chats
create table if not exists public.chats (
  id          uuid primary key default gen_random_uuid(),
  name        text not null default '',
  is_group    boolean not null default false,
  created_by  uuid references public.users (id) on delete set null,
  created_at  timestamptz not null default now()
);

-- chat_members: кто состоит в чате
create table if not exists public.chat_members (
  chat_id   uuid not null references public.chats (id) on delete cascade,
  user_id   uuid not null references public.users (id) on delete cascade,
  joined_at timestamptz not null default now(),
  primary key (chat_id, user_id)
);

-- messages
create table if not exists public.messages (
  id         uuid primary key default gen_random_uuid(),
  chat_id    uuid not null references public.chats (id) on delete cascade,
  sender_id  uuid not null references public.users (id) on delete cascade,
  body       text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists idx_messages_chat_created on public.messages (chat_id, created_at desc);

-- ============================================================================
-- Row Level Security
-- ============================================================================

alter table public.users      enable row level security;
alter table public.chats      enable row level security;
alter table public.chat_members enable row level security;
alter table public.messages   enable row level security;

-- users: читать может любой авторизованный (нужно для поиска по @ник),
-- вставить — только СВОЮ строку, обновить — только СВОЮ строку.
drop policy if exists "users_select" on public.users;
create policy "users_select" on public.users
  for select using (auth.uid() is not null);

drop policy if exists "users_insert_own" on public.users;
create policy "users_insert_own" on public.users
  for insert with check (auth.uid() = id);

drop policy if exists "users_update_own" on public.users;
create policy "users_update_own" on public.users
  for update using (auth.uid() = id);

-- chats: участники видят чат; любой авторизованный может создать новый
drop policy if exists "chats_select_member" on public.chats;
create policy "chats_select_member" on public.chats
  for select using (
    exists (select 1 from public.chat_members m where m.chat_id = chats.id and m.user_id = auth.uid())
  );

drop policy if exists "chats_insert" on public.chats;
create policy "chats_insert" on public.chats
  for insert with check (auth.uid() is not null);

-- chat_members
drop policy if exists "members_select" on public.chat_members;
create policy "members_select" on public.chat_members
  for select using (
    exists (select 1 from public.chat_members me where me.chat_id = chat_members.chat_id and me.user_id = auth.uid())
  );

drop policy if exists "members_insert" on public.chat_members;
create policy "members_insert" on public.chat_members
  for insert with check (auth.uid() is not null);

-- messages: читать и писать могут только участники чата
drop policy if exists "messages_select_member" on public.messages;
create policy "messages_select_member" on public.messages
  for select using (
    exists (select 1 from public.chat_members m where m.chat_id = messages.chat_id and m.user_id = auth.uid())
  );

drop policy if exists "messages_insert_member" on public.messages;
create policy "messages_insert_member" on public.messages
  for insert with check (
    auth.uid() is not null and
    exists (select 1 from public.chat_members m where m.chat_id = messages.chat_id and m.user_id = auth.uid())
  );

-- Realtime для сообщений: Database -> Publications -> добавить таблицу messages.
