import 'package:flutter/material.dart';

import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx/pages/auth_page.dart';
import 'package:tmessage/src/vx/pages/chat_page.dart';
import 'package:tmessage/src/vx_store.dart';

/// Корень приложения — порт `App.tsx` + `main.tsx` референса.
///
/// Тема берётся из дизайн-системы Vortex (тёмная, accent #6366f1).
class VxApp extends StatefulWidget {
  const VxApp({super.key});

  @override
  State<VxApp> createState() => _VxAppState();
}

class _VxAppState extends State<VxApp> {
  final VxStore _store = VxStore.instance;

  @override
  void initState() {
    super.initState();
    // Порт `checkAuth()`: восстанавливаем сессию и грузим чаты.
    WidgetsBinding.instance.addPostFrameCallback((_) => _store.checkAuth());
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'TMessage',
      debugShowCheckedModeBanner: false,
      theme: _theme(),
      home: ListenableBuilder(
        listenable: _store,
        builder: (context, _) {
          if (_store.authLoading) return const _BootScreen();
          return _store.isAuthorized
              ? const VxChatPage()
              : const VxAuthPage();
        },
      ),
    );
  }

  ThemeData _theme() {
    final base = ThemeData.dark(useMaterial3: true);
    return base.copyWith(
      scaffoldBackgroundColor: Vx.surface,
      canvasColor: Vx.surface,
      colorScheme: base.colorScheme.copyWith(
        primary: Vx.accent,
        secondary: Vx.purple,
        surface: Vx.surface,
        onSurface: Vx.white,
        error: Vx.red,
      ),
      textTheme: base.textTheme.apply(
        bodyColor: Vx.white,
        displayColor: Vx.white,
      ),
      splashFactory: InkSparkle.splashFactory,
      hoverColor: Vx.surfaceHover,
      dividerColor: Vx.border,
      tooltipTheme: const TooltipThemeData(
        decoration: BoxDecoration(
          color: Vx.surfaceTertiary,
          borderRadius: BorderRadius.all(Radius.circular(Vx.rSm)),
        ),
        textStyle: TextStyle(fontSize: 12, color: Vx.zinc200),
      ),
      scrollbarTheme: ScrollbarThemeData(
        thumbColor: WidgetStateProperty.all(const Color(0x1AFFFFFF)),
        thickness: WidgetStateProperty.all(6),
        radius: const Radius.circular(3),
      ),
    );
  }
}

/// Экран загрузки (порт `VortexLoader` + «Загрузка...»).
class _BootScreen extends StatelessWidget {
  const _BootScreen();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      backgroundColor: Vx.surface,
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            VortexLoader(),
            SizedBox(height: 16),
            Text('Загрузка...', style: TextStyle(fontSize: 13, color: Vx.zinc500)),
          ],
        ),
      ),
    );
  }
}