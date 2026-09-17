import { Router } from 'express';
import jwt from 'jsonwebtoken';
import { prisma } from '../db';
import { config } from '../config';
import { USER_SELECT } from '../shared';
import { authenticateToken, AuthRequest } from '../middleware/auth';
import rateLimit from 'express-rate-limit';

const router = Router();

// ─── OTP: хранилище кодов в памяти ────────────────────────────────────
const otpStore = new Map<string, { code: string; expiresAt: number; attempts: number }>();
const OTP_TTL_MS = 5 * 60 * 1000;      // код живёт 5 минут
const OTP_MAX_ATTEMPTS = 5;

function normalizePhone(raw: string): string {
  let digits = (raw || '').replace(/\D/g, '');
  if (digits.length === 11 && digits.startsWith('8')) digits = '7' + digits.slice(1);
  if (digits.length === 10) digits = '7' + digits;
  return digits ? '+' + digits : '';
}

function generateCode(): string {
  return String(Math.floor(100000 + Math.random() * 900000));
}

// Периодическая чистка просроченных кодов
setInterval(() => {
  const now = Date.now();
  for (const [phone, entry] of otpStore) {
    if (now > entry.expiresAt) otpStore.delete(phone);
  }
}, 60_000);

// Лимит: максимум 10 запросов кода с одного IP за 15 минут
const otpLimiter = rateLimit({
  windowMs: 15 * 60 * 1000,
  max: 10,
  message: { error: 'Слишком много попыток, подождите 15 минут' },
  standardHeaders: true,
  legacyHeaders: false,
  validate: false,
  keyGenerator: (req) => req.ip || req.socket.remoteAddress || 'unknown',
});

// ─── Отправка кода ────────────────────────────────────────────────────
router.post('/otp/send', otpLimiter, async (req, res) => {
  try {
    const phone = normalizePhone(req.body?.phone);
    if (!phone || phone.length < 12) {
      res.status(400).json({ error: 'Укажите корректный номер телефона' });
      return;
    }

    const code = generateCode();
    otpStore.set(phone, { code, expiresAt: Date.now() + OTP_TTL_MS, attempts: 0 });

    // В production здесь отправка SMS через провайдера (Twilio и т.п.).
    // В dev-режиме код логируется и возвращается клиенту (devCode).
    console.log(`  📱 OTP для ${phone}: ${code}`);
    res.json({
      ok: true,
      phone,
      devCode: process.env.NODE_ENV === 'production' ? undefined : code,
    });
  } catch (error) {
    console.error('OTP send error:', error);
    res.status(500).json({ error: 'Ошибка сервера' });
  }
});

// ─── Проверка кода → вход или регистрация ─────────────────────────────
router.post('/otp/verify', otpLimiter, async (req, res) => {
  try {
    const phone = normalizePhone(req.body?.phone);
    const code = String(req.body?.code || '').replace(/\D/g, '');
    if (!phone || !code) {
      res.status(400).json({ error: 'Телефон и код обязательны' });
      return;
    }

    const entry = otpStore.get(phone);
    if (!entry || entry.expiresAt < Date.now()) {
      otpStore.delete(phone);
      res.status(400).json({ error: 'Код истёк, запросите новый' });
      return;
    }
    if (entry.attempts >= OTP_MAX_ATTEMPTS) {
      otpStore.delete(phone);
      res.status(400).json({ error: 'Слишком много попыток, запросите новый код' });
      return;
    }
    if (entry.code !== code) {
      entry.attempts++;
      res.status(400).json({ error: 'Неверный код' });
      return;
    }
    otpStore.delete(phone);

    let user = await prisma.user.findUnique({ where: { phone }, select: USER_SELECT });
    const isNew = !user;
    if (!user) {
      // Регистрация по телефону — аккаунт создаётся автоматически
      const clientIp = req.ip || req.socket.remoteAddress || null;
      user = await prisma.user.create({
        data: {
          phone,
          // Временный username (заменяется на шаге регистрации); гарантированно уникален
          username: 'u' + Date.now().toString(36) + Math.floor(Math.random() * 1e6).toString(36),
          displayName: '',
          registrationIp: clientIp,
        },
        select: USER_SELECT,
      });
    }

    await prisma.user.update({
      where: { id: user.id },
      data: { isOnline: true, lastSeen: new Date() },
    });

    const token = jwt.sign({ userId: user.id }, config.jwtSecret, { expiresIn: '30d' });
    res.json({ token, user: { ...user, isOnline: true }, isNew });
  } catch (error) {
    console.error('OTP verify error:', error);
    res.status(500).json({ error: 'Ошибка сервера' });
  }
});

// ─── Текущий пользователь ─────────────────────────────────────────────
router.get('/me', authenticateToken, async (req: AuthRequest, res) => {
  try {
    const user = await prisma.user.findUnique({
      where: { id: req.userId },
      select: USER_SELECT,
    });

    if (!user) {
      res.status(404).json({ error: 'Пользователь не найден' });
      return;
    }

    res.json({ user });
  } catch {
    res.status(500).json({ error: 'Ошибка сервера' });
  }
});

export default router;