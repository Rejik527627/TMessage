/// Data model for the TMessage messenger mockup.
///
/// The same JSON shape is what the future server returns/accepts, so the API
/// client and the offline store share one contract.

/// A single contact (phone book entry) — like Telegram's contacts.
class Contact {
  final String id;
  final String name;
  final String phone;
  final String colorSeed;
  final bool online;

  const Contact({
    required this.id,
    required this.name,
    required this.phone,
    required this.colorSeed,
    this.online = false,
  });
}

/// A single chat (private or group).
class Chat {
  final String id;
  final String name;
  /// phone, with которого собеседник вошёл (для локального отображения).
  final String peerPhone;
  /// uuid собеседника в `public.users` (совпадает с sender_id в messages).
  final String peerId;
  /// uuid приватного чата в `public.chats` (совпадает с messages.chat_id).
  final String remoteChatId;
  final bool isGroup;
  /// HCL/avatar color discriminator used to paint the default avatar.
  final String colorSeed;
  final String lastMessage;
  final String lastTime;
  final int unread;
  final bool online;

  const Chat({
    required this.id,
    required this.name,
    this.peerPhone = '',
    this.peerId = '',
    this.remoteChatId = '',
    this.isGroup = false,
    required this.colorSeed,
    required this.lastMessage,
    required this.lastTime,
    this.unread = 0,
    this.online = false,
  });
}

/// One message bubble inside a conversation.
class Message {
  final String id;
  final String chatId;
  final String text;
  final String time;
  /// How a message travelled: incoming (them) or outgoing (me).
  final bool outgoing;
  /// delivery marker for outgoing messages: sending / sent / delivered / read.
  final String status;
  /// Attachment kind: '' (text) | 'image' | 'video' | 'file'.
  final String type;
  /// data: URL of the attachment (referens/script.js stores base64 dataURLs).
  final String src;
  /// Original file name (attachments only).
  final String name;
  /// Human readable size like "2.1 MB" (attachments only).
  final String size;
  /// File extension without dot, like "pdf" (attachments only).
  final String ext;
  /// MIME type of the attachment.
  final String mime;
  final String senderPhone;
  /// uuid отправителя в `public.users` (см. messages.sender_id).
  final String senderId;
  /// Время отправки (мс с эпохи). Форматируется под часы того, кто смотрит.
  final int createdAt;

  const Message({
    required this.id,
    required this.chatId,
    required this.text,
    required this.time,
    this.outgoing = false,
    this.status = '',
    this.type = '',
    this.src = '',
    this.name = '',
    this.size = '',
    this.ext = '',
    this.mime = '',
    this.senderPhone = '',
    this.senderId = '',
    this.createdAt = 0,
  });

  bool get isAttachment => type.isNotEmpty;
  bool get isRead => status == 'read';
}

/// The logged-in user.
class Account {
  /// uuid в `public.users` (равен messages.sender_id / chats.created_by).
  final String id;
  final String phone;
  final String name;
  /// Фамилия (необязательно).
  final String surname;
  /// @ник (латиница/цифры/«_») — совпадает с users.username в БД.
  final String username;
  final String bio;

  const Account({
    this.id = '',
    required this.phone,
    required this.name,
    this.surname = '',
    this.username = '',
    this.bio = '',
  });

  /// Имя + фамилия (если указана) — для отображения.
  String get fullName => surname.isEmpty ? name : '$name $surname';
}

// ----- (de)serialization to plain JSON-able maps -----

Map<String, Object?> contactToMap(Contact c) => {
  'id': c.id,
  'name': c.name,
  'phone': c.phone,
  'colorSeed': c.colorSeed,
  'online': c.online,
};

Map<String, Object?> chatToMap(Chat c) => {
  'id': c.id,
  'name': c.name,
  'peerPhone': c.peerPhone,
  'peerId': c.peerId,
  'remoteChatId': c.remoteChatId,
  'isGroup': c.isGroup,
  'colorSeed': c.colorSeed,
  'lastMessage': c.lastMessage,
  'lastTime': c.lastTime,
  'unread': c.unread,
  'online': c.online,
};

Map<String, Object?> messageToMap(Message m) => {
  'id': m.id,
  'chatId': m.chatId,
  'text': m.text,
  'time': m.time,
  'outgoing': m.outgoing,
  'status': m.status,
  'type': m.type,
  'src': m.src,
  'name': m.name,
  'size': m.size,
  'ext': m.ext,
  'mime': m.mime,
  'senderPhone': m.senderPhone,
  'senderId': m.senderId,
  'createdAt': m.createdAt,
};

Contact contactFromMap(Map r) => Contact(
  id: (r['id'] as String?) ?? '',
  name: (r['name'] as String?) ?? '?',
  phone: (r['phone'] as String?) ?? '',
  colorSeed: (r['colorSeed'] as String?) ?? '6750A4',
  online: (r['online'] as bool?) ?? false,
);

Chat chatFromMap(Map r) => Chat(
  id: (r['id'] as String?) ?? '',
  name: (r['name'] as String?) ?? '?',
  peerPhone: (r['peerPhone'] as String?) ?? '',
  peerId: (r['peerId'] as String?) ?? '',
  remoteChatId: (r['remoteChatId'] as String?) ?? '',
  isGroup: (r['isGroup'] as bool?) ?? false,
  colorSeed: (r['colorSeed'] as String?) ?? '6750A4',
  lastMessage: (r['lastMessage'] as String?) ?? '',
  lastTime: (r['lastTime'] as String?) ?? '',
  unread: (r['unread'] as int?) ?? 0,
  online: (r['online'] as bool?) ?? false,
);

Message messageFromMap(Map r) => Message(
  id: (r['id'] as String?) ?? '',
  chatId: (r['chatId'] as String?) ?? '',
  text: (r['text'] as String?) ?? '',
  time: (r['time'] as String?) ?? '',
  outgoing: (r['outgoing'] as bool?) ?? false,
  status: (r['status'] as String?) ?? '',
  type: (r['type'] as String?) ?? '',
  src: (r['src'] as String?) ?? '',
  name: (r['name'] as String?) ?? '',
  size: (r['size'] as String?) ?? '',
  ext: (r['ext'] as String?) ?? '',
  mime: (r['mime'] as String?) ?? '',
  senderPhone: (r['senderPhone'] as String?) ?? '',
  senderId: (r['senderId'] as String?) ?? '',
  createdAt: (r['createdAt'] as int?) ?? 0,
);