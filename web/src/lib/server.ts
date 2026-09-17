/**
 * Адрес сервера TMessage.
 *
 * - Браузер и Electron-десктоп открывают клиент прямо с сервера (http://127.0.0.1:4000),
 *   поэтому запросы идут относительными путями (`/api/...`, `/uploads/...`) к тому же origin.
 * - В мобильном приложении (Capacitor/Android) клиент живёт в WebView на локальном
 *   origin, а сервер — на другом хосте, поэтому адрес задаётся явно: сначала из
 *   localStorage (можно поменять на экране входа), иначе — из VITE_SERVER_URL при сборке.
 */

const STORAGE_KEY = 'tm_server_base';

/** Встроенный при сборке адрес сервера (VITE_SERVER_URL). */
const BAKED = normalize(import.meta.env.VITE_SERVER_URL as string | undefined);

function normalize(value: string | null | undefined): string {
  if (!value) return '';
  return value.trim().replace(/\/+$/, '');
}

/** Работаем ли внутри нативной оболочки (Capacitor), где origin — не сервер. */
export function isNativeShell(): boolean {
  if (typeof window === 'undefined') return false;
  const w = window as any;
  if (typeof w.Capacitor?.isNativePlatform === 'function') {
    return !!w.Capacitor.isNativePlatform();
  }
  return window.location.protocol === 'capacitor:';
}

/** Текущий базовый адрес сервера ('' — запросы идут на текущий origin). */
export function getServerBase(): string {
  if (!isNativeShell()) return '';
  try {
    return normalize(localStorage.getItem(STORAGE_KEY)) || BAKED;
  } catch {
    return BAKED;
  }
}

/** Задать адрес сервера вручную (экран входа в мобильном приложении). */
export function setServerBase(url: string): string {
  const value = normalize(url);
  try {
    localStorage.setItem(STORAGE_KEY, value);
  } catch {
    /* приватный режим — просто игнорируем */
  }
  return value;
}

/** URL для REST-эндпоинта: apiUrl('/chats') → '<server>/api/chats'. */
export function apiUrl(endpoint: string): string {
  return `${getServerBase()}/api${endpoint}`;
}

/** Абсолютный URL к файлу сервера: '/uploads/x.png' → '<server>/uploads/x.png'. */
export function fileUrl(url: string | null | undefined): string {
  if (!url) return '';
  if (/^(https?:|data:|blob:)/i.test(url)) return url;
  return `${getServerBase()}${url.startsWith('/') ? '' : '/'}${url}`;
}
