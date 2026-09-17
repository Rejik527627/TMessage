import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';

import 'package:tmessage/src/cloud/api_client.dart';
import 'package:tmessage/src/ui/vx.dart';
import 'package:tmessage/src/ui/vx_widgets.dart';
import 'package:tmessage/src/vx/components/voice.dart';
import 'package:tmessage/src/vx_models.dart';
import 'package:tmessage/src/vx_store.dart';

/// Вид чата — порт `ChatView.tsx` + `MessageBubble.tsx`.
///
/// Шапка (имя, статус, кнопки), закреплённое сообщение, лента пузырей
/// с группировкой по дням, панель ввода (файл, голос, отправка, ответ).
class VxChatView extends StatefulWidget {
  final VoidCallback onBack;

  const VxChatView({super.key, required this.onBack});

  @override
  State<VxChatView> createState() => _VxChatViewState();
}

class _VxChatViewState extends State<VxChatView> {
  final VxStore _store = VxStore.instance;
  final TextEditingController _input = TextEditingController();
  final ScrollController _scroll = ScrollController();
  String? _replyToId;
  String? _replyName;
  String? _replyText;

  @override
  void dispose() {
    _input.dispose();
    _scroll.dispose();
    super.dispose();
  }

  VxChat? get _chat => _store.activeChat;

  void _send() {
    final chat = _chat;
    if (chat == null) return;
    final text = _input.text.trim();
    if (text.isEmpty) return;
    _store.sendMessage(
      chatId: chat.id,
      content: text,
      type: 'text',
      replyToId: _replyToId,
      quote: _replyToId != null ? _replyText : null,
    );
    _input.clear();
    _store.setDraft(chat.id, '');
    _store.stopTyping(chat.id);
    setState(() {
      _replyToId = null;
      _replyName = null;
      _replyText = null;
    });
  }

  void _startReply(VxMessage m) {
    setState(() {
      _replyToId = m.id;
      _replyName = m.sender.displayName;
      _replyText = m.preview;
    });
  }

  void _cancelReply() {
    setState(() {
      _replyToId = null;
      _replyName = null;
      _replyText = null;
    });
  }

  /// Запись голосового: модал с рекордером, отправка после аплоада WAV.
  Future<void> _recordVoice() async {
    final chat = _chat;
    if (chat == null) return;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Закрыть запись',
      barrierColor: Colors.black54,
      pageBuilder: (context, _, _) => Center(
        child: Material(
          type: MaterialType.transparency,
          child: VxVoiceRecordPanel(
            onCancel: () => Navigator.of(context).pop(),
            onSend: (Uint8List wav, int seconds) async {
              Navigator.of(context).pop();
              try {
                final uploaded = await ApiClient.uploadFile(wav, 'voice-message.wav');
                _store.sendMessage(
                  chatId: chat.id,
                  type: 'voice',
                  mediaUrl: uploaded.url,
                  mediaType: 'voice',
                  fileName: 'voice-message.wav',
                  fileSize: wav.length,
                  duration: seconds,
                );
              } on ApiError {
                _store.lastError = 'Не удалось загрузить голосовое';
                _store.notifyListeners();
              }
            },
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chat = _chat;
    return ListenableBuilder(
      listenable: _store,
      builder: (context, _) {
        if (chat == null) return _empty();
        final msgs = _store.messages[chat.id] ?? <VxMessage>[];
        final pinned = _store.pinnedMessage(chat.id);
        return Container(
          decoration: BoxDecoration(
            color: Vx.surface,
            borderRadius: BorderRadius.circular(Vx.rXl),
            border: Border.all(color: Vx.border.withValues(alpha: 0.5)),
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Vx.rXl),
            child: Column(
              children: <Widget>[
                _header(chat),
                if (pinned != null) _pinnedBar(chat.id, pinned),
                Expanded(child: _feed(chat, msgs)),
                _inputBar(chat),
              ],
            ),
          ),
        );
      },
    );
  }

  /// Пустое состояние: «Выберите чат».
  Widget _empty() {
    return Container(
      decoration: BoxDecoration(
        color: Vx.surface,
        borderRadius: BorderRadius.circular(Vx.rXl),
        border: Border.all(color: Vx.border.withValues(alpha: 0.5)),
      ),
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Icon(Icons.chat_bubble_outline, size: 48, color: Vx.zinc700),
            const SizedBox(height: 12),
            const Text('Выберите чат, чтобы начать общение',
                style: TextStyle(fontSize: 14, color: Vx.zinc500)),
          ],
        ),
      ),
    );
  }

  /// Шапка чата: назад (мобайл), аватар, имя/статус.
  Widget _header(VxChat chat) {
    final other = chat.peer(_store.myId);
    final name = chat.displayName(_store.myId);
    final online = chat.isPeerOnline(_store.myId);
    final subtitle = chat.isGroup
        ? '${chat.members.length} участников'
        : online
            ? 'в сети'
            : (other?.user.lastSeen != null
                ? 'был(а) ${vxFormatLastSeen(other!.user.lastSeen!)}'
                : '');
    return Container(
      height: 68,
      padding: const EdgeInsets.symmetric(horizontal: 12),
      decoration: const BoxDecoration(
        color: Vx.surfaceSecondary,
        border: Border(bottom: BorderSide(color: Vx.border)),
      ),
      child: Row(
        children: <Widget>[
          VxIconButton(icon: Icons.arrow_back, onTap: widget.onBack),
          const SizedBox(width: 8),
          VxAvatar(
            src: (chat.isGroup ? chat.avatar : other?.user.avatar) == null
                ? null
                : (chat.isGroup ? chat.avatar : other!.user.avatar),
            name: name,
            size: VxAvatarSize.md,
            online: chat.isGroup ? null : online,
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 15, fontWeight: FontWeight.w600, color: Vx.white)),
                if (subtitle.isNotEmpty)
                  Text(subtitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 12,
                          color: _store.isTypingIn(chat.id)
                              ? Vx.vortex400
                              : online
                                  ? Vx.emerald
                                  : Vx.zinc500)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Закреплённое сообщение (верхняя плашка).
  Widget _pinnedBar(String chatId, VxMessage pinned) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      color: Vx.accentLight.withValues(alpha: 0.35),
      child: Row(
        children: <Widget>[
          const Icon(Icons.push_pin, size: 14, color: Vx.vortex400),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              pinned.preview,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Vx.vortex300),
            ),
          ),
          VxIconButton(
            icon: Icons.close,
            iconSize: 16,
            onTap: () => _store.unpinMessage(chatId, pinned.id),
          ),
        ],
      ),
    );
  }

  /// Лента сообщений (новые сверху, как отдаёт сервер → reverse).
  Widget _feed(VxChat chat, List<VxMessage> msgs) {
    if (msgs.isEmpty) {
      return Center(
        child: Text('Нет сообщений. Напишите первым!',
            style: const TextStyle(fontSize: 13, color: Vx.zinc500)),
      );
    }
    final list = msgs.reversed.toList();
    return ListView.builder(
      controller: _scroll,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      itemCount: list.length,
      itemBuilder: (context, i) {
        final m = list[i];
        final isMine = m.senderId == _store.myId;
        final showAuthor = !isMine &&
            chat.isGroup &&
            (i == list.length - 1 || list[i + 1].senderId != m.senderId);
        return Padding(
          padding: const EdgeInsets.only(bottom: 6),
          child: Align(
            alignment: isMine ? Alignment.centerRight : Alignment.centerLeft,
            child: _bubble(chat.id, m, isMine, showAuthor),
          ),
        );
      },
    );
  }
  /// Пузырь сообщения.
  Widget _bubble(String chatId, VxMessage m, bool isMine, bool showAuthor) {
    final reactions = m.reactionCounts;
    return GestureDetector(
      onLongPressStart: (LongPressStartDetails d) =>
          _messageMenu(chatId, m, isMine, d.globalPosition),
      child: Container(
        constraints: const BoxConstraints(maxWidth: 480),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        decoration: BoxDecoration(
          color: m.isDeleted
              ? Vx.surfaceTertiary
              : isMine
                  ? Vx.bubbleSent
                  : Vx.bubbleReceived,
          border: isMine || m.isDeleted ? null : Border.all(color: Vx.border),
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(Vx.rLg),
            topRight: const Radius.circular(Vx.rLg),
            bottomLeft: Radius.circular(isMine ? Vx.rLg : 4),
            bottomRight: Radius.circular(isMine ? 4 : Vx.rLg),
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            if (showAuthor)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(m.sender.displayName,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w600, color: Vx.vortex300)),
              ),
            if (m.replyTo != null) _replyQuote(m.replyTo!),
            if (m.isVoice) _voiceBody(m, isMine) else Text(
              m.isDeleted ? 'Сообщение удалено' : vxStripMarkdown(m.content),
              style: TextStyle(
                fontSize: 14,
                height: 1.35,
                color: m.isDeleted
                    ? Vx.zinc600
                    : isMine
                        ? Vx.white
                        : Vx.zinc100,
                fontStyle: m.isDeleted ? FontStyle.italic : FontStyle.normal,
              ),
            ),
            const SizedBox(height: 4),
            _bubbleMeta(m, isMine),
            if (reactions.isNotEmpty) _reactionsRow(chatId, m, reactions),
          ],
        ),
      ),
    );
  }

  /// Голосовое сообщение: плеер с волновой полосой.
  Widget _voiceBody(VxMessage m, bool isMine) {
    final media = m.media.isNotEmpty ? m.media.first : null;
    final url = media == null
        ? ''
        : media.url.startsWith('http')
            ? media.url
            : '${ApiClient.baseUrl}${media.url}';
    return VxVoicePlayer(
      url: url,
      duration: media?.duration ?? m.duration,
      sent: isMine,
    );
  }

  /// Цитата ответа внутри пузыря.
  Widget _replyQuote(VxMessageReply r) {
    return Container(
      margin: const EdgeInsets.only(bottom: 6),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.black.withValues(alpha: 0.2),
        borderRadius: BorderRadius.circular(Vx.rSm),
        border: const Border(left: BorderSide(color: Vx.vortex400, width: 2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(r.senderName,
              style: const TextStyle(
                  fontSize: 11, fontWeight: FontWeight.w600, color: Vx.vortex300)),
          Text(r.content,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontSize: 12, color: Vx.zinc300)),
        ],
      ),
    );
  }

  /// Время, «изменено», галочки прочтения.
  Widget _bubbleMeta(VxMessage m, bool isMine) {
    final read = m.readBy.any((u) => u != _store.myId);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (m.isEdited) ...<Widget>[
          Text('изменено',
              style: TextStyle(
                  fontSize: 10,
                  color: isMine ? Vx.white.withValues(alpha: 0.6) : Vx.zinc600)),
          const SizedBox(width: 6),
        ],
        Text(vxFormatTime(m.createdAt),
            style: TextStyle(
                fontSize: 10,
                color: isMine ? Vx.white.withValues(alpha: 0.6) : Vx.zinc600)),
        if (isMine && !m.isPending) ...<Widget>[
          const SizedBox(width: 4),
          Icon(read ? Icons.done_all : Icons.done,
              size: 14,
              color: read ? Vx.vortex300 : Vx.white.withValues(alpha: 0.5)),
        ],
      ],
    );
  }

  /// Полоса реакций под пузырём.
  Widget _reactionsRow(String chatId, VxMessage m, Map<String, int> reactions) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Wrap(
        spacing: 4,
        children: <Widget>[
          for (final e in reactions.entries)
            GestureDetector(
              onTap: () => _store.toggleReaction(chatId, m, e.key),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: m.reactedBy(_store.myId, e.key) ? Vx.accentLight : Vx.surfaceHover,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                      color: m.reactedBy(_store.myId, e.key) ? Vx.vortex400 : Vx.border),
                ),
                child: Text(
                  '${e.key}${e.value > 1 ? ' ${e.value}' : ''}',
                  style: const TextStyle(fontSize: 11, color: Vx.zinc200),
                ),
              ),
            ),
        ],
      ),
    );
  }
  /// Контекстное меню сообщения: реакции, ответ, закрепить, удалить.
  void _messageMenu(String chatId, VxMessage m, bool isMine, Offset pos) {
    showMenu(
      context: context,
      position: RelativeRect.fromLTRB(pos.dx, pos.dy, 8, 8),
      color: Vx.surfaceSecondary,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Vx.rMd),
        side: const BorderSide(color: Vx.border),
      ),
      items: <PopupMenuEntry<Object>>[
        const PopupMenuItem<Object>(
          enabled: false,
          child: Row(children: <Widget>[
            SizedBox(width: 8),
            Text('👍 😂 ❤️ 🔥 😮 😢', style: TextStyle(fontSize: 18)),
          ]),
        ),
        const PopupMenuDivider(),
        PopupMenuItem<Object>(
          child: const Row(children: <Widget>[
            Icon(Icons.reply, size: 16, color: Vx.zinc300),
            SizedBox(width: 12),
            Text('Ответить', style: TextStyle(fontSize: 13, color: Vx.zinc300)),
          ]),
          onTap: () => _startReply(m),
        ),
        PopupMenuItem<Object>(
          child: const Row(children: <Widget>[
            Icon(Icons.push_pin, size: 16, color: Vx.zinc300),
            SizedBox(width: 12),
            Text('Закрепить', style: TextStyle(fontSize: 13, color: Vx.zinc300)),
          ]),
          onTap: () => _store.pinMessage(chatId, m.id),
        ),
        PopupMenuItem<Object>(
          child: const Row(children: <Widget>[
            Icon(Icons.delete_outline, size: 16, color: Vx.red),
            SizedBox(width: 12),
            Text('Удалить', style: TextStyle(fontSize: 13, color: Vx.red)),
          ]),
          onTap: () => _store.deleteMessage(chatId, m.id, forAll: isMine),
        ),
      ],
    ).then((Object? picked) {
      if (picked is String && picked.isNotEmpty) {
        _store.toggleReaction(chatId, m, picked);
      }
    });
  }

  /// Панель ввода: поле, вложения, отправка. Над ней — полоса ответа.
  Widget _inputBar(VxChat chat) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        if (_replyToId != null)
          Container(
            margin: const EdgeInsets.fromLTRB(12, 8, 12, 0),
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: Vx.surfaceTertiary,
              borderRadius: BorderRadius.circular(Vx.rSm),
              border: const Border(left: BorderSide(color: Vx.vortex400, width: 2)),
            ),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text('Ответ $_replyName',
                          style: const TextStyle(
                              fontSize: 11, fontWeight: FontWeight.w600, color: Vx.vortex300)),
                      Text(_replyText ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 12, color: Vx.zinc400)),
                    ],
                  ),
                ),
                VxIconButton(icon: Icons.close, iconSize: 16, onTap: _cancelReply),
              ],
            ),
          ),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: const BoxDecoration(
            color: Vx.surfaceSecondary,
            border: Border(top: BorderSide(color: Vx.border)),
          ),
          child: Row(
            children: <Widget>[
              VxIconButton(icon: Icons.attach_file, onTap: () {}),
              VxIconButton(
                icon: Icons.mic,
                tooltip: 'Голосовое сообщение',
                onTap: _recordVoice,
              ),
              Expanded(
                child: VxTextField(
                  controller: _input,
                  hint: 'Сообщение...',
                  maxLines: 4,
                  onChanged: (v) {
                    _store.setDraft(chat.id, v);
                    _store.sendTyping(chat.id);
                  },
                  onSubmitted: _send,
                ),
              ),
              const SizedBox(width: 8),
              VxPrimaryButton(
                label: '',
                icon: Icons.send_rounded,
                expanded: false,
                onTap: _send,
              ),
            ],
          ),
        ),
      ],
    );
  }
}
