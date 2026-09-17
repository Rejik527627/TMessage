# TMessage

Кроссплатформенный мессенджер: собственный Node/Express + Socket.IO сервер с локальной
PostgreSQL, веб-клиент на React, порт того же интерфейса на Flutter, десктоп-оболочка
на Electron (портативный `.exe` для Windows) и мобильная оболочка на Capacitor (Android).

## Возможности

**Чаты и сообщения**
- личные чаты, группы (роли админ/участник, аватар, до 256 человек), «Избранное» (saved messages);
- текст с markdown-разметкой, фото, видео, файлы до 50 МБ, голосовые сообщения с осциллограммой;
- ответы с цитатой, пересылка, редактирование, удаление «у меня» / «у всех»;
- реакции, закрепление сообщений, отложенная отправка (`scheduledAt` + доставка по сокету);
- поиск по сообщениям, «общие медиа/файлы/ссылки» чата, черновики, счётчики непрочитанных;
- «печатает…», галочки доставки и прочтения, индикатор онлайн / «был(а) недавно».

**Люди и профили**
- вход по номеру телефона + OTP-код (JWT на 30 дней), авто-регистрация при первом входе;
- профиль: имя, фамилия, `@username` с проверкой занятости, био, день рождения, аватар;
- друзья: заявки, принятие/отклонение, удаление; приватность («скрывать просмотры историй»).

**Истории и звонки**
- истории (текст / изображение) со сроком жизни 24 часа, список зрителей, авто-очистка;
- аудио- и видеозвонки 1:1 и групповые конференции на WebRTC (сигналинг через Socket.IO,
  STUN + TURN с временными credentials).

## Стек

| Часть | Технологии |
|---|---|
| `server/` | Express 4, Socket.IO 4, Prisma 6 + PostgreSQL 18 (embedded-postgres), JWT, multer, express-rate-limit, AES-256-GCM |
| `web/` | React 19, TypeScript, Vite 6, Tailwind 4, zustand, framer-motion, @tanstack/react-query, socket.io-client, emoji-mart |
| `lib/` | Flutter (Dart 3), `socket_io_client`, `http`, `record`, `audioplayers`, `shared_preferences` |
| `desktop/` | Electron 33 + electron-builder (portable Windows `.exe`) |
| `web/android/` | Capacitor 6 (WebView-оболочка вокруг `web/dist`) |

## Структура

```
server/
  src/index.ts            Express + Socket.IO, /uploads с расшифровкой на лету, SPA-раздача web/dist
  src/routes/             REST: auth (OTP), users, chats, messages, stories, friends
  src/socket/index.ts     все realtime-события: сообщения, реакции, пины, звонки, друзья
  src/db.ts               Prisma + прозрачное шифрование content/quote
  src/encrypt.ts          AES-256-GCM для текста и файлов
  src/pg.ts, pg-start.ts  локальный PostgreSQL (embedded-postgres), порт 5433
  prisma/schema.prisma    схема БД; prisma/schema.sql — для десктопного bootstrap
web/
  src/pages/              AuthPage (вход по OTP), ChatPage
  src/components/         Sidebar, ChatView, MessageBubble/Input, CallModal, GroupCallModal,
                          StoryViewer, GroupSettings, UserProfile, EmojiPicker и др.
  src/stores/             zustand: auth, чаты, тема чата
  src/lib/                api.ts (REST), socket.ts (Socket.IO), server.ts (адрес сервера), i18n, sounds
lib/                      Flutter-версия клиента (main.dart → src/vx/*: pages, components, vx_store)
desktop/main.js           поднимает PostgreSQL + сервер и открывает http://127.0.0.1:4000
referens/, LiquidGlass/, AndroidLiquidGlass/   дизайн-референсы (HTML/CSS/JS)
supabase/                 SQL прежней облачной версии (историческое)
tools/                    генерация иконок/PWA-манифеста (python)
```

## Запуск для разработки

Требуется Node.js 22+ и PostgreSQL 18: бинарники уже лежат в `server/pg`, можно поставить
системный PostgreSQL или поднять встроенный через `npm run pg`.

**1. `server/.env`**

```ini
PORT=4000
NODE_ENV=development
JWT_SECRET=<случайная строка 32+ символов>
ENCRYPTION_KEY=<64 hex-символа, см. команду ниже>
DATABASE_URL=postgresql://postgres:postgres@127.0.0.1:5433/tmessage?schema=public
PG_PORT=5433
PG_USER=postgres
PG_PASSWORD=postgres
PG_DATABASE=tmessage
MAX_REGISTRATIONS_PER_IP=2
CORS_ORIGINS=http://localhost:5173,http://127.0.0.1:5173
# необязательно (звонки): TURN_URL, TURN_SECRET, STUN_URLS
```

Ключ шифрования: `node -e "console.log(require('crypto').randomBytes(32).toString('hex'))"`

**2. База данных** — `server\start-pg.bat` (кластер в `server/pgdata`, порт 5433),
либо `cd server; npm run pg` (embedded-postgres, каталог из `PG_DATA_DIR`).

**3. API-сервер** — `cd server; npm install; npm run dev` → http://127.0.0.1:4000

**4. Веб-клиент** — `cd web; npm install; npm run dev` → http://localhost:5173
(Vite проксирует `/api`, `/uploads` и `/socket.io` на 4000.)

Схема БД: `npm run db:push`, демо-пользователи: `npm run db:seed`. Вход — телефон + код;
в dev-режиме код возвращается в ответе `devCode` и пишется в лог сервера.

## Сборка и упаковка

| Цель | Команда | Результат |
|---|---|---|
| Web | `cd web; npm run build` | `web/dist`, сервер раздаёт его как SPA на порту 4000 |
| Desktop (dev) | `cd desktop; npm install; npm start` | Electron сам поднимает PostgreSQL + сервер и открывает окно |
| Desktop (`exe`) | `cd desktop; npm run dist` | portable `desktop/dist_exe/TMessage.exe` |
| Android | `cd web; npm run build; npx cap sync android` | проект `web/android` для Android Studio |
| Flutter | `flutter run -d chrome` (или `-d windows`) | клиент из `lib/`, обращается к `127.0.0.1:4000` |

В мобильной сборке адрес сервера задаётся на экране входа (localStorage `tm_server_base`)
или на этапе сборки через `VITE_SERVER_URL`.

## Безопасность

- тексты сообщений (`content`, `quote`) и файлы шифруются AES-256-GCM: в БД и на диске только
  шифртекст, расшифровка прозрачно (Prisma extension) и на лету при отдаче `/uploads`;
- JWT на 30 дней; OTP-код живёт 5 минут, максимум 5 попыток; лимиты: auth — 20 запросов
  за 15 минут, API — 100/мин, Socket.IO — 10 событий/сек на пользователя;
- проверка членства в чате во всех обработчиках, блок-лист исполняемых расширений при
  загрузке файлов, защита от path traversal, заголовки `nosniff` и CSP на `/uploads`;
- `.env`, `server/pgdata`, `server/uploads`, `node_modules` и бинарники PostgreSQL в git не попадают.
