import dotenv from 'dotenv';
import path from 'path';
import { initEncryption } from './encrypt';

dotenv.config({ path: path.join(__dirname, '../.env') });

if (!process.env.JWT_SECRET) {
  if (process.env.NODE_ENV === 'production') {
    throw new Error('JWT_SECRET не задан в .env — нельзя запускать в production без секрета!');
  }
  console.error('  ⚠ JWT_SECRET не задан в .env — используется dev-значение. Укажите безопасный секрет в продакшене!');
}

// Initialise message encryption (AES-256-GCM)
if (process.env.ENCRYPTION_KEY) {
  initEncryption(process.env.ENCRYPTION_KEY);
  console.log('  🔒 Шифрование сообщений включено (AES-256-GCM)');
} else {
  console.warn('  ⚠ ENCRYPTION_KEY не задан — сообщения хранятся без шифрования. Для продакшена задайте 64-символьный hex-ключ.');
}

export const config = {
  port: Number(process.env.PORT) || 4000,
  jwtSecret: process.env.JWT_SECRET || 'TMessage-dev-fallback-not-for-production',
  corsOrigins: process.env.CORS_ORIGINS
    ? process.env.CORS_ORIGINS.split(',').map(s => s.trim())
    : ['http://localhost:5173', 'http://localhost:3000'],
  uploadsDir: 'uploads',
  /** Minimum password length */
  minPasswordLength: 8,
  /** Maximum registrations allowed from the same IP (permanent, DB-level) */
  maxRegistrationsPerIp: Number(process.env.MAX_REGISTRATIONS_PER_IP) || 2,
  /** TURN server URL for WebRTC calls (e.g. turn:your-domain.com:3478) */
  turnUrl: process.env.TURN_URL || '',
  /** Shared secret for TURN server (coturn static-auth-secret) */
  turnSecret: process.env.TURN_SECRET || '',
  /** STUN server URLs */
  stunUrls: (process.env.STUN_URLS || 'stun:stun.l.google.com:19302,stun:stun1.l.google.com:19302')
    .split(',').map(s => s.trim()).filter(Boolean),
};

/**
 * Разрешён ли данный Origin для CORS.
 *
 * Помимо явного списка из `.env`, в dev-режиме разрешаются любые порты на
 * localhost/127.0.0.1 — Flutter web (`flutter run -d web-server`) поднимает
 * dev-сервер на случайном порту (например 8090), и без этого браузер режет
 * запросы, давая «вечную загрузку». Запросы без Origin (нативные клиенты,
 * curl, серверные вызовы) тоже разрешены.
 */
export function isAllowedOrigin(origin?: string): boolean {
  if (!origin) return true;
  if (config.corsOrigins.includes(origin)) return true;
  // Оболочки Capacitor (Android/iOS WebView): origin локальный для приложения
  if (origin === 'capacitor://localhost' || origin === 'ionic://localhost') return true;
  if (process.env.NODE_ENV === 'production') return false;
  // Любой localhost/127.0.0.1 с портом (dev-серверы: vite, flutter web)
  if (/^https?:\/\/(localhost|127\.0\.0\.1|\[::1\])(:\d+)?$/.test(origin)) return true;
  // Локальная сеть — мобильное приложение на телефоне стучится к серверу на ПК
  return /^https?:\/\/(\d{1,3}\.){3}\d{1,3}(:\d+)?$/.test(origin);
}
