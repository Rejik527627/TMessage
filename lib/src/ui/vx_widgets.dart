import 'dart:math' as math;

import 'dart:async';

import 'package:flutter/material.dart';

import 'package:tmessage/src/ui/vx.dart';

/// Примитивы дизайн-системы Vortex (порт компонентов веб-клиента).
///
/// Используются всеми экранами TMessage вместо прежнего liquid glass:
/// аватар, кнопки, поля ввода, модальные карточки, лоадер.

/// Тройной вращающийся лоадер (App.tsx → VortexLoader).
class VortexLoader extends StatefulWidget {
  final double size;
  const VortexLoader({super.key, this.size = 48});

  @override
  State<VortexLoader> createState() => _VortexLoaderState();
}

class _VortexLoaderState extends State<VortexLoader>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat();

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: <Widget>[
          _ring(widget.size, Vx.vortex500, 1.0, 1),
          _ring(widget.size - 8, Vx.vortex400, 0.73, -1),
          _ring(widget.size - 16, Vx.vortex300, 0.55, 1),
        ],
      ),
    );
  }

  /// Кольцо-«дуга»: рисуем окружность с gradient-sweep как в Tailwind
  /// `border-t-…` — видимая часть круга вращается с нужной скоростью.
  Widget _ring(double d, Color color, double speed, int dir) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final turns = _c.value * dir * speed;
        return Transform.rotate(
          angle: turns * 2 * math.pi,
          child: CustomPaint(
            size: Size.square(d),
            painter: _ArcPainter(color: color),
          ),
        );
      },
    );
  }
}

/// Дуга в 90° (эквивалент `border-2 border-transparent border-t-<color>`).
class _ArcPainter extends CustomPainter {
  final Color color;
  const _ArcPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromLTWH(1, 1, size.width - 2, size.height - 2),
      -math.pi / 2,
      math.pi / 2,
      false,
      paint,
    );
  }

  @override
  bool shouldRepaint(_ArcPainter old) => old.color != color;
}

/// Градиентный заголовок (`.gradient-text`).
class VxGradientText extends StatelessWidget {
  final String text;
  final double fontSize;
  final FontWeight weight;
  const VxGradientText(
    this.text, {
    super.key,
    this.fontSize = 20,
    this.weight = FontWeight.w700,
  });

  @override
  Widget build(BuildContext context) {
    return ShaderMask(
      shaderCallback: (Rect bounds) => Vx.gradientText.createShader(bounds),
      blendMode: BlendMode.srcIn,
      child: Text(
        text,
        style: TextStyle(fontSize: fontSize, fontWeight: weight, color: Vx.white),
      ),
    );
  }
}

/// Размеры аватара (Avatar.tsx: xs/sm/md/lg/xl).
enum VxAvatarSize { xs, sm, md, lg, xl }

/// Аватар: фото или градиент с инициалами, опционально — точка онлайна.
class VxAvatar extends StatelessWidget {
  final String? src;
  final String name;
  final VxAvatarSize size;
  final bool? online;

  const VxAvatar({
    super.key,
    this.src,
    required this.name,
    this.size = VxAvatarSize.md,
    this.online,
  });

  double get _diameter => switch (size) {
        VxAvatarSize.xs => 24,
        VxAvatarSize.sm => 32,
        VxAvatarSize.md => 40,
        VxAvatarSize.lg => 48,
        VxAvatarSize.xl => 80,
      };

  double get _fontSize => switch (size) {
        VxAvatarSize.xs => 10,
        VxAvatarSize.sm => 12,
        VxAvatarSize.md => 14,
        VxAvatarSize.lg => 16,
        VxAvatarSize.xl => 20,
      };

  double get _dot => switch (size) {
        VxAvatarSize.xs => 6,
        VxAvatarSize.sm => 8,
        VxAvatarSize.md => 10,
        VxAvatarSize.lg => 12,
        VxAvatarSize.xl => 16,
      };

  @override
  Widget build(BuildContext context) {
    final content = (src != null && src!.isNotEmpty)
        ? ClipOval(
            child: Image.network(
              src!,
              width: _diameter,
              height: _diameter,
              fit: BoxFit.cover,
              errorBuilder: (_, _, _) => _initials(),
            ),
          )
        : _initials();

    if (online == null) return content;

    return SizedBox(
      width: _diameter,
      height: _diameter,
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          content,
          Positioned(
            right: 0,
            bottom: 0,
            child: Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(
                color: online! ? Vx.emerald : Vx.zinc500,
                shape: BoxShape.circle,
                border: Border.all(color: Vx.surface, width: 2),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _initials() {
    return Container(
      width: _diameter,
      height: _diameter,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        gradient: vxAvatarGradient(name),
        shape: BoxShape.circle,
      ),
      child: Text(
        vxInitials(name),
        style: TextStyle(
          fontSize: _fontSize,
          fontWeight: FontWeight.w500,
          color: Vx.white,
        ),
      ),
    );
  }
}

/// Обёртка, отдающая состояние hover (замена Tailwind `hover:`).
class VxHover extends StatefulWidget {
  final Widget Function(BuildContext context, bool hovered) builder;
  const VxHover({super.key, required this.builder});

  @override
  State<VxHover> createState() => _VxHoverState();
}

class _VxHoverState extends State<VxHover> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: widget.builder(context, _hovered),
    );
  }
}

/// Иконка-кнопка со «стеклянным» ховером (как в шапке sidebar).
class VxIconButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback? onTap;
  final String? tooltip;
  final double iconSize;
  final Color color;
  final Color? hoverColor;

  const VxIconButton({
    super.key,
    required this.icon,
    this.onTap,
    this.tooltip,
    this.iconSize = 20,
    this.color = Vx.zinc400,
    this.hoverColor,
  });

  @override
  Widget build(BuildContext context) {
    final btn = VxHover(
      builder: (context, hovered) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Vx.rSm),
        child: Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: hovered ? Vx.surfaceHover : Colors.transparent,
            borderRadius: BorderRadius.circular(Vx.rSm),
          ),
          child: Icon(
            icon,
            size: iconSize,
            color: hovered && hoverColor != null ? hoverColor : color,
          ),
        ),
      ),
    );
    return tooltip == null ? btn : Tooltip(message: tooltip!, child: btn);
  }
}

/// Полупрозрачная карточка (`.glass-strong`) — для модалок и auth-экрана.
class VxGlassCard extends StatelessWidget {
  final Widget child;
  final EdgeInsets padding;
  final double radius;
  const VxGlassCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(32),
    this.radius = Vx.rXl,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: Vx.surfaceSecondary.withValues(alpha: 0.85),
        borderRadius: BorderRadius.circular(radius),
        border: Border.all(color: Vx.borderLight),
      ),
      child: child,
    );
  }
}

/// Модальное окно с затемнением и анимацией появления (порт AnimatePresence).
class VxModal extends StatelessWidget {
  final bool open;
  final VoidCallback? onClose;
  final Widget child;
  final double maxWidth;
  final EdgeInsets padding;

  const VxModal({
    super.key,
    required this.open,
    required this.child,
    this.onClose,
    this.maxWidth = 460,
    this.padding = const EdgeInsets.all(24),
  });

  @override
  Widget build(BuildContext context) {
    return AnimatedSwitcher(
      duration: const Duration(milliseconds: 180),
      child: !open
          ? const SizedBox.shrink()
          : SizedBox.expand(
              child: Stack(
                fit: StackFit.expand,
                children: <Widget>[
                  GestureDetector(
                    onTap: onClose,
                    child: Container(color: Colors.black.withValues(alpha: 0.6)),
                  ),
                  Center(
                    child: ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: maxWidth),
                      child: Padding(
                        padding: padding,
                        child: Material(
                          color: Colors.transparent,
                          child: Container(
                            constraints: BoxConstraints(
                              maxHeight:
                                  MediaQuery.of(context).size.height * 0.85,
                            ),
                            decoration: BoxDecoration(
                              color: Vx.surfaceSecondary,
                              borderRadius: BorderRadius.circular(Vx.rLg),
                              border: Border.all(color: Vx.borderLight),
                              boxShadow: const <BoxShadow>[
                                BoxShadow(
                                  color: Color(0x99000000),
                                  blurRadius: 40,
                                  offset: Offset(0, 16),
                                ),
                              ],
                            ),
                            child: child,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}

/// Кнопка с градиентом `from-vortex-500 to-purple-600`.
class VxPrimaryButton extends StatelessWidget {
  final String label;
  final VoidCallback? onTap;
  final bool loading;
  final IconData? icon;
  final bool expanded;

  const VxPrimaryButton({
    super.key,
    required this.label,
    this.onTap,
    this.loading = false,
    this.icon,
    this.expanded = true,
  });

  @override
  Widget build(BuildContext context) {
    final enabled = onTap != null && !loading;
    return VxHover(
      builder: (context, hovered) => Opacity(
        opacity: enabled ? 1 : 0.5,
        child: InkWell(
          onTap: enabled ? onTap : null,
          borderRadius: BorderRadius.circular(Vx.rMd),
          child: Container(
            width: expanded ? double.infinity : null,
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
            decoration: BoxDecoration(
              gradient: Vx.gradientPrimary,
              borderRadius: BorderRadius.circular(Vx.rMd),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: Vx.vortex500.withValues(alpha: hovered ? 0.4 : 0.25),
                  blurRadius: 20,
                  offset: const Offset(0, 6),
                ),
              ],
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                if (loading)
                  const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Vx.white),
                    ),
                  )
                else ...<Widget>[
                  Text(
                    label,
                    style: const TextStyle(
                      color: Vx.white,
                      fontSize: 14,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  if (icon != null) ...<Widget>[
                    const SizedBox(width: 8),
                    Icon(icon, size: 18, color: Vx.white),
                  ],
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Текстовое поле `bg-white/5 border border-white/10 rounded-xl`.
class VxTextField extends StatelessWidget {
  final TextEditingController? controller;
  final String? hint;
  final bool obscure;
  final Widget? prefix;
  final Widget? suffix;
  final ValueChanged<String>? onChanged;
  final VoidCallback? onSubmitted;
  final TextInputType? keyboardType;
  final int maxLines;
  final bool enabled;
  final bool autofocus;

  const VxTextField({
    super.key,
    this.controller,
    this.hint,
    this.obscure = false,
    this.prefix,
    this.suffix,
    this.onChanged,
    this.onSubmitted,
    this.keyboardType,
    this.maxLines = 1,
    this.enabled = true,
    this.autofocus = false,
  });

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      enabled: enabled,
      autofocus: autofocus,
      onChanged: onChanged,
      onSubmitted: (_) => onSubmitted?.call(),
      keyboardType: keyboardType,
      maxLines: maxLines,
      style: const TextStyle(color: Vx.white, fontSize: 15),
      cursorColor: Vx.accent,
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Vx.zinc600, fontSize: 15),
        prefixIcon: prefix,
        suffixIcon: suffix,
        filled: true,
        fillColor: const Color(0x0DFFFFFF),
        isDense: true,
        contentPadding: Vx.padInput,
        border: _border(Vx.borderLight),
        enabledBorder: _border(Vx.borderLight),
        focusedBorder: _border(Vx.vortex500.withValues(alpha: 0.5)),
      ),
    );
  }

  OutlineInputBorder _border(Color color) => OutlineInputBorder(
        borderRadius: BorderRadius.circular(Vx.rMd),
        borderSide: BorderSide(color: color),
      );
}

/// Подпись над полем (`block text-sm font-medium text-zinc-400`).
class VxLabel extends StatelessWidget {
  final String text;
  const VxLabel(this.text, {super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 6),
      child: Text(
        text,
        style: const TextStyle(
          fontSize: 13,
          fontWeight: FontWeight.w500,
          color: Vx.zinc400,
        ),
      ),
    );
  }
}

/// Пункт контекстного меню: иконка + подпись, опционально «опасный».
class VxMenuItem extends StatelessWidget {
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final bool danger;
  final bool active;

  const VxMenuItem({
    super.key,
    required this.icon,
    required this.label,
    required this.onTap,
    this.danger = false,
    this.active = false,
  });

  @override
  Widget build(BuildContext context) {
    final color = danger ? Vx.red : Vx.zinc300;
    return VxHover(
      builder: (context, hovered) => InkWell(
        onTap: onTap,
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          color: hovered
              ? (danger ? Vx.red.withValues(alpha: 0.1) : Vx.surfaceHover)
              : Colors.transparent,
          child: Row(
            children: <Widget>[
              Icon(icon, size: 16, color: active ? Vx.vortex400 : color),
              const SizedBox(width: 12),
              Flexible(
                child: Text(
                  label,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: 13, color: hovered ? Vx.white : color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Меню по правому клику (`bg-surface-secondary border rounded-xl shadow-xl`).
class VxContextMenu extends StatelessWidget {
  final List<Widget> items;
  const VxContextMenu({super.key, required this.items});

  @override
  Widget build(BuildContext context) {
    return Container(
      constraints: const BoxConstraints(minWidth: 180),
      padding: const EdgeInsets.symmetric(vertical: 4),
      decoration: BoxDecoration(
        color: Vx.surfaceSecondary,
        borderRadius: BorderRadius.circular(Vx.rMd),
        border: Border.all(color: Vx.border),
        boxShadow: const <BoxShadow>[
          BoxShadow(color: Color(0x80000000), blurRadius: 24, offset: Offset(0, 8)),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: items,
      ),
    );
  }
}
/// Показывает контекстное меню у точки [position] (порт absolute-меню
/// референса `fixed z-[9999] min-w-[180px] rounded-xl bg-surface-secondary`).
///
/// Меню закрывается кликом мимо него или выбором пункта; пункты — [VxMenuItem],
/// их `onTap` вызывается перед закрытием.
Future<void> vxShowContextMenu(
  BuildContext context,
  Offset position,
  List<VxMenuItem> items,
) {
  final overlay = Overlay.of(context);
  final size = MediaQuery.of(context).size;
  const menuWidth = 200.0;
  const menuHeight = 132.0;

  // Не даём меню вылезти за пределы окна (как в веб-версии).
  final left = position.dx.clamp(8.0, (size.width - menuWidth - 8).clamp(8.0, size.width));
  final top = position.dy.clamp(8.0, (size.height - menuHeight - 8).clamp(8.0, size.height));

  final completer = Completer<void>();
  void close() {
    if (!completer.isCompleted) completer.complete();
  }

  late OverlayEntry entry;
  entry = OverlayEntry(
    builder: (ctx) => Stack(
      children: <Widget>[
        // Клик мимо меню — закрыть.
        Positioned.fill(
          child: GestureDetector(
            behavior: HitTestBehavior.translucent,
            onTapDown: (_) => close(),
            onSecondaryTapDown: (_) => close(),
          ),
        ),
        Positioned(
          left: left,
          top: top,
          width: menuWidth,
          child: VxContextMenu(
            items: items
                .map((it) => VxMenuItem(
                      icon: it.icon,
                      label: it.label,
                      danger: it.danger,
                      active: it.active,
                      onTap: () {
                        close();
                        it.onTap();
                      },
                    ))
                .toList(),
          ),
        ),
      ],
    ),
  );

  overlay.insert(entry);
  return completer.future.whenComplete(entry.remove);
}


/// Тост (порт уведомления о доставке отложенного сообщения).
class VxToast extends StatelessWidget {
  final IconData icon;
  final String text;
  final Color iconColor;
  final Color iconBg;

  const VxToast({
    super.key,
    required this.icon,
    required this.text,
    this.iconColor = Vx.emerald,
    this.iconBg = const Color(0x3310B981),
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
        decoration: BoxDecoration(
          color: Vx.surfaceSecondary,
          borderRadius: BorderRadius.circular(Vx.rLg),
          border: Border.all(color: Vx.border),
          boxShadow: const <BoxShadow>[
            BoxShadow(color: Color(0x99000000), blurRadius: 32, offset: Offset(0, 12)),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 32,
              height: 32,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: iconBg, shape: BoxShape.circle),
              child: Icon(icon, size: 14, color: iconColor),
            ),
            const SizedBox(width: 12),
            Text(text, style: const TextStyle(fontSize: 13, color: Vx.zinc200)),
          ],
        ),
      ),
    );
  }
}

/// Подтверждение действия (`ConfirmModal.tsx`).
class VxConfirmModal extends StatelessWidget {
  final bool open;
  final String title;
  final String message;
  final String confirmLabel;
  final String cancelLabel;
  final VoidCallback onConfirm;
  final VoidCallback onCancel;
  final bool danger;

  const VxConfirmModal({
    super.key,
    required this.open,
    required this.message,
    required this.onConfirm,
    required this.onCancel,
    this.title = 'Подтверждение',
    this.confirmLabel = 'Да',
    this.cancelLabel = 'Отмена',
    this.danger = true,
  });

  @override
  Widget build(BuildContext context) {
    return VxModal(
      open: open,
      onClose: onCancel,
      maxWidth: 380,
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              title,
              style: const TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w600,
                color: Vx.white,
              ),
            ),
            const SizedBox(height: 10),
            Text(
              message,
              style: const TextStyle(fontSize: 14, color: Vx.zinc400, height: 1.4),
            ),
            const SizedBox(height: 22),
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: <Widget>[
                _button(cancelLabel, Vx.zinc400, onCancel, Colors.transparent),
                const SizedBox(width: 10),
                _button(
                  confirmLabel,
                  Vx.white,
                  onConfirm,
                  danger ? const Color(0xFFDC2626) : Vx.vortex600,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _button(String label, Color fg, VoidCallback tap, Color bg) {
    return VxHover(
      builder: (context, hovered) => InkWell(
        onTap: tap,
        borderRadius: BorderRadius.circular(Vx.rSm),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
          decoration: BoxDecoration(
            color: hovered ? bg.withValues(alpha: bg.a == 0 ? 0.08 : 1) : bg,
            borderRadius: BorderRadius.circular(Vx.rSm),
            border: Border.all(
              color: bg.a == 0 ? Vx.border : bg.withValues(alpha: 0.6),
            ),
          ),
          child: Text(
            label,
            style: TextStyle(fontSize: 14, color: fg, fontWeight: FontWeight.w500),
          ),
        ),
      ),
    );
  }
}

/// Пункт меню-шторки с иконкой и описанием (`SideMenu.tsx`).
class VxListItem extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? subtitle;
  final VoidCallback? onTap;
  final Widget? trailing;
  final Color iconColor;
  final Color? iconBg;

  const VxListItem({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.onTap,
    this.trailing,
    this.iconColor = Vx.vortex400,
    this.iconBg,
  });

  @override
  Widget build(BuildContext context) {
    return VxHover(
      builder: (context, hovered) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(Vx.rMd),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          decoration: BoxDecoration(
            color: hovered ? Vx.surfaceHover : Colors.transparent,
            borderRadius: BorderRadius.circular(Vx.rMd),
          ),
          child: Row(
            children: <Widget>[
              Container(
                width: 36,
                height: 36,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: iconBg ?? Vx.accentLight,
                  borderRadius: BorderRadius.circular(Vx.rSm),
                ),
                child: Icon(icon, size: 18, color: iconColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      title,
                      style: const TextStyle(fontSize: 14, color: Vx.white),
                    ),
                    if (subtitle != null) ...<Widget>[
                      const SizedBox(height: 2),
                      Text(
                        subtitle!,
                        style: const TextStyle(fontSize: 12, color: Vx.zinc500),
                      ),
                    ],
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
        ),
      ),
    );
  }
}

/// Разделитель `border-t border-border`.
class VxDivider extends StatelessWidget {
  final EdgeInsets margin;
  const VxDivider({
    super.key,
    this.margin = const EdgeInsets.symmetric(vertical: 4),
  });

  @override
  Widget build(BuildContext context) {
    return Container(height: 1, margin: margin, color: Vx.border);
  }
}
