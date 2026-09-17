import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/ui/phone_field.dart';
import 'package:tmessage/src/vx_store.dart';

/// Экран авторизации — порт `AuthPage.tsx`.
///
/// Отличие от референса одно: вместо username+пароль у нас номер телефона
/// и OTP-код (как было в TMessage). Вёрстка, анимации и стили — 1:1.
class VxAuthPage extends StatefulWidget {
  const VxAuthPage({super.key});

  @override
  State<VxAuthPage> createState() => _VxAuthPageState();
}

class _VxAuthPageState extends State<VxAuthPage> {
  final VxStore _store = VxStore.instance;
  final TextEditingController _code = TextEditingController();

  /// Полный номер из поля с кодом страны (+7XXXXXXXXXX) или null.
  String? _phoneFull;

  /// Шаг 1 — ввод номера, шаг 2 — ввод кода.
  bool _codeStep = false;
  bool _loading = false;
  String _error = '';
  /// Dev-код, который вернул сервер (SMS-провайдера ещё нет).
  String? _devCode;

  @override
  void dispose() {
    _code.dispose();
    super.dispose();
  }

  /// Текущий номер: из поля с маской, фолбэк — старая нормализация.
  String get _normalized => _phoneFull ?? '';

  Future<void> _requestCode() async {
    if (_phoneFull == null) {
      setState(() => _error = 'Введите номер полностью');
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    String? dev;
    try {
      dev = await _store.sendOtp(_normalized);
    } catch (e) {
      dev = null;
      _store.lastError = 'Не удалось связаться с сервером';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (dev == null && _store.lastError != null) {
        _error = _store.lastError!;
      } else {
        _codeStep = true;
        _devCode = dev;
        // Dev-режим: код доступен — сразу подставляем, чтобы вход был в один тап.
        if (dev != null && dev.isNotEmpty) _code.text = dev;
      }
    });
  }

  Future<void> _verify() async {
    if (_code.text.trim().length < 4) {
      setState(() => _error = 'Введите код из SMS');
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    bool ok;
    try {
      ok = await _store.verifyOtp(_normalized, _code.text.trim());
    } catch (_) {
      ok = false;
      _store.lastError = 'Не удалось связаться с сервером';
    }
    if (!mounted) return;
    setState(() {
      _loading = false;
      if (!ok) _error = _store.lastError ?? 'Неверный код';
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Vx.surface,
      body: Stack(
        children: <Widget>[
          const _AuthBackground(),
          Center(
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 448),
                child: _buildCard(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCard() {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        VxGlassCard(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _buildLogo(),
              const SizedBox(height: 28),
              if (!_codeStep) ..._buildPhoneStep() else ..._buildCodeStep(),
              if (_error.isNotEmpty) ...<Widget>[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
                  decoration: BoxDecoration(
                    color: Vx.red.withValues(alpha: 0.1),
                    borderRadius: BorderRadius.circular(Vx.rSm),
                    border: Border.all(color: Vx.red.withValues(alpha: 0.3)),
                  ),
                  child: Row(
                    children: <Widget>[
                      const Icon(Icons.error_outline, size: 16, color: Vx.red),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          _error,
                          style: const TextStyle(fontSize: 13, color: Vx.red),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        const SizedBox(height: 16),
        const Text(
          'Входя в аккаунт, вы соглашаетесь с условиями сервиса',
          style: TextStyle(fontSize: 12, color: Vx.zinc600),
        ),
      ],
    );
  }

  /// Логотип + градиентное название (порт блока с logo.png).
  Widget _buildLogo() {
    return Column(
      children: <Widget>[
        Container(
          width: 80,
          height: 80,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Vx.rLg),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: Vx.vortex500.withValues(alpha: 0.3),
                blurRadius: 24,
                offset: const Offset(0, 8),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Vx.rLg),
            child: Image.asset(
              'assets/icon.png',
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => Container(
                color: Vx.vortex600,
                alignment: Alignment.center,
                child: const Icon(Icons.forum_rounded, size: 40, color: Vx.white),
              ),
            ),
          ),
        ),
        const SizedBox(height: 16),
        const VxGradientText('TMessage', fontSize: 24),
        const SizedBox(height: 4),
        const Text(
          'Современный мессенджер',
          style: TextStyle(fontSize: 13, color: Vx.zinc500),
        ),
      ],
    );
  }
  /// Шаг 1: номер телефона → «Получить код».
  List<Widget> _buildPhoneStep() {
    return <Widget>[
      const VxLabel('Номер телефона'),
      VxPhoneField(
        autofocus: true,
        onChanged: (full) {
          _phoneFull = full;
          if (_error.isNotEmpty) setState(() => _error = '');
        },
      ),
      const SizedBox(height: 24),
      VxPrimaryButton(
        label: 'Получить код',
        icon: Icons.arrow_forward_rounded,
        loading: _loading,
        onTap: _requestCode,
      ),
    ];
  }

  /// Шаг 2: код из SMS → «Войти».
  List<Widget> _buildCodeStep() {
    return <Widget>[
      Row(
        children: <Widget>[
          const Expanded(
            child: Text(
              'Введите код из SMS',
              style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
                color: Vx.white,
              ),
            ),
          ),
          TextButton(
            onPressed: () => setState(() {
              _codeStep = false;
              _code.clear();
              _error = '';
            }),
            child: const Text(
              'Изменить номер',
              style: TextStyle(fontSize: 12, color: Vx.vortex400),
            ),
          ),
        ],
      ),
      const SizedBox(height: 4),
      Text(
        'Код отправлен на $_normalized',
        style: const TextStyle(fontSize: 13, color: Vx.zinc500),
      ),
      const SizedBox(height: 16),
      const VxLabel('Код подтверждения'),
      VxTextField(
        controller: _code,
        hint: '000000',
        autofocus: true,
        keyboardType: TextInputType.number,
        onChanged: (_) {
          if (_error.isNotEmpty) setState(() => _error = '');
        },
        onSubmitted: _verify,
        prefix: const Icon(Icons.password_rounded, size: 18, color: Vx.zinc500),
      ),
      if (_devCode != null) ...<Widget>[
        const SizedBox(height: 10),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          decoration: BoxDecoration(
            color: Vx.accentLight,
            borderRadius: BorderRadius.circular(Vx.rSm),
          ),
          child: Row(
            children: <Widget>[
              const Icon(Icons.info_outline, size: 14, color: Vx.vortex300),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Dev-код: $_devCode',
                  style: const TextStyle(fontSize: 12, color: Vx.vortex300),
                ),
              ),
              GestureDetector(
                onTap: () => setState(() => _code.text = _devCode ?? ''),
                child: const Text(
                  'Вставить',
                  style: TextStyle(
                    fontSize: 12,
                    color: Vx.vortex200,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
      const SizedBox(height: 24),
      VxPrimaryButton(
        label: 'Войти',
        icon: Icons.login_rounded,
        loading: _loading,
        onTap: _verify,
      ),
    ];
  }
}

/// Анимированный фон экрана входа (порт блока с blur-«пятнами»).
class _AuthBackground extends StatefulWidget {
  const _AuthBackground();

  @override
  State<_AuthBackground> createState() => _AuthBackgroundState();
}

class _AuthBackgroundState extends State<_AuthBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(seconds: 6),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Positioned.fill(
      child: IgnorePointer(
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) {
            final t = _c.value;
            return Stack(
              children: <Widget>[
                // Центральное «дыхание» градиента (animate-pulse).
                Align(
                  alignment: Alignment.center,
                  child: Opacity(
                    opacity: 0.2 + t * 0.08,
                    child: Container(
                      width: 700,
                      height: 700,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: <Color>[Color(0x4D4F46E5), Color(0x009333EA)],
                        ),
                      ),
                    ),
                  ),
                ),
                // Угловые пятна.
                Positioned(
                  top: 60,
                  left: 60,
                  child: _blob(280, Vx.vortex500),
                ),
                Positioned(
                  bottom: 60,
                  right: 60,
                  child: _blob(360, Vx.purple),
                ),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _blob(double size, Color color) => Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[
              color.withValues(alpha: 0.10),
              color.withValues(alpha: 0.0),
            ],
          ),
        ),
      );
}