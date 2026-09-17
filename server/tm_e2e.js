const { io } = require('socket.io-client');
const BASE = 'http://127.0.0.1:4000';

async function api(path, body, token) {
  const res = await fetch(BASE + path, {
    method: 'POST',
    headers: { 'Content-Type': 'application/json', ...(token ? { Authorization: 'Bearer ' + token } : {}) },
    body: body ? JSON.stringify(body) : undefined,
  });
  const data = await res.json();
  if (!res.ok) throw new Error(path + ' -> ' + JSON.stringify(data));
  return data;
}

async function login(phone) {
  const s = await api('/api/auth/otp/send', { phone });
  const v = await api('/api/auth/otp/verify', { phone, code: s.devCode });
  return v;
}

function connect(token, tag) {
  return new Promise((resolve, reject) => {
    const s = io(BASE, { auth: { token }, transports: ['websocket'] });
    s.on('connect_error', (e) => reject(new Error(tag + ' connect_error: ' + e.message)));
    s.on('error', (e) => console.log(tag + ' server error:', JSON.stringify(e)));
    s.on('connect', () => resolve(s));
  });
}

(async () => {
  const a = await login('+79000000001');
  const b = await login('+79000000002');
  console.log('A:', a.user.id, 'B:', b.user.id);

  const chat = await api('/api/chats/personal', { userId: b.user.id }, a.token);
  console.log('chat:', chat.id);

  const sockB = await connect(b.token, 'B');
  const sockA = await connect(a.token, 'A');
  console.log('both connected');

  sockB.emit('join_chat', chat.id);
  await new Promise((r) => setTimeout(r, 800));

  const got = new Promise((resolve) => sockB.on('new_message', (m) => resolve(m)));

  sockA.emit('send_message', { chatId: chat.id, content: 'привет из e2e', type: 'text' });

  const msg = await Promise.race([
    got,
    new Promise((_, rej) => setTimeout(() => rej(new Error('timeout: B не получил сообщение')), 8000)),
  ]);
  console.log('B получил:', JSON.stringify(msg).slice(0, 240));

  const hist = await fetch(BASE + '/api/messages/chat/' + chat.id + '?limit=10', {
    headers: { Authorization: 'Bearer ' + b.token },
  }).then((r) => r.json());
  console.log('история B:', Array.isArray(hist) ? hist.length : JSON.stringify(hist), 'сообщ(й)');
  process.exit(0);
})().catch((e) => {
  console.error('E2E FAIL:', e.message);
  process.exit(1);
});