import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';

import 'package:tmessage/src/cloud/api_client.dart';
import 'package:tmessage/src/realtime/socket_service.dart';
import 'package:tmessage/src/store.dart';
import 'package:tmessage/src/vx_models.dart';

/// Глобальное состояние TMessage — порт `chatStore`/`authStore` из референса.
///
/// Держит чаты, сообщения, печатающих, присутствие и подписки Socket.IO.
/// Экраны слушают стор через [ListenableBuilder].
class VxStore extends ChangeNotifier {
  VxStore._();
  static final VxStore instance = VxStore._();

  // ── Auth ─────────────────────────────────────────────────────────────
  VxProfile? profile;
  bool authLoading = true;
  bool get isAuthorized => profile != null;
  String get myId => profile?.id ?? '';

  // ── Данные ───────────────────────────────────────────────────────────
  List<VxChat> chats = <VxChat>[];
  /// Сообщения по chatId (от новых к старым, как отдаёт сервер).
  final Map<String, List<VxMessage>> messages = <String, List<VxMessage>>{};
  /// Черновики по chatId (порт `drafts`).
  final Map<String, String> drafts = <String, String>{};

  String? activeChatId;
  String searchQuery = '';

  /// Печатающие: 'chatId:userId' → true.
  final Map<String, bool> typing = <String, bool>{};
  /// Онлайн-статусы пользователей (из user_online/user_offline).
  final Map<String, bool> online = <String, bool>{};

  List<VxStoryGroup> stories = <VxStoryGroup>[];
  List<VxFriendRequest> friendRequests = <VxFriendRequest>[];
  List<VxFriend> friends = <VxFriend>[];

  /// Последняя ошибка сервера (тосты).
  String? lastError;

  bool _socketBound = false;
  /// Закреплённые сообщения по chatId (обновляются сокет-событиями).
  final Map<String, VxMessage?> _pinnedByChat = <String, VxMessage?>{};
  final StreamController<String> _toast = StreamController<String>.broadcast();
  /// Поток уведомлений для тостов (доставка отложенных, ошибки).
  Stream<String> get toastStream => _toast.stream;

  VxChat? get activeChat {
    for (final c in chats) {
      if (c.id == activeChatId) return c;
    }
    return null;
  }

  List<VxMessage> get activeMessages =>
      messages[activeChatId ?? ''] ?? <VxMessage>[];

  /// Чаты по поисковому запросу (порт фильтра сайдбара).
  List<VxChat> get filteredChats {
    if (searchQuery.trim().isEmpty) return chats;
    final q = searchQuery.toLowerCase();
    return chats.where((c) {
      if (c.displayName(myId).toLowerCase().contains(q)) return true;
      return c.members.any((m) =>
          m.userId != myId &&
          (m.user.phone.toLowerCase().contains(q) ||
              m.user.displayName.toLowerCase().contains(q)));
    }).toList();
  }

  /// Печатает ли кто-то в чате [chatId] (кроме меня).
  bool isTypingIn(String chatId) => typing.keys
      .any((k) => k.startsWith('$chatId:') && !k.endsWith(':$myId'));

  // ── Auth ─────────────────────────────────────────────────────────────

  /// Отправить OTP-код на телефон. Возвращает dev-код (если сервер в dev).
  Future<String?> sendOtp(String phone) => ApiClient.sendOtp(phone);

  /// Проверить код и войти. true — успех.
  Future<bool> verifyOtp(String phone, String code) async {
    try {
      final user = await ApiClient.verifyOtp(phone, code);
      profile = VxProfile(
        id: user.id,
        phone: user.phone,
        displayName: user.displayName,
        avatar: user.avatar.isEmpty ? null : user.avatar,
        isOnline: true,
        bio: user.bio.isEmpty ? null : user.bio,
        birthday: user.birthday.isEmpty ? null : user.birthday,
      );
      _persistProfile();
      notifyListeners();
      await bootstrap();
      return true;
    } on ApiError catch (e) {
      lastError = e.message;
      return false;
    }
  }

  /// Восстановление сессии при старте (аналог `checkAuth`).
  Future<void> checkAuth() async {
    authLoading = true;
    notifyListeners();
    if (!ApiClient.isAuthorized) {
      final cached = LocalDb.getPref('tmessage_vx_profile');
      if (cached != null && cached.isNotEmpty) {
        try {
          profile = VxProfile.fromMap(
              (_jsonDecode(cached) as Map).cast<String, dynamic>());
        } catch (_) {}
      }
      authLoading = false;
      notifyListeners();
      return;
    }
    try {
      final user = await ApiClient.me();
      if (user != null) {
        profile = VxProfile(
          id: user.id,
          phone: user.phone,
          displayName: user.displayName,
          avatar: user.avatar.isEmpty ? null : user.avatar,
          isOnline: true,
          bio: user.bio.isEmpty ? null : user.bio,
          birthday: user.birthday.isEmpty ? null : user.birthday,
        );
        _persistProfile();
      }
    } catch (_) {
      // сервер недоступен — работаем с кэшем
    }
    authLoading = false;
    notifyListeners();
    await bootstrap();
  }

  Future<void> logout() async {
    await ApiClient.clearToken();
    profile = null;
    chats = <VxChat>[];
    messages.clear();
    drafts.clear();
    typing.clear();
    online.clear();
    activeChatId = null;
    TmSocket.instance.disconnect();
    LocalDb.setPref('tmessage_vx_profile', '');
    notifyListeners();
  }

  void _persistProfile() {
    final p = profile;
    if (p == null) return;
    LocalDb.setPref(
      'tmessage_vx_profile',
      jsonEncode(<String, dynamic>{
        'id': p.id,
        'phone': p.phone,
        'displayName': p.displayName,
        'avatar': p.avatar,
        'isOnline': true,
        'bio': p.bio,
        'birthday': p.birthday,
      }),
    );
  }

// ── Realtime-события Socket.IO ───────────────────────────────────────

  /// Подписка на события сервера (порт `useEffect` из ChatPage.tsx).
  void _bindSocket() {
    if (_socketBound) return;
    _socketBound = true;
    TmSocket.instance.eventStream.listen((e) {
      final name = e['name'] as String? ?? '';
      if (name.isEmpty) return;
      final raw = e['data'];
      _handleSocketEvent(
        name,
        raw is Map ? raw.cast<String, dynamic>() : <String, dynamic>{},
      );
    });
  }

  void _handleSocketEvent(String name, Map<String, dynamic> data) {
    switch (name) {
      case 'new_message':
        final m = VxMessage.fromMap(data);
        if (m.id.isEmpty || m.chatId.isEmpty) return;
        _upsertMessage(m, prepend: true);
        _bumpUnread(m);
        // Чат мог быть создан собеседником только что — подтягиваем список.
        if (!chats.any((c) => c.id == m.chatId)) unawaited(loadChats());
        notifyListeners();

      case 'scheduled_delivered':
        final m = VxMessage.fromMap(data);
        if (m.id.isNotEmpty) _upsertMessage(m, prepend: true);
        final recipient = data['_recipientName'] as String?;
        if (recipient != null && recipient.isNotEmpty) {
          _toast.add('Сообщение доставлено: $recipient');
        }
        notifyListeners();

      case 'message_edited':
        _replaceMessage(VxMessage.fromMap(data));
        notifyListeners();

      case 'message_deleted':
        _patchMessage(
          data['chatId'] as String? ?? '',
          data['messageId'] as String? ?? '',
          (m) => m.copyWith(isDeleted: true, content: '', media: <VxMedia>[]),
        );

      case 'messages_deleted':
      case 'messages_hidden':
        final chatId = data['chatId'] as String? ?? '';
        final ids = ((data['messageIds'] as List?) ?? <dynamic>[])
            .whereType<String>()
            .toSet();
        final list = messages[chatId];
        if (list == null || ids.isEmpty) return;
        messages[chatId] = list.where((m) => !ids.contains(m.id)).toList();
        notifyListeners();

      case 'reaction_added':
        final emoji = data['emoji'] as String? ?? '';
        final userId = data['userId'] as String? ?? '';
        _patchMessage(
          data['chatId'] as String? ?? '',
          data['messageId'] as String? ?? '',
          (m) => m.reactedBy(userId, emoji)
              ? m
              : m.copyWith(
                  reactions: <VxReaction>[
                    ...m.reactions,
                    VxReaction(emoji: emoji, userId: userId),
                  ],
                ),
        );

      case 'reaction_removed':
        final emoji = data['emoji'] as String? ?? '';
        final userId = data['userId'] as String? ?? '';
        _patchMessage(
          data['chatId'] as String? ?? '',
          data['messageId'] as String? ?? '',
          (m) => m.copyWith(
            reactions: m.reactions
                .where((r) => !(r.userId == userId && r.emoji == emoji))
                .toList(),
          ),
        );

      case 'messages_read':
        final chatId = data['chatId'] as String? ?? '';
        final by = data['userId'] as String? ?? '';
        if (by.isEmpty || by == myId) return;
        final ids = ((data['messageIds'] as List?) ?? <dynamic>[])
            .whereType<String>()
            .toSet();
        final list = messages[chatId];
        if (list == null) return;
        messages[chatId] = list.map((m) {
          if (ids.isNotEmpty && !ids.contains(m.id)) return m;
          if (m.readBy.contains(by)) return m;
          return m.copyWith(readBy: <String>[...m.readBy, by]);
        }).toList();
        notifyListeners();

      case 'user_typing':
        final chatId = data['chatId'] as String? ?? '';
        final userId = data['userId'] as String? ?? '';
        if (userId.isEmpty || userId == myId) return;
        typing['$chatId:$userId'] = true;
        notifyListeners();

      case 'user_stopped_typing':
        typing.remove(
            '${data['chatId'] as String? ?? ''}:${data['userId'] as String? ?? ''}');
        notifyListeners();

      case 'user_online':
        final userId = data['userId'] as String? ?? '';
        if (userId.isEmpty) return;
        online[userId] = true;
        notifyListeners();

      case 'user_offline':
        final userId = data['userId'] as String? ?? '';
        if (userId.isEmpty) return;
        online[userId] = false;
        notifyListeners();

      case 'message_pinned':
        final pinned = data['message'];
        if (pinned is Map) {
          _patchMessage(
            data['chatId'] as String? ?? '',
            (pinned.cast<String, dynamic>()['id'] as String?) ?? '',
            (m) => m,
          );
        }
        _pinnedByChat[data['chatId'] as String? ?? ''] =
            pinned is Map ? VxMessage.fromMap(pinned.cast<String, dynamic>()) : null;
        notifyListeners();

      case 'message_unpinned':
        final next = data['newPinnedMessage'];
        _pinnedByChat[data['chatId'] as String? ?? ''] =
            next is Map ? VxMessage.fromMap(next.cast<String, dynamic>()) : null;
        notifyListeners();

      case 'friend_request_received':
      case 'friend_request_accepted':
      case 'friend_removed':
        unawaited(loadFriends());

      default:
        // Звонки (call_*/group_call_*/ice_candidate) обрабатывает CallService.
        break;
    }
  }
  // ── Загрузка данных ──────────────────────────────────────────────────

  /// Первичная синхронизация после входа: чаты + подписки сокета.
  Future<void> bootstrap() async {
    _bindSocket();
    TmSocket.instance.connect();
    await Future.wait(<Future<void>>[loadChats(), loadStories()]);
  }

  Future<void> loadChats() async {
    try {
      final raw = await ApiClient.getChats();
      final list = raw.map(VxChat.fromMap).toList();
      // Избранное всегда сверху (порт сортировки сайдбара).
      list.sort((a, b) {
        if (a.isFavorites) return -1;
        if (b.isFavorites) return 1;
        return 0;
      });
      chats = list;
      notifyListeners();
    } catch (e) {
      lastError = e is ApiError ? e.message : 'Не удалось загрузить чаты';
      notifyListeners();
    }
  }

  Future<void> loadMessages(String chatId) async {
    try {
      final raw = await ApiClient.fetchMessages(chatId);
      messages[chatId] = raw.map(VxMessage.fromMap).toList();
      notifyListeners();
      markRead(chatId);
    } catch (e) {
      lastError = e is ApiError ? e.message : 'Не удалось загрузить сообщения';
      notifyListeners();
    }
  }

  void setActiveChat(String? chatId) {
    activeChatId = chatId;
    if (chatId != null) {
      TmSocket.instance.joinChat(chatId);
      unawaited(loadMessages(chatId));
    }
    notifyListeners();
  }

  void setSearch(String q) {
    searchQuery = q;
    notifyListeners();
  }

  // ── Действия ─────────────────────────────────────────────────────────

  /// Отправка сообщения через сокет (как в ChatView референса).
  void sendMessage({
    required String chatId,
    String content = '',
    String type = 'text',
    String? replyToId,
    String? quote,
    String? forwardedFromId,
    String? mediaUrl,
    String? mediaType,
    String? fileName,
    int? fileSize,
    int? duration,
    DateTime? scheduledAt,
  }) {
    TmSocket.instance.emit('send_message', <String, dynamic>{
      'chatId': chatId,
      'content': content,
      'type': type,
      'replyToId': ?replyToId,
      'quote': ?quote,
      'forwardedFromId': ?forwardedFromId,
      'mediaUrl': ?mediaUrl,
      'mediaType': ?mediaType,
      'fileName': ?fileName,
      'fileSize': ?fileSize,
      'duration': ?duration,
      'scheduledAt': ?scheduledAt?.toIso8601String(),
    });
  }

  void editMessage(String chatId, String messageId, String content) =>
      TmSocket.instance.emit('edit_message', <String, dynamic>{
        'chatId': chatId,
        'messageId': messageId,
        'content': content,
      });

  /// [forAll] = false — скрыть только у себя (HiddenMessage).
  void deleteMessage(String chatId, String messageId, {bool forAll = false}) =>
      TmSocket.instance.emit('delete_message', <String, dynamic>{
        'chatId': chatId,
        'messageId': messageId,
        'deleteForAll': forAll,
      });

  void addReaction(String chatId, String messageId, String emoji) =>
      TmSocket.instance.emit('add_reaction', <String, dynamic>{
        'chatId': chatId,
        'messageId': messageId,
        'emoji': emoji,
      });

  void removeReaction(String chatId, String messageId, String emoji) =>
      TmSocket.instance.emit('remove_reaction', <String, dynamic>{
        'chatId': chatId,
        'messageId': messageId,
        'emoji': emoji,
      });

  /// Переключить реакцию (поставил → убрал).
  void toggleReaction(String chatId, VxMessage m, String emoji) {
    if (m.reactedBy(myId, emoji)) {
      removeReaction(chatId, m.id, emoji);
    } else {
      addReaction(chatId, m.id, emoji);
    }
  }

  void pinMessage(String chatId, String messageId) =>
      TmSocket.instance.emit('pin_message', <String, dynamic>{
        'chatId': chatId,
        'messageId': messageId,
      });

  void unpinMessage(String chatId, String messageId) =>
      TmSocket.instance.emit('unpin_message', <String, dynamic>{
        'chatId': chatId,
        'messageId': messageId,
      });

  void sendTyping(String chatId) =>
      TmSocket.instance.emitRaw('typing_start', chatId);

  void stopTyping(String chatId) =>
      TmSocket.instance.emitRaw('typing_stop', chatId);

  // ── Хелперы ленты ────────────────────────────────────────────────────

  /// Вставить или обновить сообщение в ленте чата (новые — сверху).
  void _upsertMessage(VxMessage m, {bool prepend = false}) {
    final list = messages[m.chatId] ?? <VxMessage>[];
    final idx = list.indexWhere((x) => x.id == m.id);
    if (idx >= 0) {
      list[idx] = m;
    } else if (prepend) {
      list.insert(0, m);
    } else {
      list.add(m);
    }
    messages[m.chatId] = list;
    _setChatPreview(m);
  }

  /// Обновить превью последнего сообщения в списке чатов (ChatListItem).
  void _setChatPreview(VxMessage m) {
    final i = chats.indexWhere((c) => c.id == m.chatId);
    if (i < 0) return;
    final rest =
        chats[i].messages.where((x) => x.id != m.id).toList(growable: false);
    final copy = <VxChat>[...chats];
    copy[i] = chats[i].copyWith(messages: <VxMessage>[m, ...rest]);
    chats = copy;
  }

  /// Счётчик непрочитанных: +1 для входящих в неактивный чат.
  void _bumpUnread(VxMessage m) {
    if (m.senderId == myId) return;
    final i = chats.indexWhere((c) => c.id == m.chatId);
    if (i < 0) return;
    if (activeChatId == m.chatId) {
      // Открытый чат — сразу отмечаем прочитанным.
      unawaited(Future<void>.delayed(Duration.zero, () => markRead(m.chatId)));
      return;
    }
    final copy = <VxChat>[...chats];
    copy[i] = chats[i].copyWith(unreadCount: chats[i].unreadCount + 1);
    chats = copy;
  }

  /// Полная замена сообщения (message_edited содержит всё сообщение).
  void _replaceMessage(VxMessage m) => _upsertMessage(m);

  /// Точечно изменить сообщение в ленте по id.
  void _patchMessage(
    String chatId,
    String messageId,
    VxMessage Function(VxMessage m) fn,
  ) {
    if (chatId.isEmpty || messageId.isEmpty) return;
    final list = messages[chatId];
    if (list == null) return;
    final idx = list.indexWhere((m) => m.id == messageId);
    if (idx < 0) return;
    list[idx] = fn(list[idx]);
    notifyListeners();
  }

  /// Закреплённое сообщение чата (сокет-событие или данные чата).
  VxMessage? pinnedMessage(String chatId) {
    if (_pinnedByChat.containsKey(chatId)) return _pinnedByChat[chatId];
    for (final c in chats) {
      if (c.id == chatId && c.pinnedMessages.isNotEmpty) {
        return c.pinnedMessages.first.message;
      }
    }
    return null;
  }

  /// Отметить непрочитанные входящие как прочитанные.
  void markRead(String chatId) {
    final list = messages[chatId] ?? <VxMessage>[];
    final ids = list
        .where((m) => m.senderId != myId && !m.readBy.contains(myId))
        .map((m) => m.id)
        .toList();
    if (ids.isEmpty) return;
    TmSocket.instance.emit('read_messages', <String, dynamic>{
      'chatId': chatId,
      'messageIds': ids,
    });
  }

  // ── Истории и друзья ─────────────────────────────────────────────────

  Future<void> loadStories() async {
    try {
      final raw = await ApiClient.getStories();
      stories = raw.map(VxStoryGroup.fromMap).toList();
      notifyListeners();
    } catch (_) {}
  }

  Future<void> loadFriends() async {
    try {
      final raw = await ApiClient.getFriends();
      friends = raw.map(VxFriend.fromMap).toList();
      final req = await ApiClient.getFriendRequests();
      friendRequests = req.map(VxFriendRequest.fromMap).toList();
      notifyListeners();
    } catch (_) {}
  }

  // ── Черновики ────────────────────────────────────────────────────────

  void setDraft(String chatId, String value) {
    if (value.isEmpty) {
      drafts.remove(chatId);
    } else {
      drafts[chatId] = value;
    }
  }
}

/// Безопасный jsonDecode (возвращает Map или пустой Map).
dynamic _jsonDecode(String raw) {
  try {
    return jsonDecode(raw);
  } catch (_) {
    return <String, dynamic>{};
  }
}
