const { app, BrowserWindow, shell } = require('electron');
const { spawn, execFileSync } = require('child_process');
const http = require('http');
const path = require('path');
const fs = require('fs');

const URL_APP = 'http://127.0.0.1:4000';
const PORT = 4000;
const PG_PORT = 5433;
const PG_USER = 'postgres';
const PG_PASSWORD = 'postgres';
const PG_DB = 'tmessage';

/** Ресурсы: в пакете — process.resourcesPath, при разработке — корень проекта. */
const RES = app.isPackaged ? process.resourcesPath : path.join(__dirname, '..');
/** Каталог данных (ASCII-путь, обязателен для initdb/Postgres). */
const DATA_DIR = path.join(app.getPath('userData'), 'data');

const SERVER_BUNDLE = path.join(RES, 'server', 'dist', 'server.cjs');
const SCHEMA_SQL = path.join(RES, 'server', 'schema.sql');
const PGDATA = path.join(DATA_DIR, 'pgdata');
const CLIENT_DIST = path.join(RES, 'client');

/**
 * initdb/Postgres не работают с non-ASCII путями в Windows.
 * Если путь к ресурсам содержит кириллицу — копируем бинарники pg
 * в ASCII-каталог (однократно) и запускаем оттуда.
 */
let PG_BIN = path.join(RES, 'pg', 'bin');
if (!/^[\x20-\x7E]*$/.test(RES)) {
  const PG_HOME = 'C:\\TMessagePG';
  try {
    if (!fs.existsSync(path.join(PG_HOME, 'bin', 'postgres.exe'))) {
      console.log('[pg] копирую бинарники в ASCII-путь:', PG_HOME);
      fs.cpSync(path.join(RES, 'pg'), PG_HOME, { recursive: true });
    }
    PG_BIN = path.join(PG_HOME, 'bin');
  } catch (e) {
    console.error('[pg] копирование бинарников:', e.message || e);
  }
}

let serverProc = null;
let pgProc = null;
let mainWindow = null;

function pgEnv() { return { ...process.env, PGPASSWORD: PG_PASSWORD }; }

/** Синхронный запуск утилиты (psql/initdb). Бросает при ненулевом коде. */
function runTool(bin, args) {
  return execFileSync(bin, args, { stdio: 'pipe', windowsHide: true, env: pgEnv() }).toString();
}

/** Первый запуск: initdb кластера данных. */
function ensureCluster() {
  if (fs.existsSync(path.join(PGDATA, 'PG_VERSION'))) return;
  fs.mkdirSync(PGDATA, { recursive: true });
  const pwFile = path.join(DATA_DIR, 'pg_pw.txt');
  fs.writeFileSync(pwFile, PG_PASSWORD);
  try {
    runTool(path.join(PG_BIN, 'initdb.exe'), [
      '-D', PGDATA, '-U', PG_USER, '--pwfile=' + pwFile, '-E', 'UTF8', '--locale=C',
    ]);
    console.log('[pg] initdb ok →', PGDATA);
  } finally {
    try { fs.unlinkSync(pwFile); } catch (e) { /* уже удалён */ }
  }
}

function startPostgres() {
  pgProc = spawn(path.join(PG_BIN, 'postgres.exe'), ['-D', PGDATA, '-p', String(PG_PORT)], {
    stdio: 'ignore', windowsHide: true,
  });
}

/** Ждёт готовности PostgreSQL (TCP-проверка; pg_isready в embedded-пакете нет). */
async function waitForPg(retries = 120) {
  for (let i = 0; i < retries; i++) {
    const ok = await new Promise((resolve) => {
      const t = require('net').connect({ host: '127.0.0.1', port: PG_PORT, timeout: 900 });
      t.on('connect', () => { t.destroy(); resolve(true); });
      t.on('error', () => resolve(false));
      t.on('timeout', () => { t.destroy(); resolve(false); });
    });
    if (ok) return;
    await new Promise(r => setTimeout(r, 500));
  }
  throw new Error('PostgreSQL не поднялся за отведённое время');
}

/** Постоянный ключ шифрования — чтобы старые файлы всегда расшифровывались. */
function stableSecret(file, bytes) {
  const f = path.join(DATA_DIR, file);
  if (!fs.existsSync(f)) fs.writeFileSync(f, require('crypto').randomBytes(bytes).toString('hex'));
  return fs.readFileSync(f, 'utf8').trim();
}

function startServer() {
  const env = {
    ...process.env,
    ELECTRON_RUN_AS_NODE: '1',
    TM_DESKTOP: '1',
    TM_SCHEMA_SQL: SCHEMA_SQL,
    TM_CLIENT_DIST: CLIENT_DIST,
    PORT: String(PORT),
    DATABASE_URL: `postgresql://${PG_USER}:${PG_PASSWORD}@127.0.0.1:${PG_PORT}/${PG_DB}?schema=public`,
    JWT_SECRET: stableSecret('jwt_secret.txt', 32),
    ENCRYPTION_KEY: stableSecret('encryption_key.txt', 32),
    MAX_REGISTRATIONS_PER_IP: '100',
    PG_DATA_DIR: PGDATA,
  };
  // Electron-бинарник в режиме Node запускает бандл сервера (системный Node не нужен)
  serverProc = spawn(process.execPath, [SERVER_BUNDLE], {
    cwd: DATA_DIR,
    env,
    stdio: ['ignore', 'pipe', 'pipe'],
    windowsHide: true,
  });
  serverProc.stdout.on('data', (d) => console.log('[srv]', d.toString().trim()));
  serverProc.stderr.on('data', (d) => console.error('[srv]', d.toString().trim()));
  serverProc.on('exit', (code) => console.log('[srv] exit', code));
}

/** Ждёт, пока сервер ответит на /api/health. */
function waitForServer(retries = 60) {
  return new Promise((resolve, reject) => {
    const tryOnce = (n) => {
      const req = http.get(URL_APP + '/api/health', (res) => {
        res.resume();
        if (res.statusCode === 200) return resolve();
        retry(n);
      });
      req.on('error', () => retry(n));
      req.setTimeout(1000, () => { req.destroy(); retry(n); });
    };
    const retry = (n) => (n <= 0 ? reject(new Error('server timeout')) : setTimeout(() => tryOnce(n - 1), 500));
    tryOnce(retries);
  });
}

function createWindow() {
  mainWindow = new BrowserWindow({
    width: 1280,
    height: 800,
    minWidth: 960,
    minHeight: 640,
    backgroundColor: '#0b0b14',
    autoHideMenuBar: true,
    webPreferences: { contextIsolation: true, nodeIntegration: false },
  });
  mainWindow.webContents.setWindowOpenHandler(({ url }) => {
    shell.openExternal(url);
    return { action: 'deny' };
  });
  mainWindow.loadURL(URL_APP);
}

app.whenReady().then(async () => {
  try {
    fs.mkdirSync(DATA_DIR, { recursive: true });
    ensureCluster();
    startPostgres();
    await waitForPg();
    startServer();
    await waitForServer();
  } catch (e) {
    console.error('Ошибка запуска стека:', e);
  }
  createWindow();
});

app.on('before-quit', () => {
  try {
    if (pgProc) {
      runTool(path.join(PG_BIN, 'pg_ctl.exe'), ['-D', PGDATA, '-m', 'fast', 'stop']);
      pgProc = null;
    }
  } catch (e) { try { if (pgProc) pgProc.kill(); } catch (e2) { /* нет процесса */ } }
  if (serverProc) { try { serverProc.kill(); } catch (e) { /* уже завершён */ } }
});

app.on('window-all-closed', () => {
  app.quit();
});
