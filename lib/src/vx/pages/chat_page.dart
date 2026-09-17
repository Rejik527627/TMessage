import 'dart:async';

import 'package:flutter/material.dart';

import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx/components/chat_view.dart';
import 'package:tmessage/src/vx/components/sidebar.dart';
import 'package:tmessage/src/vx_store.dart';

/// Страница чатов — порт `ChatPage.tsx`.
///
/// На широких экранах: `p-3 gap-3` и два столбца (сайдбар 340px + чат) —
/// ровно как в веб-версии. На узких (мобильных/Android) показываем один
/// столбец: список чатов или открытый диалог.
class VxChatPage extends StatefulWidget {
  const VxChatPage({super.key});

  @override
  State<VxChatPage> createState() => _VxChatPageState();
}

class _VxChatPageState extends State<VxChatPage> {
  final VxStore _store = VxStore.instance;
  StreamSubscription<String>? _toastSub;
  String? _toast;

  @override
  void initState() {
    super.initState();
    // Порт AnimatePresence с уведомлением о доставке отложенного сообщения.
    _toastSub = _store.toastStream.listen((text) {
      if (!mounted) return;
      setState(() => _toast = text);
      Future<void>.delayed(const Duration(seconds: 4), () {
        if (mounted) setState(() => _toast = null);
      });
    });
  }

  @override
  void dispose() {
    _toastSub?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        return Scaffold(
          backgroundColor: Vx.surface,
          body: Stack(
            children: <Widget>[
              LayoutBuilder(
                builder: (context, constraints) {
                  final wide = constraints.maxWidth >= 820;
                  return Padding(
                    padding: const EdgeInsets.all(12),
                    child: wide ? _wide() : _narrow(),
                  );
                },
              ),
              // Тост: «Сообщение доставлено: …».
              AnimatedSwitcher(
                duration: const Duration(milliseconds: 200),
                child: _toast == null
                    ? const SizedBox.shrink()
                    : Positioned(
                        top: 24,
                        left: 0,
                        right: 0,
                        child: VxToast(
                          key: ValueKey<String>(_toast!),
                          icon: Icons.send_rounded,
                          text: _toast!,
                        ),
                      ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// Десктопная раскладка: сайдбар + чат в ряд (`gap-3` = 12px).
  Widget _wide() {
    return Row(
      children: <Widget>[
        const VxSidebar(),
        const SizedBox(width: 12),
        Expanded(child: VxChatView(onBack: () => _store.setActiveChat(null))),
      ],
    );
  }

  /// Мобильная раскладка: либо список чатов, либо открытый чат.
  Widget _narrow() {
    if (_store.activeChatId == null) return const VxSidebar(expanded: true);
    return VxChatView(onBack: () => _store.setActiveChat(null));
  }
}