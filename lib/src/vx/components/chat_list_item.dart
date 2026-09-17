import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'package:tmessage/src/cloud/api_client.dart';
import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx_models.dart';
import 'package:tmessage/src/vx_store.dart';

/// Элемент списка чатов — порт `ChatListItem.tsx`.
///
/// Внешний вид 1:1: аватар 48px с точкой онлайна, имя + время, вторая строка
/// с галочками/превью/черновиком/«печатает», счётчик непрочитанных.
/// Правый клик открывает контекстное меню (закрепить / удалить).
class VxChatListItem extends StatefulWidget {
  final VxChat chat;
  final bool isActive;

  const VxChatListItem({
    super.key,
    required this.chat,
    required this.isActive,
  });

  @override
  State<VxChatListItem> createState() => _VxChatListItemState();
}

class _VxChatListItemState extends State<VxChatListItem> {
  final VxStore _store = VxStore.instance;

  @override
  Widget build(BuildContext context) {
    final myId = _store.myId;
    final chat = widget.chat;
    final name = chat.displayName(myId);
    final avatar = chat.displayAvatar(myId);
    final online = chat.isPeerOnline(myId);
    final last = chat.lastMessage;
    final isMine = last?.senderId == myId;
    // «Прочитано» — если в readBy есть кто-то, кроме меня.
    final isRead = last?.readBy.any((id) => id != myId) ?? false;
    final typing = _store.isTypingIn(chat.id);
    final draft = _store.drafts[chat.id] ?? '';
    final unread = chat.unreadCount;

    return GestureDetector(
      onSecondaryTapDown: (d) => _openContextMenu(context, d.globalPosition),
      child: VxHover(
        builder: (context, hovered) => InkWell(
          onTap: () => _store.setActiveChat(chat.id),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            decoration: BoxDecoration(
              color: widget.isActive
                  ? Vx.accent.withValues(alpha: 0.15)
                  : (hovered ? Vx.surfaceHover : Colors.transparent),
              border: widget.isActive
                  ? const Border(right: BorderSide(color: Vx.accent, width: 2))
                  : null,
            ),
            child: Row(
              children: <Widget>[
                _avatar(chat, name, avatar, online),
                const SizedBox(width: 12),
                Expanded(
                  child: _info(name, last, isMine, isRead, typing, draft, unread,
                      chat.me(myId)?.isPinned ?? false),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
/// Аватар: у «Избранного» — янтарный градиент с закладкой.
  Widget _avatar(VxChat chat, String name, String? avatar, bool online) {
    if (chat.isFavorites) {
      return Container(
        width: 48,
        height: 48,
        alignment: Alignment.center,
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: <Color>[Color(0xFFFBBF24), Color(0xFFF97316)],
          ),
          shape: BoxShape.circle,
          boxShadow: <BoxShadow>[
            BoxShadow(color: Color(0x40000000), blurRadius: 10, offset: Offset(0, 4)),
          ],
        ),
        child: const Icon(Icons.bookmark, size: 22, color: Vx.white),
      );
    }
    return VxAvatar(
      src: avatar,
      name: name,
      size: VxAvatarSize.lg,
      online: online ? true : null,
    );
  }

  /// Вторая строка: имя + время, галочки + превью/черновик/«печатает» + счётчик.
  /// Порт разметки `ChatListItem.tsx` (info-блок).
  Widget _info(
    String name,
    VxMessage? last,
    bool isMine,
    bool isRead,
    bool typing,
    String draft,
    int unread,
    bool isPinned,
  ) {
    // Цвет превью: печатает → vortex-400, черновик → красный, иначе zinc-400.
    final Color previewColor = typing
        ? Vx.vortex400
        : (draft.isNotEmpty ? Vx.red : Vx.zinc400);
    final String preview = typing
        ? 'печатает...'
        : draft.isNotEmpty
            ? 'Черновик: ${vxStripMarkdown(draft)}'
            : vxStripMarkdown(last?.preview ?? '');

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Row(
          children: <Widget>[
            if (isPinned) ...<Widget>[
              Transform.rotate(
                angle: math.pi / 4,
                child: const Icon(Icons.push_pin, size: 12, color: Vx.vortex400),
              ),
              const SizedBox(width: 6),
            ],
            Expanded(
              child: Text(
                name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.w500,
                  color: Vx.white,
                ),
              ),
            ),
            if (last != null) ...<Widget>[
              const SizedBox(width: 8),
              Text(
                vxTimeAgo(last.createdAt),
                style: const TextStyle(fontSize: 12, color: Vx.zinc500),
              ),
            ],
          ],
        ),
        const SizedBox(height: 2),
        Row(
          children: <Widget>[
            // Галочки прочтения — только для своих неудалённых сообщений.
            if (isMine && last != null && !last.isDeleted) ...<Widget>[
              Icon(
                isRead ? Icons.done_all : Icons.done,
                size: 14,
                color: isRead ? Vx.vortex400 : Vx.zinc500,
              ),
              const SizedBox(width: 4),
            ],
            Expanded(
              child: Text(
                preview,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12,
                  color: previewColor,
                  fontWeight: typing ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
            if (unread > 0 && !widget.isActive) ...<Widget>[
              const SizedBox(width: 8),
              Container(
                constraints: const BoxConstraints(minWidth: 20),
                height: 20,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: Vx.accent,
                  borderRadius: BorderRadius.circular(999),
                ),
                child: Text(
                  '$unread',
                  style: const TextStyle(
                    fontSize: 11,
                    color: Vx.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ],
        ),
      ],
    );
  }

  /// Контекстное меню: закрепить/открепить, удалить (порт ctxMenu).
  Future<void> _openContextMenu(BuildContext context, Offset position) async {
    final isPinned = widget.chat.me(_store.myId)?.isPinned ?? false;
    await vxShowContextMenu(context, position, <VxMenuItem>[
      VxMenuItem(
        icon: Icons.push_pin,
        label: isPinned ? 'Открепить чат' : 'Закрепить чат',
        active: isPinned,
        onTap: () async {
          try {
            await ApiClient.togglePinChat(widget.chat.id);
            await _store.loadChats();
          } catch (_) {
            // сервер недоступен — список не меняем
          }
        },
      ),
      VxMenuItem(
        icon: Icons.delete_outline,
        label: 'Удалить чат',
        danger: true,
        onTap: () async {
          try {
            await ApiClient.deleteChat(widget.chat.id);
            await _store.loadChats();
          } catch (_) {
            // сервер недоступен — список не меняем
          }
        },
      ),
    ]);
  }
}