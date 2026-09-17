import { useState, useEffect, useRef, FormEvent } from 'react';
import { motion, AnimatePresence } from 'framer-motion';
import { useAuthStore } from '../stores/authStore';
import { useLang } from '../lib/i18n';
import { api } from '../lib/api';
import { ArrowRight, ChevronDown, Check, RotateCcw, Globe, Server } from 'lucide-react';
import { getServerBase, setServerBase, isNativeShell } from '../lib/server';


/** Страны СНГ: код + маска (# = цифра). */
const COUNTRIES = [
  { code: 'RU', dial: '+7', flag: '🇷🇺', name: 'Россия', mask: '(###) ###-##-##' },
  { code: 'BY', dial: '+375', flag: '🇧🇾', name: 'Беларусь', mask: '## ###-##-##' },
  { code: 'UA', dial: '+380', flag: '🇺🇦', name: 'Украина', mask: '## ###-##-##' },
  { code: 'KZ', dial: '+7', flag: '🇰🇿', name: 'Казахстан', mask: '(###) ###-##-##' },
  { code: 'UZ', dial: '+998', flag: '🇺🇿', name: 'Узбекистан', mask: '## ###-##-##' },
  { code: 'KG', dial: '+996', flag: '🇰🇬', name: 'Кыргызстан', mask: '### ###-###' },
  { code: 'TJ', dial: '+992', flag: '🇹🇯', name: 'Таджикистан', mask: '### ##-##-##' },
  { code: 'TM', dial: '+993', flag: '🇹🇲', name: 'Туркменистан', mask: '# ###-##-##' },
  { code: 'AM', dial: '+374', flag: '🇦🇲', name: 'Армения', mask: '## ##-##-##' },
  { code: 'AZ', dial: '+994', flag: '🇦🇿', name: 'Азербайджан', mask: '## ###-##-##' },
  { code: 'MD', dial: '+373', flag: '🇲🇩', name: 'Молдова', mask: '### ##-##-##' },
  { code: 'GE', dial: '+995', flag: '🇬🇪', name: 'Грузия', mask: '### ##-##-##' },
];

/** Форматирует цифры по маске: «1234567890» → «(123) 456-78-90». */
function applyMask(digits: string, mask: string): string {
  let out = '';
  let di = 0;
  for (const ch of mask) {
    if (di >= digits.length) break;
    if (ch === '#') { out += digits[di]; di++; }
    else out += ch;
  }
  return out;
}

/** Сколько цифр вмещает маска. */
function maskCapacity(mask: string): number {
  return (mask.match(/#/g) ?? []).length;
}

/** Убирает маску, оставляя только цифры. */
function extractDigits(s: string): string {
  return s.replace(/\D/g, '');
}

/** Русские названия месяцев (значение в поле — номер 1..12). */
const MONTHS_RU = ['января', 'февраля', 'марта', 'апреля', 'мая', 'июня', 'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря'];

export default function AuthPage() {
  const [step, setStep] = useState<'phone' | 'code' | 'username' | 'profile' | 'birthday' | 'done'>('phone');
  const [country, setCountry] = useState(COUNTRIES[0]);
  const [pickerOpen, setPickerOpen] = useState(false);
  const [national, setNational] = useState('');
  const [code, setCode] = useState('');
  const [devCode, setDevCode] = useState<string | null>(null);
  const [error, setError] = useState('');
  const [busy, setBusy] = useState(false);
  const [resendIn, setResendIn] = useState(0);
  const [isNewUser, setIsNewUser] = useState(false);
  const [username, setUsername] = useState('');
  const [usernameState, setUsernameState] = useState<'idle' | 'checking' | 'ok' | 'taken' | 'bad'>('idle');
  const [firstName, setFirstName] = useState('');
  const [surname, setSurname] = useState('');
  const [bDay, setBDay] = useState('');
  const [bMonth, setBMonth] = useState('');
  const [bYear, setBYear] = useState('');
  const codeRef = useRef<HTMLInputElement>(null);
  const usernameRef = useRef<HTMLInputElement>(null);
  // Адрес сервера — нужен только в нативной оболочке (Android/iOS), где origin не сервер
  const [serverAddr, setServerAddr] = useState(getServerBase());
  const nativeShell = isNativeShell();
  const { sendOtp, verifyOtp, updateUser } = useAuthStore();
  const { t, lang, setLang } = useLang();

  const fullPhone = `${country.dial}${national}`;
  const isSetup = step === 'username' || step === 'profile' || step === 'birthday';

  // Если уже авторизованы, но профиль не завершён (имя не задано) — сразу на добор профиля
  useEffect(() => {
    const { token, user } = useAuthStore.getState();
    if (token && user && !user.displayName) {
      setIsNewUser(true);
      setStep('username');
    }
  }, []);

  // Автопроверка username (депаунс)
  useEffect(() => {
    const u = username.trim().toLowerCase();
    if (!u) { setUsernameState('idle'); return; }
    if (!/^[a-z][a-z0-9_]{2,19}$/.test(u)) { setUsernameState('bad'); return; }
    setUsernameState('checking');
    const id = setTimeout(async () => {
      try {
        const r = await api.checkUsername(u);
        setUsernameState(r.available ? 'ok' : 'taken');
      } catch { setUsernameState('idle'); }
    }, 400);
    return () => clearTimeout(id);
  }, [username]);

  // Автофокус на поле кода / username
  useEffect(() => {
    if (step === 'code') codeRef.current?.focus();
    if (step === 'username') usernameRef.current?.focus();
  }, [step]);

  // Таймер повторной отправки
  useEffect(() => {
    if (resendIn <= 0) return;
    const id = setTimeout(() => setResendIn((s) => s - 1), 1000);
    return () => clearTimeout(id);
  }, [resendIn]);

  const handleSend = async (e: FormEvent) => {
    e.preventDefault();
    if (national.length < maskCapacity(country.mask)) {
      setError('Введите номер полностью');
      return;
    }
    setError(''); setBusy(true);
    try {
      const dc = await sendOtp(fullPhone);
      setDevCode(dc);
      setResendIn(30);
      setStep('code');
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : 'Ошибка отправки');
    } finally { setBusy(false); }
  };

  const handleVerify = async (e: FormEvent) => {
    e.preventDefault();
    if (code.length < 4) { setError('Код из 4–6 цифр'); return; }
    setError(''); setBusy(true);
    try {
      const isNew = await verifyOtp(fullPhone, code);
      if (isNew) {
        setIsNewUser(true);
        setStep('username');
      }
      // Для существующего юзера App сам переключится на чаты (token установлен)
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : 'Неверный код');
    } finally { setBusy(false); }
  };

  /** Шаг 1: выбрать username. */
  const handleUsername = async (e: FormEvent) => {
    e.preventDefault();
    const u = username.trim().toLowerCase();
    if (!/^[a-z][a-z0-9_]{2,19}$/.test(u)) { setError('3–20 символов: латиница и цифры, начинается с буквы'); return; }
    setError(''); setBusy(true);
    try {
      const r = await api.checkUsername(u);
      if (!r.available) { setError('Этот username уже занят'); setBusy(false); return; }
      // Переносим username в поле имени (можно изменить)
      if (!firstName.trim()) {
        setFirstName(u.charAt(0).toUpperCase() + u.slice(1));
      }
      setStep('profile');
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : 'Ошибка проверки');
    } finally { setBusy(false); }
  };

  /** Шаг 2: имя и фамилия (необязательные) → Шаг 3. */
  const handleProfile = (e: FormEvent) => {
    e.preventDefault();
    setError('');
    setStep('birthday');
  };

  /** Шаг 3: день рождения (можно пропустить) → сохраняем всё и входим. */
  const handleBirthday = async (e?: FormEvent) => {
    e?.preventDefault();
    setError(''); setBusy(true);
    try {
      const birthday =
        bDay && bMonth && bYear
          ? `${bYear}-${bMonth.padStart(2, '0')}-${bDay.padStart(2, '0')}`
          : undefined;
      const updated = await api.updateProfile({
        username: username.trim().toLowerCase(),
        displayName: firstName.trim() || undefined,
        surname: surname.trim() || undefined,
        birthday,
      });
      updateUser(updated);
      setStep('done'); // профиль завершён → App переключит на чаты (displayName заполнен)
    } catch (err: unknown) {
      setError(err instanceof Error ? err.message : 'Не удалось сохранить профиль');
      setBusy(false);
      return;
    }
    setBusy(false);
  };

  /** Пропустить день рождения. */
  const skipBirthday = () => { setBDay(''); setBMonth(''); setBYear(''); handleBirthday(); };

  const backToPhone = () => {
    setStep('phone'); setCode(''); setDevCode(null); setError('');
  };

  const pad2 = (v: string, max: number) => extractDigits(v).slice(0, max);
  return (
    <motion.div
      initial={{ opacity: 0 }}
      animate={{ opacity: 1 }}
      exit={{ opacity: 0 }}
      className="h-full flex items-center justify-center relative overflow-hidden bg-surface"
    >
      {/* Анимированный фон */}
      <div className="absolute inset-0 pointer-events-none">
        <div className="absolute top-1/2 left-1/2 -translate-x-1/2 -translate-y-1/2 w-[800px] h-[800px] opacity-20">
          <div className="absolute inset-0 rounded-full bg-gradient-to-r from-tm-600/30 to-purple-600/30 blur-[120px] animate-pulse" />
        </div>
        <div className="absolute top-20 left-20 w-72 h-72 bg-tm-500/10 rounded-full blur-[100px]" />
        <div className="absolute bottom-20 right-20 w-96 h-96 bg-purple-500/10 rounded-full blur-[100px]" />
      </div>

      {/* Переключатель языка — справа сверху */}
      <button
        type="button"
        onClick={() => setLang(lang === 'ru' ? 'en' : 'ru')}
        className="absolute top-4 right-4 z-20 flex items-center gap-1.5 px-3 py-2 rounded-full bg-white/5 border border-white/10 text-zinc-300 hover:text-white hover:border-tm-500/50 transition-all text-sm"
        title={lang === 'ru' ? 'Switch to English' : 'Переключить на русский'}
      >
        <Globe size={15} />
        {lang === 'ru' ? 'RU' : 'EN'}
      </button>

      <motion.div
        initial={{ scale: 0.95, y: 20 }}
        animate={{ scale: 1, y: 0 }}
        transition={{ duration: 0.4, ease: 'easeOut' }}
        className="relative z-10 w-full max-w-md mx-4"
      >
        <div className="glass-strong rounded-3xl p-8 shadow-2xl shadow-tm-500/5">
          {/* Логотип */}
          <div className="flex flex-col items-center mb-8">
            <motion.div
              initial={{ rotate: -180, scale: 0 }}
              animate={{ rotate: 0, scale: 1 }}
              transition={{ duration: 0.6, type: 'spring', bounce: 0.4 }}
            >
              <img
                src="/logo.png"
                alt="TMessage"
                className="w-20 h-20 rounded-2xl shadow-lg shadow-tm-500/30 object-cover"
              />
            </motion.div>
            <h1 className="text-2xl font-bold gradient-text mt-4">TMessage</h1>
            <p className="text-zinc-500 text-sm mt-1">{t('modernMessengerShort')}</p>
          </div>

          <AnimatePresence mode="wait">
            {step === 'phone' && (
              <motion.form
                key="phone"
                initial={{ opacity: 0, x: -20 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -20 }}
                transition={{ duration: 0.2 }}
                onSubmit={handleSend}
                className="space-y-4"
              >
                <label className="block text-sm font-medium text-zinc-400 mb-1.5">
                  {t('phoneLabel')}
                </label>

                {/* Страна + номер */}
                <div className="flex gap-2">
                  <div className="relative">
                    <button
                      type="button"
                      onClick={() => setPickerOpen(!pickerOpen)}
                      className="flex items-center gap-1.5 px-3 py-3 rounded-xl bg-white/5 border border-white/10 text-white hover:border-tm-500/50 transition-all h-[50px]"
                    >
                      <span className="text-lg leading-none">{country.flag}</span>
                      <span className="text-sm">{country.dial}</span>
                      <ChevronDown size={14} className="text-zinc-500" />
                    </button>
                    <AnimatePresence>
                      {pickerOpen && (
                        <motion.ul
                          initial={{ opacity: 0, y: -6 }}
                          animate={{ opacity: 1, y: 0 }}
                          exit={{ opacity: 0, y: -6 }}
                          className="absolute z-20 mt-2 w-64 max-h-72 overflow-y-auto rounded-xl bg-surface-secondary border border-white/10 shadow-xl py-1"
                        >
                          {COUNTRIES.map((c) => (
                            <li key={c.code + c.dial}>
                              <button
                                type="button"
                                onClick={() => { setCountry(c); setNational(''); setPickerOpen(false); setError(''); }}
                                className="w-full flex items-center gap-2.5 px-3 py-2.5 text-sm text-zinc-300 hover:bg-white/5 hover:text-white transition-colors"
                              >
                                <span className="text-base">{c.flag}</span>
                                <span className="flex-1 text-left">{c.name}</span>
                                <span className="text-zinc-500">{c.dial}</span>
                                {country.code === c.code && <Check size={14} className="text-tm-400" />}
                              </button>
                            </li>
                          ))}
                        </motion.ul>
                      )}
                    </AnimatePresence>
                  </div>

                  <input
                    inputMode="tel"
                    value={national}
                    onChange={(e) => {
                      const digits = extractDigits(e.target.value).slice(0, maskCapacity(country.mask));
                      setNational(applyMask(digits, country.mask));
                      setError('');
                    }}
                    placeholder={country.mask.replace(/#/g, '*')}
                    className="flex-1 min-w-0 px-4 py-3 rounded-xl bg-white/5 border border-white/10 text-white placeholder-zinc-600 focus:border-tm-500/50 focus:ring-1 focus:ring-tm-500/25 transition-all tracking-wider h-[50px]"
                    autoComplete="tel-national"
                  />
                </div>

                {error && <p className="text-sm text-red-400">{error}</p>}

                <motion.button
                  whileHover={{ scale: 1.01 }}
                  whileTap={{ scale: 0.99 }}
                  disabled={busy}
                  type="submit"
                  className="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-tm-500 to-purple-600 text-white font-medium shadow-lg shadow-tm-500/25 hover:shadow-tm-500/40 transition-all duration-200 flex items-center justify-center gap-2 disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {busy ? (
                    <div className="w-5 h-5 border-2 border-white/30 border-t-white rounded-full animate-spin" />
                  ) : (
                    <>
                      Получить код
                      <ArrowRight size={18} />
                    </>
                  )}
                </motion.button>
              </motion.form>
            )}

            {/* ─── Шаг: код подтверждения ─── */}
            {step === 'code' && (
              <motion.form
                key="code"
                initial={{ opacity: 0, x: 20 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: 20 }}
                transition={{ duration: 0.2 }}
                onSubmit={handleVerify}
                className="space-y-4"
              >
                <div className="text-center mb-2">
                  <p className="text-sm text-zinc-400">
                    Код отправлен на <span className="text-white font-medium">{fullPhone}</span>
                  </p>
                  <button
                    type="button"
                    onClick={backToPhone}
                    className="text-xs text-tm-400 hover:text-tm-300 mt-1 inline-flex items-center gap-1"
                  >
                    <RotateCcw size={12} /> Изменить номер
                  </button>
                </div>

                <input
                  ref={codeRef}
                  inputMode="numeric"
                  value={code}
                  onChange={(e) => {
                    setCode(extractDigits(e.target.value).slice(0, 6));
                    setError('');
                  }}
                  placeholder="* * * * * *"
                  className="w-full px-4 py-3 rounded-xl bg-white/5 border border-white/10 text-white placeholder-zinc-600 focus:border-tm-500/50 focus:ring-1 focus:ring-tm-500/25 transition-all text-center text-2xl tracking-[0.5em]"
                  maxLength={6}
                />

                {devCode && (
                  <div className="rounded-xl bg-amber-500/10 border border-amber-500/20 px-4 py-2.5 text-center">
                    <p className="text-xs text-amber-300/80">Dev-режим: ваш код</p>
                    <p className="text-lg font-bold text-amber-300 tracking-widest">{devCode}</p>
                  </div>
                )}

                {error && <p className="text-sm text-red-400 text-center">{error}</p>}

                <motion.button
                  whileHover={{ scale: 1.01 }}
                  whileTap={{ scale: 0.99 }}
                  disabled={busy || code.length < 4}
                  type="submit"
                  className="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-tm-500 to-purple-600 text-white font-medium shadow-lg shadow-tm-500/25 hover:shadow-tm-500/40 transition-all duration-200 flex items-center justify-center gap-2 disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {busy ? (
                    <div className="w-5 h-5 border-2 border-white/30 border-t-white rounded-full animate-spin" />
                  ) : (
                    <>
                      Подтвердить
                      <ArrowRight size={18} />
                    </>
                  )}
                </motion.button>

                <button
                  type="button"
                  disabled={resendIn > 0 || busy}
                  onClick={async () => {
                    try {
                      setBusy(true);
                      const dc = await sendOtp(fullPhone);
                      setDevCode(dc);
                      setResendIn(30);
                    } catch { /* ошибка уже в сторе */ }
                    finally { setBusy(false); }
                  }}
                  className="w-full text-xs text-zinc-500 hover:text-zinc-300 transition-colors disabled:opacity-40"
                >
                  {resendIn > 0 ? `Отправить повторно через ${resendIn} с` : 'Отправить код повторно'}
                </button>
              </motion.form>
            )}

            {/* ─── Шаг: username ─── */}
            {step === 'username' && (
              <motion.form
                key="username"
                initial={{ opacity: 0, x: 20 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -20 }}
                transition={{ duration: 0.2 }}
                onSubmit={handleUsername}
                className="space-y-4"
              >
                <div className="text-center mb-2">
                  <p className="text-sm text-zinc-400">Придумайте имя пользователя</p>
                  <p className="text-xs text-zinc-600 mt-1">По нему вас смогут найти в TMessage</p>
                </div>

                <div className="relative">
                  <span className="absolute left-4 top-1/2 -translate-y-1/2 text-zinc-500 text-lg select-none">@</span>
                  <input
                    ref={usernameRef}
                    value={username}
                    onChange={(e) => {
                      setUsername(
                        e.target.value
                          .toLowerCase()
                          .replace(/[^a-z0-9_]/g, '')
                          .replace(/^[0-9_]+/, '') // первый символ — только буква
                          .slice(0, 20),
                      );
                      setError('');
                    }}
                    placeholder="username"
                    className="w-full pl-7 pr-12 py-3 rounded-xl bg-white/5 border border-white/10 text-white placeholder-zinc-600 focus:border-tm-500/50 focus:ring-1 focus:ring-tm-500/25 transition-all h-[50px]"
                    autoComplete="off"
                    spellCheck={false}
                  />
                  <span className="absolute right-4 top-1/2 -translate-y-1/2">
                    {usernameState === 'checking' && <div className="w-4 h-4 border-2 border-zinc-600 border-t-tm-400 rounded-full animate-spin" />}
                    {usernameState === 'ok' && <Check size={18} className="text-emerald-400" />}
                    {usernameState === 'taken' && <span className="text-red-400 text-lg leading-none">×</span>}
                  </span>
                </div>
                {usernameState === 'taken' && <p className="text-xs text-red-400">Этот username уже занят</p>}
                {usernameState === 'bad' && <p className="text-xs text-amber-400/80">3–20 символов: латиница и цифры, начинается с буквы</p>}
                {error && <p className="text-sm text-red-400">{error}</p>}

                <motion.button
                  whileHover={{ scale: 1.01 }}
                  whileTap={{ scale: 0.99 }}
                  disabled={busy || usernameState !== 'ok'}
                  type="submit"
                  className="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-tm-500 to-purple-600 text-white font-medium shadow-lg shadow-tm-500/25 hover:shadow-tm-500/40 transition-all duration-200 flex items-center justify-center gap-2 disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {busy ? (
                    <div className="w-5 h-5 border-2 border-white/30 border-t-white rounded-full animate-spin" />
                  ) : (
                    <>Далее<ArrowRight size={18} /></>
                  )}
                </motion.button>
              </motion.form>
            )}

            {/* ─── Шаг: имя и фамилия (необязательно) ─── */}
            {step === 'profile' && (
              <motion.form
                key="profile"
                initial={{ opacity: 0, x: 20 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -20 }}
                transition={{ duration: 0.2 }}
                onSubmit={handleProfile}
                className="space-y-4"
              >
                <div className="text-center mb-2">
                  <p className="text-sm text-zinc-400">Как вас зовут?</p>
                  <p className="text-xs text-zinc-600 mt-1">Необязательно — можно заполнить позже</p>
                </div>

                <input
                  value={firstName}
                  onChange={(e) => setFirstName(e.target.value.slice(0, 50))}
                  placeholder="Имя"
                  className="w-full px-4 py-3 rounded-xl bg-white/5 border border-white/10 text-white placeholder-zinc-600 focus:border-tm-500/50 focus:ring-1 focus:ring-tm-500/25 transition-all h-[50px]"
                />
                <input
                  value={surname}
                  onChange={(e) => setSurname(e.target.value.slice(0, 50))}
                  placeholder="Фамилия (необязательно)"
                  className="w-full px-4 py-3 rounded-xl bg-white/5 border border-white/10 text-white placeholder-zinc-600 focus:border-tm-500/50 focus:ring-1 focus:ring-tm-500/25 transition-all h-[50px]"
                />
                {error && <p className="text-sm text-red-400">{error}</p>}

                <motion.button
                  whileHover={{ scale: 1.01 }}
                  whileTap={{ scale: 0.99 }}
                  type="submit"
                  className="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-tm-500 to-purple-600 text-white font-medium shadow-lg shadow-tm-500/25 hover:shadow-tm-500/40 transition-all duration-200 flex items-center justify-center gap-2"
                >
                  Далее<ArrowRight size={18} />
                </motion.button>
              </motion.form>
            )}

            {/* ─── Шаг: день рождения (можно пропустить) ─── */}
            {step === 'birthday' && (
              <motion.form
                key="birthday"
                initial={{ opacity: 0, x: 20 }}
                animate={{ opacity: 1, x: 0 }}
                exit={{ opacity: 0, x: -20 }}
                transition={{ duration: 0.2 }}
                onSubmit={handleBirthday}
                className="space-y-4"
              >
                <div className="text-center mb-2">
                  <p className="text-sm text-zinc-400">Ваш день рождения</p>
                  <p className="text-xs text-zinc-600 mt-1">Необязательно — друзья увидят его в профиле</p>
                </div>

                <div className="flex gap-2">
                  {/* День: ввод или выбор */}
                  <div className="relative w-1/4">
                    <input
                      inputMode="numeric"
                      value={bDay}
                      onChange={(e) => setBDay(extractDigits(e.target.value).slice(0, 2))}
                      placeholder="ДД"
                      className="w-full px-2 py-3 rounded-xl bg-white/5 border border-white/10 text-white placeholder-zinc-600 focus:border-tm-500/50 text-center h-[50px]"
                      maxLength={2}
                    />
                  </div>
                  {/* Месяц: селект с названием, значение — номер */}
                  <div className="relative flex-1">
                    <select
                      value={bMonth}
                      onChange={(e) => setBMonth(e.target.value)}
                      className="w-full appearance-none px-3 py-3 rounded-xl bg-white/5 border border-white/10 text-white focus:border-tm-500/50 text-center h-[50px] cursor-pointer"
                      style={{ backgroundColor: '#1c1c2e' }}
                    >
                      <option value="" disabled className="bg-[#1c1c2e]">Месяц</option>
                      {MONTHS_RU.map((name, i) => (
                        <option key={name} value={String(i + 1)} className="bg-[#1c1c2e]">
                          {i + 1}. {name}
                        </option>
                      ))}
                    </select>
                    <ChevronDown size={14} className="absolute right-3 top-1/2 -translate-y-1/2 text-zinc-500 pointer-events-none" />
                  </div>
                  {/* Год: ввод или выбор */}
                  <div className="relative w-1/4">
                    <input
                      inputMode="numeric"
                      value={bYear}
                      onChange={(e) => setBYear(extractDigits(e.target.value).slice(0, 4))}
                      placeholder="ГГГГ"
                      className="w-full px-2 py-3 rounded-xl bg-white/5 border border-white/10 text-white placeholder-zinc-600 focus:border-tm-500/50 text-center h-[50px]"
                      maxLength={4}
                    />
                  </div>
                </div>
                {error && <p className="text-sm text-red-400">{error}</p>}

                <motion.button
                  whileHover={{ scale: 1.01 }}
                  whileTap={{ scale: 0.99 }}
                  disabled={busy}
                  type="submit"
                  className="w-full py-3 px-4 rounded-xl bg-gradient-to-r from-tm-500 to-purple-600 text-white font-medium shadow-lg shadow-tm-500/25 hover:shadow-tm-500/40 transition-all duration-200 flex items-center justify-center gap-2 disabled:opacity-50 disabled:cursor-not-allowed"
                >
                  {busy ? (
                    <div className="w-5 h-5 border-2 border-white/30 border-t-white rounded-full animate-spin" />
                  ) : (
                    <>Завершить регистрацию<Check size={18} /></>
                  )}
                </motion.button>

                <button
                  type="button"
                  disabled={busy}
                  onClick={skipBirthday}
                  className="w-full text-xs text-zinc-500 hover:text-zinc-300 transition-colors disabled:opacity-40"
                >
                  Пропустить
                </button>
              </motion.form>
            )}
          </AnimatePresence>

          {/* Адрес сервера — только в мобильном приложении (WebView не знает, где сервер) */}
          {nativeShell && (
            <div className="mt-6 pt-4 border-t border-white/10">
              <label className="text-xs text-zinc-500 flex items-center gap-1.5 mb-1.5">
                <Server size={13} /> Адрес сервера
              </label>
              <div className="flex gap-2">
                <input
                  value={serverAddr}
                  onChange={(e) => setServerAddr(e.target.value)}
                  placeholder="http://192.168.0.13:4000"
                  autoCapitalize="none"
                  autoCorrect="off"
                  className="flex-1 px-3 py-2.5 rounded-xl bg-white/5 border border-white/10 text-white placeholder-zinc-600 focus:border-tm-500/50 text-sm"
                />
                <button
                  type="button"
                  onClick={() => {
                    setServerBase(serverAddr);
                    window.location.reload();
                  }}
                  className="px-4 py-2.5 rounded-xl bg-gradient-to-r from-tm-500 to-purple-600 text-white text-sm font-medium"
                >
                  OK
                </button>
              </div>
              <p className="text-[11px] text-zinc-600 mt-1.5">
                Адрес компьютера с запущенным TMessage в вашей сети
              </p>
            </div>
          )}

        </div>
      </motion.div>
    </motion.div>
  );
}



