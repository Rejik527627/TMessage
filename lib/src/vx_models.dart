/// Модели данных Vortex (порт referens/telega/apps/web/src/lib/types.ts).
///
/// Единственное отличие от референса: вместо `username` у пользователя
/// `phone` — вход по номеру телефона + OTP-код (как было в TMessage).
library;

/// Базовый профиль пользователя (`UserBasic`).
class VxUser {
  final String id;
  final String phone;
  final String displayName;
  final String? avatar;

  const VxUser({
    required this.id,
    required this.phone,
    required this.displayName,
    this.avatar,
  });

  factory VxUser.fromMap(Map<String, dynamic> r) => VxUser(
        id: r['id'] as String? ?? '',
        phone: r['phone'] as String? ?? '',
        displayName: r['displayName'] as String? ?? r['phone'] as String? ?? 'Пользователь',
        avatar: r['avatar'] as String?,
      );

  String get name => displayName.isNotEmpty ? displayName : phone;
}

/// Профиль с присутствием (`UserPresence`).
class VxUserPresence extends VxUser {
  final bool isOnline;
  final DateTime? lastSeen;

  const VxUserPresence({
    required super.id,
    required super.phone,
    required super.displayName,
    super.avatar,
    this.isOnline = false,
    this.lastSeen,
  });

  factory VxUserPresence.fromMap(Map<String, dynamic> r) => VxUserPresence(
        id: r['id'] as String? ?? '',
        phone: r['phone'] as String? ?? '',
        displayName:
            r['displayName'] as String? ?? r['phone'] as String? ?? 'Пользователь',
        avatar: r['avatar'] as String?,
        isOnline: r['isOnline'] == true,
        lastSeen: vxDate(r['lastSeen']),
      );

  VxUserPresence copyWith({bool? isOnline, DateTime? lastSeen}) => VxUserPresence(
        id: id,
        phone: phone,
        displayName: displayName,
        avatar: avatar,
        isOnline: isOnline ?? this.isOnline,
        lastSeen: lastSeen ?? this.lastSeen,
      );
}

/// Полный профиль (`User`).
class VxProfile extends VxUserPresence {
  final String? bio;
  final String? birthday;
  final bool hideStoryViews;

  const VxProfile({
    required super.id,
    required super.phone,
    required super.displayName,
    super.avatar,
    super.isOnline,
    super.lastSeen,
    this.bio,
    this.birthday,
    this.hideStoryViews = false,
  });

  factory VxProfile.fromMap(Map<String, dynamic> r) => VxProfile(
        id: r['id'] as String? ?? '',
        phone: r['phone'] as String? ?? '',
        displayName: r['displayName'] as String? ?? '',
        avatar: r['avatar'] as String?,
        isOnline: r['isOnline'] == true,
        lastSeen: vxDate(r['lastSeen']),
        bio: r['bio'] as String?,
        birthday: r['birthday'] as String?,
        hideStoryViews: r['hideStoryViews'] == true,
      );

  /// Копия профиля с изменёнными полями (не переопределяет presence-copyWith).
  VxProfile withProfile({
    String? displayName,
    String? avatar,
    String? bio,
    String? birthday,
    bool? hideStoryViews,
  }) =>
      VxProfile(
        id: id,
        phone: phone,
        displayName: displayName ?? this.displayName,
        avatar: avatar ?? this.avatar,
        isOnline: isOnline,
        lastSeen: lastSeen,
        bio: bio ?? this.bio,
        birthday: birthday ?? this.birthday,
        hideStoryViews: hideStoryViews ?? this.hideStoryViews,
      );
}

/// Участник чата (`ChatMember`).
class VxChatMember {
  final String id;
  final String userId;
  final String role; // member | admin | owner
  final bool isPinned;
  final bool isMuted;
  final bool isArchived;
  final DateTime? clearedAt;
  final VxUserPresence user;

  const VxChatMember({
    required this.id,
    required this.userId,
    this.role = 'member',
    this.isPinned = false,
    this.isMuted = false,
    this.isArchived = false,
    this.clearedAt,
    required this.user,
  });

  factory VxChatMember.fromMap(Map<String, dynamic> r) => VxChatMember(
        id: r['id'] as String? ?? '',
        userId: r['userId'] as String? ?? '',
        role: r['role'] as String? ?? 'member',
        isPinned: r['isPinned'] == true,
        isMuted: r['isMuted'] == true,
        isArchived: r['isArchived'] == true,
        clearedAt: vxDate(r['clearedAt']),
        user: VxUserPresence.fromMap(
            (r['user'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{}),
      );
}

/// Парсит ISO-дату сервера в локальное время.
DateTime? vxDate(Object? v) {
  if (v is String && v.isNotEmpty) return DateTime.tryParse(v)?.toLocal();
  return null;
}

/// Медиа-вложение (`MediaItem`).
class VxMedia {
  final String id;
  final String type; // image | video | voice | file | gif | audio
  final String url;
  final String? filename;
  final String? thumbnail;
  final int? size;
  final int? duration; // секунды
  final int? width;
  final int? height;

  const VxMedia({
    this.id = '',
    required this.type,
    required this.url,
    this.filename,
    this.thumbnail,
    this.size,
    this.duration,
    this.width,
    this.height,
  });

  factory VxMedia.fromMap(Map<String, dynamic> r) => VxMedia(
        id: r['id'] as String? ?? '',
        type: r['type'] as String? ?? 'file',
        url: r['url'] as String? ?? '',
        filename: r['filename'] as String?,
        thumbnail: r['thumbnail'] as String?,
        size: (r['size'] as num?)?.toInt(),
        duration: (r['duration'] as num?)?.toInt(),
        width: (r['width'] as num?)?.toInt(),
        height: (r['height'] as num?)?.toInt(),
      );
}

/// Реакция (`Reaction`).
class VxReaction {
  final String id;
  final String emoji;
  final String userId;

  const VxReaction({this.id = '', required this.emoji, required this.userId});

  factory VxReaction.fromMap(Map<String, dynamic> r) => VxReaction(
        id: r['id'] as String? ?? '',
        emoji: r['emoji'] as String? ?? '',
        userId: r['userId'] as String? ?? '',
      );
}

/// Сообщение (`Message`).
class VxMessage {
  final String id;
  final String chatId;
  final String senderId;
  final String content;
  final String type; // text | image | video | voice | file | gif
  final String? replyToId;
  final String? quote;
  final String? forwardedFromId;
  final bool isEdited;
  final bool isDeleted;
  final DateTime? scheduledAt;
  final DateTime createdAt;
  final VxUser sender;
  final VxMessageReply? replyTo;
  final VxUser? forwardedFrom;
  final List<VxMedia> media;
  final List<VxReaction> reactions;
  final List<String> readBy; // userIds
  final bool isPending; // локальное, ещё не подтверждено сервером

  const VxMessage({
    required this.id,
    required this.chatId,
    required this.senderId,
    this.content = '',
    this.type = 'text',
    this.replyToId,
    this.quote,
    this.forwardedFromId,
    this.isEdited = false,
    this.isDeleted = false,
    this.scheduledAt,
    required this.createdAt,
    required this.sender,
    this.replyTo,
    this.forwardedFrom,
    this.media = const <VxMedia>[],
    this.reactions = const <VxReaction>[],
    this.readBy = const <String>[],
    this.isPending = false,
  });

  factory VxMessage.fromMap(Map<String, dynamic> r) => VxMessage(
        id: r['id'] as String? ?? '',
        chatId: r['chatId'] as String? ?? '',
        senderId: r['senderId'] as String? ?? '',
        content: r['content'] as String? ?? '',
        type: r['type'] as String? ?? 'text',
        replyToId: r['replyToId'] as String?,
        quote: r['quote'] as String?,
        forwardedFromId: r['forwardedFromId'] as String?,
        isEdited: r['isEdited'] == true,
        isDeleted: r['isDeleted'] == true,
        scheduledAt: vxDate(r['scheduledAt']),
        createdAt: vxDate(r['createdAt']) ?? DateTime.now(),
        sender: VxUser.fromMap(
            (r['sender'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{}),
        replyTo: r['replyTo'] is Map
            ? VxMessageReply.fromMap((r['replyTo'] as Map).cast<String, dynamic>())
            : null,
        forwardedFrom: r['forwardedFrom'] is Map
            ? VxUser.fromMap((r['forwardedFrom'] as Map).cast<String, dynamic>())
            : null,
        media: ((r['media'] as List?) ?? <dynamic>[])
            .whereType<Map>()
            .map((m) => VxMedia.fromMap(m.cast<String, dynamic>()))
            .toList(),
        reactions: ((r['reactions'] as List?) ?? <dynamic>[])
            .whereType<Map>()
            .map((m) => VxReaction.fromMap(m.cast<String, dynamic>()))
            .toList(),
        readBy: ((r['readBy'] as List?) ?? <dynamic>[])
            .whereType<Map>()
            .map((m) => m['userId'] as String? ?? '')
            .where((id) => id.isNotEmpty)
            .toList(),
      );

VxMessage copyWith({
    String? id,
    String? content,
    bool? isEdited,
    bool? isDeleted,
    List<VxMedia>? media,
    List<VxReaction>? reactions,
    List<String>? readBy,
    bool? isPending,
    DateTime? createdAt,
    VxMessageReply? replyTo,
    String? replyToId,
    String? quote,
    VxUser? forwardedFrom,
    String? forwardedFromId,
    DateTime? scheduledAt,
  }) =>
      VxMessage(
        id: id ?? this.id,
        chatId: chatId,
        senderId: senderId,
        content: content ?? this.content,
        type: type,
        replyToId: replyToId ?? this.replyToId,
        quote: quote ?? this.quote,
        forwardedFromId: forwardedFromId ?? this.forwardedFromId,
        isEdited: isEdited ?? this.isEdited,
        isDeleted: isDeleted ?? this.isDeleted,
        scheduledAt: scheduledAt ?? this.scheduledAt,
        createdAt: createdAt ?? this.createdAt,
        sender: sender,
        replyTo: replyTo ?? this.replyTo,
        forwardedFrom: forwardedFrom ?? this.forwardedFrom,
        media: media ?? this.media,
        reactions: reactions ?? this.reactions,
        readBy: readBy ?? this.readBy,
        isPending: isPending ?? this.isPending,
      );

  /// Реакции, сгруппированные по emoji: {'🔥': 3}.
  Map<String, int> get reactionCounts {
    final out = <String, int>{};
    for (final r in reactions) {
      out[r.emoji] = (out[r.emoji] ?? 0) + 1;
    }
    return out;
  }

  /// Поставил ли [userId] реакцию [emoji].
  bool reactedBy(String userId, String emoji) =>
      reactions.any((r) => r.userId == userId && r.emoji == emoji);

  /// Превью для списка чатов (порт ChatListItem).
  /// Это голосовое сообщение (по типу или медиа).
  bool get isVoice =>
      type == 'voice' || media.any((x) => x.type == 'voice' || x.type == 'audio');

  /// Длительность медиа (сек), если есть.
  int? get duration => media.isNotEmpty ? media.first.duration : null;

  String get preview {
    if (isDeleted) return 'Сообщение удалено';
    if (type == 'voice') return 'Голосовое сообщение';
    if (media.isNotEmpty) {
      final t = media.first.type;
      if (t == 'image') return 'Фото';
      if (t == 'video') return 'Видео';
      if (t == 'voice' || t == 'audio') return 'Голосовое сообщение';
      return 'Файл';
    }
    return content;
  }
}

/// Цитата сообщения, на которое отвечают (`replyTo`).
class VxMessageReply {
  final String id;
  final String content;
  final String senderName;

  const VxMessageReply({
    required this.id,
    this.content = '',
    this.senderName = '',
  });

  factory VxMessageReply.fromMap(Map<String, dynamic> r) {
    final s = (r['sender'] as Map?)?.cast<String, dynamic>();
    return VxMessageReply(
      id: r['id'] as String? ?? '',
      content: r['content'] as String? ?? '',
      senderName: s?['displayName'] as String? ?? s?['phone'] as String? ?? '',
    );
  }
}

/// Чат (`Chat`): personal / group / favorites.
class VxChat {
  final String id;
  final String type;
  final String? name;
  final String? avatar;
  final DateTime createdAt;
  final List<VxChatMember> members;
  final List<VxMessage> messages;
  final int unreadCount;
  final List<VxPinned> pinnedMessages;

  const VxChat({
    required this.id,
    this.type = 'personal',
    this.name,
    this.avatar,
    required this.createdAt,
    this.members = const <VxChatMember>[],
    this.messages = const <VxMessage>[],
    this.unreadCount = 0,
    this.pinnedMessages = const <VxPinned>[],
  });

  factory VxChat.fromMap(Map<String, dynamic> r) => VxChat(
        id: r['id'] as String? ?? '',
        type: r['type'] as String? ?? 'personal',
        name: r['name'] as String?,
        avatar: r['avatar'] as String?,
        createdAt: vxDate(r['createdAt']) ?? DateTime.now(),
        members: ((r['members'] as List?) ?? <dynamic>[])
            .whereType<Map>()
            .map((m) => VxChatMember.fromMap(m.cast<String, dynamic>()))
            .toList(),
        messages: ((r['messages'] as List?) ?? <dynamic>[])
            .whereType<Map>()
            .map((m) => VxMessage.fromMap(m.cast<String, dynamic>()))
            .toList(),
        unreadCount: (r['unreadCount'] as num?)?.toInt() ?? 0,
        pinnedMessages: ((r['pinnedMessages'] as List?) ?? <dynamic>[])
            .whereType<Map>()
            .map((m) => VxPinned.fromMap(m.cast<String, dynamic>()))
            .toList(),
      );

  /// Собеседник личного чата (все, кроме [myId]).
  VxChatMember? peer(String myId) {
    for (final m in members) {
      if (m.userId != myId) return m;
    }
    return null;
  }

  /// Мой членский статус.
  VxChatMember? me(String myId) {
    for (final m in members) {
      if (m.userId == myId) return m;
    }
    return null;
  }

  /// Отображаемое имя (порт ChatListItem: favorites → personal → group).
  String displayName(String myId) {
    if (type == 'favorites') return 'Избранное';
    if (type == 'personal') {
      final p = peer(myId);
      return p?.user.displayName.isNotEmpty == true
          ? p!.user.displayName
          : (p?.user.phone ?? 'Чат');
    }
    return name?.isNotEmpty == true ? name! : 'Группа';
  }

  /// Аватар чата.
  String? displayAvatar(String myId) {
    if (type == 'favorites') return null;
    if (type == 'personal') return peer(myId)?.user.avatar;
    return avatar;
  }

  bool get isFavorites => type == 'favorites';
  bool get isGroup => type == 'group';

  /// Онлайн ли собеседник (только личные чаты, как в ChatListItem).
  bool isPeerOnline(String myId) =>
      !isGroup && !isFavorites && (peer(myId)?.user.isOnline ?? false);

  VxMessage? get lastMessage => messages.isEmpty ? null : messages.first;

  VxChat copyWith({
    int? unreadCount,
    List<VxMessage>? messages,
    List<VxChatMember>? members,
    List<VxPinned>? pinnedMessages,
    String? name,
    String? avatar,
  }) =>
      VxChat(
        id: id,
        type: type,
        name: name ?? this.name,
        avatar: avatar ?? this.avatar,
        createdAt: createdAt,
        members: members ?? this.members,
        messages: messages ?? this.messages,
        unreadCount: unreadCount ?? this.unreadCount,
        pinnedMessages: pinnedMessages ?? this.pinnedMessages,
      );
}

/// Закреплённое сообщение (`PinnedMessage`).
class VxPinned {
  final String id;
  final VxMessage message;
  const VxPinned({required this.id, required this.message});

  factory VxPinned.fromMap(Map<String, dynamic> r) => VxPinned(
        id: r['id'] as String? ?? '',
        message: VxMessage.fromMap(
            (r['message'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{}),
      );
}

/// История (`Story`) — живёт 24 часа.
class VxStory {
  final String id;
  final String type; // image | video | text
  final String? mediaUrl;
  final String? content;
  final String? bgColor;
  final DateTime createdAt;
  final DateTime expiresAt;
  final int viewCount;
  final bool viewed;

  const VxStory({
    required this.id,
    this.type = 'image',
    this.mediaUrl,
    this.content,
    this.bgColor,
    required this.createdAt,
    required this.expiresAt,
    this.viewCount = 0,
    this.viewed = false,
  });

  factory VxStory.fromMap(Map<String, dynamic> r) => VxStory(
        id: r['id'] as String? ?? '',
        type: r['type'] as String? ?? 'image',
        mediaUrl: r['mediaUrl'] as String?,
        content: r['content'] as String?,
        bgColor: r['bgColor'] as String?,
        createdAt: vxDate(r['createdAt']) ?? DateTime.now(),
        expiresAt: vxDate(r['expiresAt']) ?? DateTime.now(),
        viewCount: (r['viewCount'] as num?)?.toInt() ?? 0,
        viewed: r['viewed'] == true,
      );
}

/// Группа историй одного пользователя (`StoryGroup`).
class VxStoryGroup {
  final VxUser user;
  final List<VxStory> stories;
  final bool hasUnviewed;

  const VxStoryGroup({
    required this.user,
    this.stories = const <VxStory>[],
    this.hasUnviewed = false,
  });

  factory VxStoryGroup.fromMap(Map<String, dynamic> r) => VxStoryGroup(
        user: VxUser.fromMap(
            (r['user'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{}),
        stories: ((r['stories'] as List?) ?? <dynamic>[])
            .whereType<Map>()
            .map((m) => VxStory.fromMap(m.cast<String, dynamic>()))
            .toList(),
        hasUnviewed: r['hasUnviewed'] == true,
      );
}

/// Заявка в друзья (`FriendRequest`).
class VxFriendRequest {
  final String id;
  final VxProfile user;
  final DateTime createdAt;

  const VxFriendRequest({
    required this.id,
    required this.user,
    required this.createdAt,
  });

  factory VxFriendRequest.fromMap(Map<String, dynamic> r) => VxFriendRequest(
        id: r['id'] as String? ?? '',
        user: VxProfile.fromMap(
            (r['user'] as Map?)?.cast<String, dynamic>() ?? <String, dynamic>{}),
        createdAt: vxDate(r['createdAt']) ?? DateTime.now(),
      );
}

/// Друг (с id записи дружбы) — `FriendWithId`.
class VxFriend extends VxUserPresence {
  final String friendshipId;

  const VxFriend({
    required super.id,
    required super.phone,
    required super.displayName,
    super.avatar,
    super.isOnline,
    super.lastSeen,
    required this.friendshipId,
  });

  factory VxFriend.fromMap(Map<String, dynamic> r) => VxFriend(
        id: r['id'] as String? ?? '',
        phone: r['phone'] as String? ?? '',
        displayName: r['displayName'] as String? ?? r['phone'] as String? ?? '',
        avatar: r['avatar'] as String?,
        isOnline: r['isOnline'] == true,
        lastSeen: vxDate(r['lastSeen']),
        friendshipId: r['friendshipId'] as String? ?? '',
      );
}

/// Статус дружбы (`FriendshipStatus`).
class VxFriendshipStatus {
  final String status; // none | pending | accepted | declined | self
  final String? friendshipId;
  final String? direction; // incoming | outgoing

  const VxFriendshipStatus({
    this.status = 'none',
    this.friendshipId,
    this.direction,
  });

  factory VxFriendshipStatus.fromMap(Map<String, dynamic> r) =>
      VxFriendshipStatus(
        status: r['status'] as String? ?? 'none',
        friendshipId: r['friendshipId'] as String?,
        direction: r['direction'] as String?,
      );
}

/// Входящий звонок (`CallInfo`).
class VxIncomingCall {
  final String from;
  final Map<String, dynamic> offer;
  final String callType; // voice | video
  final String chatId;
  final VxUser? callerInfo;

  const VxIncomingCall({
    required this.from,
    required this.offer,
    required this.callType,
    required this.chatId,
    this.callerInfo,
  });
}

/// Максимальный размер файла (50 МБ) — `MAX_FILE_SIZE`.
const int vxMaxFileSize = 50 * 1024 * 1024;

/// Максимальный размер аватара (5 МБ) — `MAX_AVATAR_SIZE`.
const int vxMaxAvatarSize = 5 * 1024 * 1024;
