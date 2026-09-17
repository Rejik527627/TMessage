-- ============================================================================
-- TMessage · users + права anon (вставить целиком в SQL Editor -> Run)
-- Idempotent: можно выполнять повторно, ничего не сломает.
-- ============================================================================
grant usage on schema public to anon;
grant select, insert, update on all tables in schema public to anon;

-- ----------------------------------------------------------------------------
-- 1) users — профили (регистрация по номеру телефона + @ник)
-- ----------------------------------------------------------------------------
create table if not exists public.users (
  id         uuid primary key default gen_random_uuid(),
  phone      text not null unique,
  name       text not null default '',
  surname    text not null default '',
  username   text unique,
  bio        text not null default '',
  email      text not null default '',
  created_at timestamptz not null default now()
);

create index if not exists idx_users_username on public.users (lower(username));

alter table public.users enable row level security;

drop policy if exists "users_select" on public.users;
create policy "users_select" on public.users for select using (true);

drop policy if exists "users_insert" on public.users;
create policy "users_insert" on public.users for insert with check (true);

drop policy if exists "users_update" on public.users;
create policy "users_update" on public.users for update using (true);

-- ----------------------------------------------------------------------------
-- 2) те же открытые политики для уже существующих таблиц
--    (profiles / chats / chat_members / messages — anon-режим, dev)
-- ----------------------------------------------------------------------------
drop policy if exists "profiles_select" on public.profiles;
create policy "profiles_select" on public.profiles for select using (true);
drop policy if exists "profiles_insert" on public.profiles;
create policy "profiles_insert" on public.profiles for insert with check (true);

drop policy if exists "chats_select" on public.chats;
create policy "chats_select" on public.chats for select using (true);
drop policy if exists "chats_insert" on public.chats;
create policy "chats_insert" on public.chats for insert with check (true);

drop policy if exists "members_select" on public.chat_members;
create policy "members_select" on public.chat_members for select using (true);
drop policy if exists "members_insert" on public.chat_members;
create policy "members_insert" on public.chat_members for insert with check (true);

drop policy if exists "messages_select" on public.messages;
create policy "messages_select" on public.messages for select using (true);
drop policy if exists "messages_insert" on public.messages;
create policy "messages_insert" on public.messages for insert with check (true);

-- ============================================================================
-- TMessage · таблица users (username + телефон)
-- Запусти один раз: Dashboard -> SQL Editor -> вставить -> Run
-- ============================================================================

create table if not exists public.users (
  id          uuid primary key default gen_random_uuid(),
  phone       text not null unique,
  name        text,
  surname     text not null default '' not null default '',
  username    text not null unique,
  bio         text not null default '',
  email       text not null default '',
  created_at  timestamptz not null default now()
);

create index if not exists idx_users_phone on public.users (phone);
create index if not exists idx_users_username on public.users (username);

-- RLS: anon может читать и создавать строки (dev-вход без auth-сессии).
-- Когда включишь Phone-провайдер, можно ужесточить политики по auth.uid().
alter table public.users enable row level security;

drop policy if exists "users_select_all" on public.users;
create policy "users_select_all" on public.users
  for select using (true);

drop policy if exists "users_insert_all" on public.users;
create policy "users_insert_all" on public.users
  for insert with check (true);

drop policy if exists "users_update_own" on public.users;
create policy "users_update_own" on public.users
  for update using (true);
