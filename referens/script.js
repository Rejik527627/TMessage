/* ============================================
   МЕНЮ
   ============================================ */
const burger  = document.getElementById('burger');
const menu    = document.getElementById('menu');
const submenu = document.getElementById('submenu');
const overlay = document.getElementById('menuOverlay');
const moreBtn = document.getElementById('moreBtn');

function openMenu() {
  menu.classList.add('is-open');
  overlay.classList.add('is-open');
}

function closeAll() {
  menu.classList.remove('is-open');
  submenu.classList.remove('is-open');
  overlay.classList.remove('is-open');
}

burger.addEventListener('click', openMenu);
overlay.addEventListener('click', closeAll);

moreBtn.addEventListener('click', (e) => {
  e.stopPropagation();
  const rect = moreBtn.getBoundingClientRect();
  submenu.style.top  = Math.max(12, rect.top - 80) + 'px';
  submenu.style.left = (rect.right + 12) + 'px';
  submenu.classList.add('is-open');
});

/* ============================================
   НАСТРОЙКИ
   ============================================ */
const settings        = document.getElementById('settings');
const settingsBtn     = document.getElementById('settingsBtn');
const settingsBack    = document.getElementById('settingsBack');
const generalSettings = document.getElementById('generalSettings');
const generalBtn      = document.getElementById('generalBtn');
const generalBack     = document.getElementById('generalBack');

settingsBtn.addEventListener('click', () => {
  closeAll();
  settings.classList.add('is-open');
});

settingsBack.addEventListener('click', () => {
  settings.classList.remove('is-open');
});

generalBtn.addEventListener('click', () => {
  settings.classList.remove('is-open');
  generalSettings.classList.add('is-open');
});

generalBack.addEventListener('click', () => {
  generalSettings.classList.remove('is-open');
  settings.classList.add('is-open');
});

/* ============================================
   ВЫХОД ИЗ АККАУНТА
   ============================================ */
const logoutBtn = document.getElementById('logoutBtn');

if (logoutBtn) {
  logoutBtn.addEventListener('click', () => {
    const ok = confirm('Выйти из аккаунта?\n\nВсе сообщения и настройки будут удалены.');
    if (!ok) return;

    localStorage.clear();
    location.reload();
  });
}

/* ============================================
   ТЕМА
   ============================================ */
const themeToggle = document.getElementById('themeToggle');
const themeLabel  = document.getElementById('themeLabel');
const themeIcon   = document.getElementById('themeIcon');

function applyTheme(theme) {
  document.body.dataset.theme = theme;
  localStorage.setItem('tmessage-theme', theme);

  if (theme === 'dark') {
    themeLabel.textContent = 'Тёмный режим';
    themeIcon.innerHTML = '<svg width="20" height="20"><use href="#i-sun"/></svg>';
  } else {
    themeLabel.textContent = 'Светлый режим';
    themeIcon.innerHTML = '<svg width="20" height="20"><use href="#i-moon"/></svg>';
  }
}

const savedTheme = localStorage.getItem('tmessage-theme') || 'light';
applyTheme(savedTheme);

themeToggle.addEventListener('click', () => {
  const current = document.body.dataset.theme;
  applyTheme(current === 'dark' ? 'light' : 'dark');
});

document.querySelectorAll('.theme-card').forEach(card => {
  card.addEventListener('click', () => {
    document.querySelectorAll('.theme-card').forEach(c => c.classList.remove('theme-card--active'));
    card.classList.add('theme-card--active');

    const choice = card.dataset.themeChoice;
    document.body.dataset.themeStyle = choice;

    if (choice === 'day' || choice === 'classic') {
      applyTheme('light');
    } else {
      applyTheme('dark');
    }

    localStorage.setItem('tmessage-theme-style', choice);
  });
});

const savedStyle = localStorage.getItem('tmessage-theme-style') || 'dark';
document.body.dataset.themeStyle = savedStyle;
document.querySelectorAll('.theme-card').forEach(card => {
  card.classList.toggle('theme-card--active', card.dataset.themeChoice === savedStyle);
});

document.querySelectorAll('.accent-dot').forEach(dot => {
  dot.addEventListener('click', () => {
    document.querySelectorAll('.accent-dot').forEach(d => d.classList.remove('accent-dot--active'));
    dot.classList.add('accent-dot--active');
    document.body.style.setProperty('--accent', dot.dataset.accent);
    localStorage.setItem('tmessage-accent', dot.dataset.accent);
  });
});

const savedAccent = localStorage.getItem('tmessage-accent');
if (savedAccent) {
  document.body.style.setProperty('--accent', savedAccent);
  document.querySelectorAll('.accent-dot').forEach(d => {
    d.classList.toggle('accent-dot--active', d.dataset.accent === savedAccent);
  });
}

document.querySelectorAll('input[name="time"]').forEach(radio => {
  radio.addEventListener('change', (e) => {
    localStorage.setItem('tmessage-time', e.target.value);
  });
});

const savedTime = localStorage.getItem('tmessage-time');
if (savedTime) {
  const r = document.querySelector(`input[name="time"][value="${savedTime}"]`);
  if (r) r.checked = true;
}

const textSizeSlider = document.getElementById('textSizeSlider');
const textSizeValue  = document.getElementById('textSizeValue');

if (textSizeSlider) {
  textSizeSlider.addEventListener('input', (e) => {
    textSizeValue.textContent = e.target.value;
    localStorage.setItem('tmessage-textsize', e.target.value);
  });
  const saved = localStorage.getItem('tmessage-textsize');
  if (saved) { textSizeSlider.value = saved; textSizeValue.textContent = saved; }
}

const ecoRow   = document.getElementById('ecoRow');
const ecoValue = document.getElementById('ecoValue');

if (ecoRow) {
  ecoRow.addEventListener('click', () => {
    const on = ecoValue.textContent === 'Выкл.';
    ecoValue.textContent = on ? 'Вкл.' : 'Выкл.';
  });
}

/* ============================================
   ЧАТЫ
   ============================================ */
const chatList     = document.getElementById('chatList');
const chatMessages = document.getElementById('chatMessages');
const chatName     = document.getElementById('chatName');
const chatStatus   = document.getElementById('chatStatus');
const chatAvatar   = document.getElementById('chatAvatar');
const messageInput = document.getElementById('messageInput');
const sendBtn      = document.getElementById('sendBtn');

const chatsData = {
  favorites: {
    name: 'Избранное',
    status: 'сохранённые сообщения',
    avatar: 'И',
    avatarClass: 'avatar--green',
    messages: [
      { out: false, text: 'Текст Текст', time: '12:31' }
    ]
  },
  user: {
    name: 'Пользователь',
    status: 'в сети',
    avatar: 'П',
    avatarClass: 'avatar--purple',
    messages: [
      { out: false, text: 'Текст Текст', time: '12:31' },
      { out: true,  text: 'Текст\nТекст\nТекст', time: '12:34', read: true },
      { out: false, text: 'Текст', time: '12:35' },
      { out: true,  text: 'Текст', time: '12:38', read: true },
      { out: false, text: 'Текст', time: '12:42' }
    ]
  }
};

function loadChats() {
  const saved = localStorage.getItem('tmessage-chats');
  if (saved) {
    try {
      const parsed = JSON.parse(saved);
      Object.keys(parsed).forEach(key => {
        if (chatsData[key]) {
          chatsData[key].messages = parsed[key].messages || chatsData[key].messages;
        }
      });
    } catch (e) {}
  }
}

function saveChats() {
  const toSave = {};
  Object.keys(chatsData).forEach(key => {
    toSave[key] = { messages: chatsData[key].messages };
  });
  try {
    localStorage.setItem('tmessage-chats', JSON.stringify(toSave));
  } catch (e) {
    console.warn('localStorage переполнен — файлы не сохраняются');
  }
}

function nowTime() {
  const d = new Date();
  return `${String(d.getHours()).padStart(2,'0')}:${String(d.getMinutes()).padStart(2,'0')}`;
}

/* ============================================
   ОТРИСОВКА СООБЩЕНИЙ
   ============================================ */
function renderMessages(chatKey) {
  const chat = chatsData[chatKey];
  chatMessages.querySelectorAll('.bubble, .date-divider').forEach(el => el.remove());

  const divider = document.createElement('div');
  divider.className = 'date-divider';
  divider.textContent = 'Сегодня';
  chatMessages.appendChild(divider);

  chat.messages.forEach((msg, index) => {
    const bubble = document.createElement('div');
    bubble.className = 'bubble ' + (msg.out ? 'bubble--out' : 'bubble--in');
    bubble.dataset.index = index;

    /* ВИДЕО */
    if (msg.type === 'video') {
      bubble.classList.add('bubble--video');
      bubble.innerHTML = `
        <video src="${msg.src}" controls></video>
        <span class="bubble__time">${msg.time}${msg.read ? ' ✓✓' : ''}</span>
      `;
      bubble.querySelector('video').addEventListener('click', () => openFileLocally(msg));
    }
    /* КАРТИНКА */
    else if (msg.type === 'image') {
      bubble.classList.add('bubble--image');
      bubble.innerHTML = `
        <img src="${msg.src}" alt="${msg.name}">
        <span class="bubble__time">${msg.time}${msg.read ? ' ✓✓' : ''}</span>
      `;
      bubble.querySelector('img').addEventListener('click', () => openFileLocally(msg));
    }
    /* ФАЙЛ */
    else if (msg.type === 'file') {
      bubble.classList.add('bubble--file');
      bubble.innerHTML = `
        <div class="file-icon">📄</div>
        <div class="file-info">
          <div class="file-name">${msg.name}</div>
          <div class="file-meta">${msg.size} · ${msg.ext}</div>
        </div>
        <span class="bubble__time">${msg.time}${msg.read ? ' ✓✓' : ''}</span>
      `;
      bubble.addEventListener('click', (e) => {
        if (e.button !== 0) return;
        openFileLocally(msg);
      });
    }
    /* ТЕКСТ */
    else {
      bubble.innerHTML = `<p>${msg.text.replace(/\n/g, '<br>')}</p>
        <span class="bubble__time">${msg.time}${msg.read ? ' ✓✓' : ''}</span>`;
    }

    /* Правая кнопка — контекстное меню */
    bubble.addEventListener('contextmenu', (e) => {
      e.preventDefault();
      showContextMenu(e.clientX, e.clientY, chatKey, index);
    });

    chatMessages.appendChild(bubble);
  });

  requestAnimationFrame(() => {
    chatMessages.scrollTop = chatMessages.scrollHeight;
  });
}

/* Открыть файл локально */
function openFileLocally(msg) {
  const viewer = document.getElementById('viewer');
  const viewerContent = document.getElementById('viewerContent');

  if (msg.type === 'image') {
    viewerContent.innerHTML = `<img src="${msg.src}" alt="${msg.name}">`;
    viewer.classList.add('is-open');
    return;
  }

  if (msg.type === 'video') {
    viewerContent.innerHTML = `<video src="${msg.src}" controls autoplay></video>`;
    viewer.classList.add('is-open');
    return;
  }

  try {
    const [meta, base64] = msg.src.split(',');
    const mime = meta.match(/data:(.*?);/)[1];
    const binary = atob(base64);
    const bytes = new Uint8Array(binary.length);
    for (let i = 0; i < binary.length; i++) bytes[i] = binary.charCodeAt(i);
    const blob = new Blob([bytes], { type: mime });
    const url = URL.createObjectURL(blob);
    window.open(url, '_blank');
    setTimeout(() => URL.revokeObjectURL(url), 60000);
  } catch (e) {
    console.warn('Не удалось открыть файл локально', e);
  }
}

/* ============================================
   ОТКРЫТИЕ ЧАТА
   ============================================ */
function openChat(chatKey) {
  const chat = chatsData[chatKey];

  chatList.querySelectorAll('.chat-item').forEach(item => {
    item.classList.toggle('chat-item--active', item.dataset.chat === chatKey);
  });

  chatName.textContent = chat.name;
  chatStatus.textContent = chat.status;
  chatAvatar.textContent = chat.avatar;
  chatAvatar.className = 'avatar ' + chat.avatarClass;

  chatMessages.dataset.current = chatKey;
  renderMessages(chatKey);
}

chatList.querySelectorAll('.chat-item').forEach(item => {
  item.addEventListener('click', () => openChat(item.dataset.chat));
});

/* ============================================
   ПРИКРЕПЛЕНИЕ
   ============================================ */
const attachBtn     = document.getElementById('attachBtn');
const attachMenu    = document.getElementById('attachMenu');
const fileInput     = document.getElementById('fileInput');
const imageInput    = document.getElementById('imageInput');
const attachPreview = document.getElementById('attachPreview');

let pendingAttachment = null;

attachBtn.addEventListener('click', (e) => {
  e.stopPropagation();
  attachMenu.classList.toggle('is-open');
});

attachMenu.querySelectorAll('.attach-menu__item').forEach(item => {
  item.addEventListener('click', () => {
    const type = item.dataset.attach;
    attachMenu.classList.remove('is-open');

    if (type === 'media') {
      imageInput.accept = 'image/*,video/*';
      imageInput.click();
    } else if (type === 'file') {
      fileInput.accept = '';
      fileInput.click();
    } else if (type === 'music') {
      fileInput.accept = 'audio/*';
      fileInput.click();
    } else if (type === 'camera') {
      alert('Камера — заглушка для прототипа');
    } else if (type === 'location') {
      alert('Геопозиция — заглушка для прототипа');
    } else if (type === 'list') {
      alert('Список — заглушка для прототипа');
    } else if (type === 'contact') {
      alert('Контакт — заглушка для прототипа');
    } else if (type === 'wallet') {
      alert('Кошелёк — заглушка для прототипа');
    }
  });
});

document.addEventListener('click', (e) => {
  if (!attachMenu.contains(e.target) && !attachBtn.contains(e.target)) {
    attachMenu.classList.remove('is-open');
  }
});

function handleFileSelection(file) {
  if (!file) return;

  const sizeText = file.size < 1024 * 1024
    ? (file.size / 1024).toFixed(0) + ' KB'
    : (file.size / 1024 / 1024).toFixed(1) + ' MB';

  const ext = file.name.split('.').pop().toUpperCase();
  const isImage = file.type.startsWith('image/');
  const isVideo = file.type.startsWith('video/');

  const reader = new FileReader();
  reader.onload = (ev) => {
    pendingAttachment = {
      type: isImage ? 'image' : (isVideo ? 'video' : 'file'),
      src: ev.target.result,
      name: file.name,
      size: sizeText,
      ext,
      mime: file.type
    };

    const iconHTML = isImage
      ? `<img src="${ev.target.result}" alt="">`
      : (isVideo ? '🎬' : '📄');

    attachPreview.innerHTML = `
      <div class="attach-preview__icon">${iconHTML}</div>
      <div class="attach-preview__info">
        <div class="attach-preview__name">${file.name}</div>
        <div class="attach-preview__meta">${sizeText} · ${ext}</div>
      </div>
      <button class="attach-preview__close" id="attachClose" type="button">✕</button>
    `;
    attachPreview.classList.add('is-visible');

    document.getElementById('attachClose').addEventListener('click', clearAttachment);
  };
  reader.readAsDataURL(file);
}

fileInput.addEventListener('change', (e) => handleFileSelection(e.target.files[0]));
imageInput.addEventListener('change', (e) => handleFileSelection(e.target.files[0]));

function clearAttachment() {
  pendingAttachment = null;
  attachPreview.classList.remove('is-visible');
  attachPreview.innerHTML = '';
  fileInput.value = '';
  imageInput.value = '';
}

/* ============================================
   ОТПРАВКА
   ============================================ */
function sendMessage() {
  const text = messageInput.value.trim();
  const hasAttachment = !!pendingAttachment;

  if (!text && !hasAttachment) return;

  const chatKey = chatMessages.dataset.current;
  const chat = chatsData[chatKey];
  if (!chat) return;

  if (hasAttachment) {
    chat.messages.push({
      out: true,
      ...pendingAttachment,
      time: nowTime(),
      read: false
    });

    const preview = document.getElementById('preview-' + chatKey);
    if (preview) preview.textContent = '📎 ' + pendingAttachment.name;

    clearAttachment();
  }

  if (text) {
    chat.messages.push({ out: true, text, time: nowTime(), read: false });
    if (!hasAttachment) {
      const preview = document.getElementById('preview-' + chatKey);
      if (preview) preview.textContent = text;
    }
  }

  const item = chatList.querySelector(`[data-chat="${chatKey}"]`);
  if (item) {
    let meta = item.querySelector('.chat-item__meta');
    if (!meta) {
      meta = document.createElement('div');
      meta.className = 'chat-item__meta';
      item.appendChild(meta);
    }
    meta.textContent = nowTime();
  }

  messageInput.value = '';
  renderMessages(chatKey);
  saveChats();
}

sendBtn.addEventListener('click', sendMessage);
messageInput.addEventListener('keydown', (e) => {
  if (e.key === 'Enter') sendMessage();
});

/* ============================================
   ЭМОДЗИ
   ============================================ */
const emojiBtn   = document.getElementById('emojiBtn');
const emojiPanel = document.getElementById('emojiPanel');
const emojiGrid  = document.getElementById('emojiGrid');

const EMOJIS = [
  '😀','😁','😂','🤣','😃','😄','😅','😆','😉','😊','😋','😎','😍','😘','🥰','😗',
  '😙','😚','🙂','🤗','🤩','🤔','🤨','😐','😑','😶','🙄','😏','😣','😥','😮','🤐',
  '😯','😪','😫','🥱','😴','😌','😛','😜','😝','🤤','😒','😓','😔','😕','🙃','🤑',
  '😲','🙁','😖','😞','😟','😤','😢','😭','😦','😧','😨','😩','🤯','😬','😰','😱',
  '🥵','🥶','😳','🤪','😵','🥴','😠','😡','🤬','😷','🤒','🤕','🤢','🤮','🤧','😇',
  '🥳','🥺','🤠','🤡','🤥','🤫','🤭','🧐','🤓','😈','👿','👹','👺','💀','👻','👽',
  '❤️','🧡','💛','💚','💙','💜','🖤','🤍','🤎','💔','❣️','💕','💞','💓','💗','💖',
  '👍','👎','👌','✌️','🤞','🤟','🤘','🤙','👈','👉','👆','👇','☝️','✋','🤚','🖐',
  '🔥','✨','🎉','🎊','🎁','🎂','🍕','🍔','🍟','🌭','🍿','🍩','🍪','☕','🍺','🍷',
  '⚽','🏀','🎮','🎲','🎯','🎨','🎬','🎵','🎧','📱','💻','⌚','📷','💡','🔔','⭐'
];

EMOJIS.forEach(emoji => {
  const el = document.createElement('div');
  el.className = 'emoji-item';
  el.textContent = emoji;
  el.addEventListener('click', () => {
    messageInput.value += emoji;
    messageInput.focus();
  });
  emojiGrid.appendChild(el);
});

emojiBtn.addEventListener('click', (e) => {
  e.stopPropagation();
  emojiPanel.classList.toggle('is-open');
});

document.addEventListener('click', (e) => {
  if (!emojiPanel.contains(e.target) && !emojiBtn.contains(e.target)) {
    emojiPanel.classList.remove('is-open');
  }
});

/* ============================================
   КОНТЕКСТНОЕ МЕНЮ
   ============================================ */
const ctxMenu = document.getElementById('ctxMenu');
let ctxTarget = null;

function showContextMenu(x, y, chatKey, index) {
  ctxTarget = {
    chatKey,
    msgIndex: index,
    msg: chatsData[chatKey].messages[index]
  };

  ctxMenu.style.left = Math.min(x, window.innerWidth - 220) + 'px';
  ctxMenu.style.top  = Math.min(y, window.innerHeight - 220) + 'px';
  ctxMenu.classList.add('is-open');

  const saveItem = ctxMenu.querySelector('[data-action="save"]');
  if (ctxTarget.msg.type) {
    saveItem.style.display = 'flex';
  } else {
    saveItem.style.display = 'none';
  }
}

document.addEventListener('click', (e) => {
  if (!ctxMenu.contains(e.target)) {
    ctxMenu.classList.remove('is-open');
  }
});

ctxMenu.querySelectorAll('.ctx-menu__item').forEach(item => {
  item.addEventListener('click', () => {
    const action = item.dataset.action;
    const { chatKey, msgIndex, msg } = ctxTarget;

    if (action === 'copy') {
      const textToCopy = msg.text || msg.name || '';
      navigator.clipboard.writeText(textToCopy).catch(() => {});
    }
    else if (action === 'save') {
      saveAs(msg);
    }
    else if (action === 'delete') {
      chatsData[chatKey].messages.splice(msgIndex, 1);
      renderMessages(chatKey);
      saveChats();
    }
    else if (action === 'reply') {
      messageInput.value = '> ' + (msg.text || msg.name) + '\n';
      messageInput.focus();
    }

    ctxMenu.classList.remove('is-open');
  });
});

function saveAs(msg) {
  if (!msg.src) return;

  const defaultName = msg.name || 'file';
  const newName = prompt('Сохранить как:', defaultName);
  if (!newName) return;

  const a = document.createElement('a');
  a.href = msg.src;
  a.download = newName;
  document.body.appendChild(a);
  a.click();
  document.body.removeChild(a);
}

/* ============================================
   ПРОСМОТРЩИК
   ============================================ */
const viewer      = document.getElementById('viewer');
const viewerClose = document.getElementById('viewerClose');

viewerClose.addEventListener('click', () => {
  viewer.classList.remove('is-open');
  document.getElementById('viewerContent').innerHTML = '';
});

viewer.addEventListener('click', (e) => {
  if (e.target === viewer) {
    viewer.classList.remove('is-open');
    document.getElementById('viewerContent').innerHTML = '';
  }
});

/* ============================================
   ЗАПУСК
   ============================================ */
loadChats();
openChat('favorites');

/* ============================================
   ESCAPE
   ============================================ */
document.addEventListener('keydown', (e) => {
  if (e.key === 'Escape') {
    settings.classList.remove('is-open');
    generalSettings.classList.remove('is-open');
    closeAll();
    emojiPanel.classList.remove('is-open');
    attachMenu.classList.remove('is-open');
    ctxMenu.classList.remove('is-open');
    clearAttachment();

    viewer.classList.remove('is-open');
    document.getElementById('viewerContent').innerHTML = '';
  }
});