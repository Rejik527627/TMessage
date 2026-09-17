import type { CapacitorConfig } from '@capacitor/cli';

/**
 * Конфиг мобильной оболочки TMessage (Android).
 *
 * androidScheme: 'http' — WebView получает origin http://localhost, поэтому
 * запросы к серверу по локальной сети (http://<ip-пк>:4000) не считаются
 * mixed content и не блокируются браузерным движком.
 * cleartext: true — разрешает незашифрованный HTTP (dev-сервер по LAN).
 */
const config: CapacitorConfig = {
  appId: 'com.tmessage.app',
  appName: 'TMessage',
  webDir: 'dist',
  server: {
    androidScheme: 'http',
    cleartext: true,
  },
  android: {
    allowMixedContent: true,
  },
};

export default config;