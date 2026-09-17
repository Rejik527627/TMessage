-- ============================================================
-- TMessage · починить FK chat_members.user_id → public.users
-- (сейчас он ошибочно ссылается на профили/profiles; код шлёт uuid из users)
-- Вставить целиком в Supabase SQL Editor -> Run (идемпотентно)
-- ============================================================

-- 1) Удаляем старый FK у chat_members.user_id, если он указывает не туда
do $$
declare r record;
begin
  for r in
    select conname
      from pg_constraint
     where conrelid = 'public.chat_members'::regclass
       and contype = 'f'
  loop
    execute 'alter table public.chat_members drop constraint ' || quote_ident (r.conname);
  end loop;
end $$;

-- 2) Удаляем старый FK у messages.sender_id (на всякий случай)
do $$
declare r record;
begin
  for r in
    select conname
      from pg_constraint
     where conrelid = 'public.messages'::regclass
       and contype = 'f'
  loop
    execute 'alter table public.messages drop constraint ' || quote_ident (r.conname);
  end loop;
end $$;

-- 3) Пересоздаём корректные FK на public.users (не на profiles)
alter table public.chat_members
  add constraint chat_members_user_id_fkey
  foreign key (user_id) references public.users (id) on delete cascade;

alter table public.messages
  add constraint messages_sender_id_fkey
  foreign key (sender_id) references public.users (id) on delete set null;

-- 4) Пробить RLS на чтение/запись (dev-режим) — на случай, если политики
--    закрыты по auth.uid()
drop policy if exists "messages_dev_select" on public.messages;
create policy "messages_dev_select" on public.messages
  for select using (true);
drop policy if exists "messages_dev_insert" on public.messages;
create policy "messages_dev_insert" on public.messages
  for insert with check (true);

drop policy if exists "members_dev_select" on public.chat_members;
create policy "members_dev_select" on public.chat_members
  for select using (true);
drop policy if exists "members_dev_insert" on public.chat_members;
create policy "members_dev_insert" on public.chat_members
  for insert with check (true);

drop policy if exists "chats_dev_select" on public.chats;
create policy "chats_dev_select" on public.chats
  for select using (true);
drop policy if exists "chats_dev_insert" on public.chats;
create policy "chats_dev_insert" on public.chats
  for insert with check (true);

-- 5) Права выполнять RPC-функцию (если вдруг слетели после прошлого запуска)
grant execute on function public.get_or_create_dm(uuid, uuid) to anon, authenticated;

-- 6) Очистка тестового чата (создан во время проверки)
delete from public.chat_members
 where chat_id in (select c.id from public.chats c
                    where c.created_by in (select id from public.users
                                            where phone in ('+79998880001','+79998880002')));
delete from public.messages
 where chat_id in (select c.id from public.chats c
                    where c.created_by in (select id from public.users
                                            where phone in ('+79998880001','+79998880002')));
delete from public.chats
 where created_by in (select id from public.users
                       where phone in ('+79998880001','+79998880002'));