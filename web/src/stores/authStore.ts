import { create } from 'zustand';
import { api } from '../lib/api';
import { connectSocket, disconnectSocket } from '../lib/socket';
import type { User } from '../lib/types';

interface AuthState {
  token: string | null;
  user: User | null;
  isLoading: boolean;
  error: string | null;
  phone: string | null;
  sendOtp: (phone: string) => Promise<string | null>;
  verifyOtp: (phone: string, code: string) => Promise<boolean>;
  logout: () => void;
  checkAuth: () => Promise<void>;
  updateUser: (data: Partial<User>) => void;
}

/** Ключ хранения токена TMessage. */
export const TOKEN_KEY = 'tmessage_token';

export const useAuthStore = create<AuthState>((set, get) => ({
  token: localStorage.getItem(TOKEN_KEY),
  user: null,
  isLoading: true,
  error: null,
  phone: null,

  /** Запрос кода на номер; возвращает devCode (в dev-режиме сервер отдаёт код). */
  sendOtp: async (phone) => {
    try {
      set({ error: null });
      const res = await api.sendOtp(phone);
      set({ phone: res.phone ?? phone });
      return res.devCode ?? null;
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : String(err);
      set({ error: msg });
      throw err;
    }
  },

  /** Проверка кода: получает токен, подключает сокет. Возвращает isNew (нужно дополнить профиль). */
  verifyOtp: async (phone, code) => {
    try {
      set({ error: null, isLoading: true });
      const { token, user, isNew } = await api.verifyOtp(phone, code);
      localStorage.setItem(TOKEN_KEY, token);
      api.setToken(token);
      connectSocket(token);
      set({ token, user, isLoading: false });
      return Boolean(isNew);
    } catch (err: unknown) {
      const msg = err instanceof Error ? err.message : String(err);
      set({ error: msg, isLoading: false });
      throw err;
    }
  },

  logout: () => {
    localStorage.removeItem(TOKEN_KEY);
    api.setToken(null);
    disconnectSocket();
    set({ token: null, user: null });
  },

  checkAuth: async () => {
    const token = get().token;
    if (!token) {
      set({ isLoading: false });
      return;
    }

    // Retry up to 3 times in case server is still starting
    let lastError: unknown;
    for (let attempt = 0; attempt < 3; attempt++) {
      try {
        api.setToken(token);
        const { user } = await api.getMe();
        connectSocket(token);
        set({ user, isLoading: false });
        return;
      } catch (err) {
        lastError = err;
        // Only retry on network/server errors, not on auth errors (401/403)
        const msg = err instanceof Error ? err.message : '';
        if (msg.includes('Требуется авторизация') || msg.includes('Недействительный токен')) {
          break;
        }
        if (attempt < 2) {
          await new Promise(r => setTimeout(r, 1000 * (attempt + 1)));
        }
      }
    }
    console.warn('checkAuth failed:', lastError);
    localStorage.removeItem(TOKEN_KEY);
    set({ token: null, user: null, isLoading: false });
  },

  updateUser: (data) => {
    const { user } = get();
    if (user) {
      set({ user: { ...user, ...data } });
    }
  },
}));
