import 'package:tmessage/src/models.dart';

/// Offline seed data so the mockup works before your localhost server is up.
/// The layout of these lists matches the JSON contract of the future backend.

const List<Chat> _chats = [
  Chat(id: 'c1', name: 'Аня', colorSeed: '3E5F9E', lastMessage: 'Давай созвонимся завтра?', lastTime: '10:42', unread: 2, online: true),
  Chat(id: 'c2', name: 'Продуктовая команда', isGroup: true, colorSeed: '2E6A45', lastMessage: 'Михаил: собрание в 18:00', lastTime: '09:15', unread: 12),
  Chat(id: 'c3', name: 'Папа', colorSeed: '6750A4', lastMessage: 'Принеси хлеб, пожалуйста', lastTime: 'Вчера', unread: 0, online: true),
  Chat(id: 'c4', name: 'Димон', colorSeed: '984061', lastMessage: 'Скинь потом код, ок?', lastTime: 'Вчера'),
  Chat(id: 'c5', name: 'Учёба', isGroup: true, colorSeed: '0B57D0', lastMessage: 'Лектор перенёс занятие', lastTime: 'Пн'),
];

const Map<String, List<Message>> _threads = {
  'c1': [
    Message(id: 'c1m1', chatId: 'c1', text: 'Привет! Как дела?', time: '10:18'),
    Message(id: 'c1m2', chatId: 'c1', text: 'Всё отлично, как ты?', time: '10:25', outgoing: true, status: 'read'),
    Message(id: 'c1m3', chatId: 'c1', text: 'Слушай, есть минутка поговорить про завтра?', time: '10:40'),
    Message(id: 'c1m4', chatId: 'c1', text: 'Давай созвонимся завтра?', time: '10:42'),
  ],
  'c2': [
    Message(id: 'c2m1', chatId: 'c2', text: 'Михаил: привет, коллеги 👋', time: '08:57'),
    Message(id: 'c2m2', chatId: 'c2', text: 'Михаил: собрание в 18:00, в комнате 3', time: '09:15'),
  ],
};

/// All chats for the "Chats" screen.
List<Chat> mockChats() => List.of(_chats);

/// Messages of one chat, or an empty list when unknown.
List<Message> mockMessages(String chatId) {
  final t = _threads[chatId];
  if (t == null) return <Message>[];
  if (chatId == 'c2') {
    // a couple of authored replies to show the bubbles from both sides
    return List.of(t)
      ..add(Message(id: 'c2m3', chatId: 'c2', text: 'Буду, спасибо', time: '09:20', outgoing: true, status: 'read'));
  }
  return List.of(t);
}

const List<Contact> _contacts = [
  Contact(id: 'k1', name: 'Аня', phone: '+7 900 111-22-33', colorSeed: '3E5F9E', online: true),
  Contact(id: 'k2', name: 'Папа', phone: '+7 900 222-33-44', colorSeed: '6750A4', online: true),
  Contact(id: 'k3', name: 'Димон', phone: '+7 900 333-44-55', colorSeed: '984061'),
  Contact(id: 'k4', name: 'Лена', phone: '+7 900 444-55-66', colorSeed: 'B3261E'),
  Contact(id: 'k5', name: 'Саша', phone: '+7 900 555-66-77', colorSeed: '2E6A45'),
  Contact(id: 'k6', name: 'Мария', phone: '+7 900 666-77-88', colorSeed: '00696E'),
];

/// The phone book available for starting a new conversation.
List<Contact> mockContacts() => List.of(_contacts);