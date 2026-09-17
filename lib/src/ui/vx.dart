import 'package:flutter/material.dart';

/// Дизайн-система Vortex (референс: referens/telega/apps/web/src/index.css).
///
/// Токены перенесены 1:1 из Tailwind-темы телеги: цвета surface/vortex/accent,
/// радиусы (rounded-lg/xl/2xl/3xl), типографика Inter → системный sans.
/// Все экраны TMessage собираются только из этих примитивов.
class Vx {
  Vx._();

  // ── Surface ──────────────────────────────────────────────────────────
  static const Color surface = Color(0xFF09090B);
  static const Color surfaceSecondary = Color(0xFF111113);
  static const Color surfaceTertiary = Color(0xFF1A1A1E);
  static const Color surfaceHover = Color(0xFF222226);
  static const Color border = Color(0x14FFFFFF); // rgba(255,255,255,.08)
  static const Color borderLight = Color(0x1FFFFFFF); // rgba(255,255,255,.12)

  // ─ Accent ───────────────────────────────────────────────────────────
  static const Color accent = Color(0xFF6366F1);
  static const Color accentHover = Color(0xFF818CF8);
  static const Color accentLight = Color(0x266366F1); // rgba(99,102,241,.15)

  // ── Vortex scale ─────────────────────────────────────────────────────
  static const Color vortex50 = Color(0xFFEEF2FF);
  static const Color vortex100 = Color(0xFFE0E7FF);
  static const Color vortex200 = Color(0xFFC7D2FE);
  static const Color vortex300 = Color(0xFFA5B4FC);
  static const Color vortex400 = Color(0xFF818CF8);
  static const Color vortex500 = Color(0xFF6366F1);
  static const Color vortex600 = Color(0xFF4F46E5);
  static const Color vortex700 = Color(0xFF4338CA);
  static const Color vortex800 = Color(0xFF3730A3);
  static const Color vortex900 = Color(0xFF312E81);
  static const Color vortex950 = Color(0xFF1E1B4B);

  // ── Zinc / текст ─────────────────────────────────────────────────────
  static const Color zinc100 = Color(0xFFF4F4F5);
  static const Color zinc200 = Color(0xFFE4E4E7);
  static const Color zinc300 = Color(0xFFD4D4D8);
  static const Color zinc400 = Color(0xFFA1A1AA);
  static const Color zinc500 = Color(0xFF71717A);
  static const Color zinc600 = Color(0xFF52525B);
  static const Color zinc700 = Color(0xFF3F3F46);
  static const Color zinc800 = Color(0xFF27272A);
  static const Color white = Color(0xFFFAFAFA);

  // ── Статусы ──────────────────────────────────────────────────────────
  static const Color emerald = Color(0xFF10B981);
  static const Color red = Color(0xFFF87171);
  static const Color amber = Color(0xFFFBBF24);
  static const Color purple = Color(0xFF9333EA);

  // ── Пузыри сообщений ─────────────────────────────────────────────────
  static const Color bubbleSent = Color(0xFF3B82F6);
  static const Color bubbleReceived = Color(0x0FFFFFFF);

  // ─ Радиусы (Tailwind) ───────────────────────────────────────────────
  static const double rSm = 8; // rounded-lg
  static const double rMd = 12; // rounded-xl
  static const double rLg = 16; // rounded-2xl
  static const double rXl = 24; // rounded-3xl

  // ── Градиенты ────────────────────────────────────────────────────────
  static const LinearGradient gradientText = LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: [accent, Color(0xFF8B5CF6), Color(0xFFA855F7)],
  );
  static const LinearGradient gradientPrimary = LinearGradient(
    begin: Alignment.centerLeft,
    end: Alignment.centerRight,
    colors: [vortex500, purple],
  );

  // ─ Типографика ──────────────────────────────────────────────────────
  static const TextStyle title = TextStyle(
    fontSize: 20, fontWeight: FontWeight.w700, color: white, height: 1.2,
  );

  /// `text-xs text-zinc-500` и родственные — для превью/подписей.
  static const TextStyle meta = TextStyle(fontSize: 12, color: zinc500);

  static const EdgeInsets padInput =
      EdgeInsets.symmetric(horizontal: 16, vertical: 12);
}
/// Инициалы: «Иван Петров» → «ИП».
String vxInitials(String name) {
  final parts = name.trim().split(RegExp(r'\s+')).where((p) => p.isNotEmpty).toList();
  if (parts.isEmpty) return '?';
  final s = parts.map((p) => p[0]).join().toUpperCase();
  return s.length > 2 ? s.substring(0, 2) : s;
}

/// Пара градиента аватара по хэшу имени (совпадает с generateAvatarColor).
const List<List<Color>> _vxAvatarGradients = <List<Color>>[
  <Color>[Color(0xFF8B5CF6), Color(0xFF9333EA)], // violet → purple
  <Color>[Color(0xFF3B82F6), Color(0xFF4F46E5)], // blue → indigo
  <Color>[Color(0xFF10B981), Color(0xFF0D9488)], // emerald → teal
  <Color>[Color(0xFFF43F5E), Color(0xFFDB2777)], // rose → pink
  <Color>[Color(0xFFF59E0B), Color(0xFFEA580C)], // amber → orange
  <Color>[Color(0xFF06B6D4), Color(0xFF2563EB)], // cyan → blue
  <Color>[Color(0xFFD946EF), Color(0xFF9333EA)], // fuchsia → purple
  <Color>[Color(0xFF84CC16), Color(0xFF16A34A)], // lime → green
];

/// Градиент аватара для [name] (детерминированный, как в веб-версии).
LinearGradient vxAvatarGradient(String name) {
  var hash = 0;
  for (var i = 0; i < name.length; i++) {
    hash = name.codeUnitAt(i) + ((hash << 5) - hash);
  }
  final pair = _vxAvatarGradients[hash.abs() % _vxAvatarGradients.length];
  return LinearGradient(
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
    colors: pair,
  );
}

/// Убирает markdown-разметку для превью сообщений.
String vxStripMarkdown(String text) {
  if (text.isEmpty) return text;
  return text
      .replaceAllMapped(RegExp(r'\*\*([\s\S]*?)\*\*'), (m) => m[1] ?? '')
      .replaceAllMapped(RegExp(r'\*([\s\S]*?)\*'), (m) => m[1] ?? '')
      .replaceAllMapped(RegExp(r'_([\s\S]*?)_'), (m) => m[1] ?? '')
      .replaceAllMapped(RegExp(r'~([\s\S]*?)~'), (m) => m[1] ?? '')
      .replaceAllMapped(RegExp(r'`([\s\S]*?)`'), (m) => m[1] ?? '');
}

/// «14:05» (24ч) / «2:05 PM» (12ч).
String vxFormatTime(DateTime d, {int hourFormat = 24}) {
  final m = d.minute.toString().padLeft(2, '0');
  if (hourFormat == 12) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:$m ${d.hour < 12 ? 'AM' : 'PM'}';
  }
  return '${d.hour.toString().padLeft(2, '0')}:$m';
}

const List<String> _vxMonthsRu = <String>[
  'января', 'февраля', 'марта', 'апреля', 'мая', 'июня',
  'июля', 'августа', 'сентября', 'октября', 'ноября', 'декабря',
];
const List<String> _vxWeekRu = <String>[
  'Воскресенье', 'Понедельник', 'Вторник', 'Среда', 'Четверг', 'Пятница', 'Суббота',
];

/// «Сегодня» / «Вчера» / день недели / «5 марта» (порт formatDate).
String vxFormatDate(DateTime d) {
  final now = DateTime.now();
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(d.year, d.month, d.day))
      .inDays;
  if (days <= 0) return 'Сегодня';
  if (days == 1) return 'Вчера';
  if (days < 7) return _vxWeekRu[d.weekday % 7];
  final year = days > 365 ? ' ${d.year}' : '';
  return '${d.day} ${_vxMonthsRu[d.month - 1]}$year';
}

/// «только что» / «5 мин. назад» / «2 ч. назад» / «Вчера в 14:05».
String vxFormatLastSeen(DateTime d, {int hourFormat = 24}) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'только что';
  if (diff.inMinutes < 60) return '${diff.inMinutes} мин. назад';
  if (diff.inHours < 24) return '${diff.inHours} ч. назад';
  return '${vxFormatDate(d)} в ${vxFormatTime(d, hourFormat: hourFormat)}';
}

/// Короткое «5 мин» / «2 ч» / «3 дн» для списка чатов (formatDistanceToNow).
String vxTimeAgo(DateTime d) {
  final diff = DateTime.now().difference(d);
  if (diff.inMinutes < 1) return 'сейчас';
  if (diff.inMinutes < 60) return '${diff.inMinutes} мин';
  if (diff.inHours < 24) return '${diff.inHours} ч';
  if (diff.inDays < 7) return '${diff.inDays} дн';
  return '${d.day}.${d.month.toString().padLeft(2, '0')}';
}