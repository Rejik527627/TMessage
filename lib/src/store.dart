import 'dart:convert';
import 'dart:async';

import 'package:shared_preferences/shared_preferences.dart';

import 'package:tmessage/src/models.dart';
import 'package:tmessage/src/data/mock.dart';

/// Local on-device store. Persists via `shared_preferences` — works on web
/// (localStorage), Windows, macOS, Linux and Android. A synchronous in-memory
/// cache fronts it; background writes go to the platform store.
class LocalDb {
  static const String _key = 'tmessage_db_v1';
  static const String _accountsKey = 'tmessage_accounts_v1';
  static const String _currentKey = 'tmessage_current_account';
  static const String _conversationsKey = 'tmessage_conversations_v1';
  static const String _clearedKey = 'tmessage_cleared_v1';

  /// Синхронный кэш значений; в фоне синхронизируется с хранилищем платформы.
  static final Map<String, String> _mem = <String, String>{};
  static SharedPreferences? _prefs;
  static bool _prefsReady = false;
  static bool _dirty = false;

  /// Инициализирует платформенное хранилище и считывает его в кэш.
  /// Вызывается один раз при старте (до первого сохранения).
  static Future<void> initPrefs() async {
    if (_prefsReady) return;
    try {
      _prefs = await SharedPreferences.getInstance();
      for (final key in _prefs!.getKeys()) {
        final v = _prefs!.get(key);
        if (v is String) _mem[key] = v as String;
      }
    } catch (_) {
      // хранилище недоступно — работаем в памяти
    }
    _prefsReady = true;
  }

  /// Применяет отложенные значения из кэша в хранилище (fire-and-forget).
  static void _commit() {
    final p = _prefs;
    if (p == null || !_dirty) return;
    _dirty = false;
    for (final e in _mem.entries) {
      p.setString(e.key, e.value);
    }
  }

  Account? account;
  List<Contact> contacts = <Contact>[];
  List<Chat> chats = <Chat>[];
  Map<String, List<Message>> messages = <String, List<Message>>{};

  LocalDb() {}

  /// Loads the store from localStorage, seeding demo data on first run.
  factory LocalDb.load() {
    final db = LocalDb();
    final current = _localGet(_currentKey);
    final raw = current == null || current.isEmpty ? _localGet(_key) : _accountRaw(current);
    if (raw == null || raw.isEmpty) {
      db._seed();
      db.save();
      return db;
    }
    try {
      final root = jsonDecode(raw);
      if (root is Map) {
        db._decode(root as Map);
      }
    } catch (_) {
      // corrupted store: fall back to demo data
      db._seed();
    }
    db._removeDemoChats();
    db._resetLegacyTestChatsOnce();
    return db;
  }

  void save() {
    if (account == null) {
      _localSet(_currentKey, '');
      return;
    }
    final accounts = _accounts();
    accounts[account!.phone] = jsonEncode(_toMap());
    _localSet(_accountsKey, jsonEncode(accounts));
    _localSet(_currentKey, account!.phone);
  }

  static LocalDb loadForAccount(String phone) {
    final db = LocalDb();
    final raw = _accountRaw(phone);
    if (raw == null || raw.isEmpty) {
      db._seed();
      return db;
    }
    try {
      final root = jsonDecode(raw);
      if (root is Map) db._decode(root);
    } catch (_) {
      db._seed();
    }
    db._removeDemoChats();
    return db;
  }

  static void clearCurrentAccount() => _localSet(_currentKey, '');

  static List<Account> registeredAccounts() {
    return _accounts().values.map((raw) {
      try {
        final value = jsonDecode(raw);
        if (value is Map) {
          final account = value['account'];
          if (account is Map) {
            return Account(
              id: (account['id'] as String?) ?? '',
              phone: (account['phone'] as String?) ?? '',
              name: (account['name'] as String?) ?? '',
              username: (account['username'] as String?) ?? '',
            );
          }
        }
      } catch (_) {}
      return null;
    }).whereType<Account>().toList();
  }

  static String _conversationId(String first, String second) {
    final phones = [first, second]..sort();
    return '${phones[0]}__${phones[1]}';
  }

  static List<Message> readConversation(String first, String second) {
    if (first.isEmpty || second.isEmpty) return <Message>[];
    final root = _decodeMap(_localGet(_conversationsKey));
    final raw = root[_conversationId(first, second)];
    if (raw is! List) return <Message>[];
    return raw.whereType<Map>().map(messageFromMap).toList();
  }

  /// Перезаписывает диалог целиком (для эволюции статусов доставки).
  static void writeConversation(String first, String second, List<Message> list) {
    if (first.isEmpty || second.isEmpty) return;
    final root = _decodeMap(_localGet(_conversationsKey));
    root[_conversationId(first, second)] = list.map(messageToMap).toList();
    _localSet(_conversationsKey, jsonEncode(root));
  }

  static void appendConversation(String first, String second, Message message) {
    if (first.isEmpty || second.isEmpty) return;
    final root = _decodeMap(_localGet(_conversationsKey));
    final id = _conversationId(first, second);
    final list = root[id] is List ? List.of(root[id] as List) : <dynamic>[];
    list.add(messageToMap(message));
    root[id] = list;
    _localSet(_conversationsKey, jsonEncode(root));
  }

  static Map<String, dynamic> _decodeMap(String? raw) {
    if (raw == null || raw.isEmpty) return <String, dynamic>{};
    try {
      final value = jsonDecode(raw);
      return value is Map
          ? value.map((key, value) => MapEntry(key.toString(), value))
          : <String, dynamic>{};
    } catch (_) {
      return <String, dynamic>{};
    }
  }

  /// Id сообщений, которые этот аккаунт удалил «только у себя».
  /// Нужны потому, что общий диалог shared — без маркеров старые
  /// сообщения воскресали бы при повторном открытии чата.
  static Set<String> readClearedIds(String accountPhone, String peerPhone) {
    if (accountPhone.isEmpty || peerPhone.isEmpty) return <String>{};
    final root = _decodeMap(_localGet(_clearedKey));
    final key = '${accountPhone}__${_conversationId(accountPhone, peerPhone)}';
    final raw = root[key];
    if (raw is! List) return <String>{};
    return raw.map((e) => e.toString()).toSet();
  }

  static void markConversationCleared(String accountPhone, String peerPhone) {
    if (accountPhone.isEmpty || peerPhone.isEmpty) return;
    final ids = readConversation(accountPhone, peerPhone).map((m) => m.id);
    final root = _decodeMap(_localGet(_clearedKey));
    final key = '${accountPhone}__${_conversationId(accountPhone, peerPhone)}';
    final current = readClearedIds(accountPhone, peerPhone);
    current.addAll(ids);
    root[key] = current.toList();
    _localSet(_clearedKey, jsonEncode(root));
  }

  static void clearClearedMarkers(String first, String second) {
    if (first.isEmpty || second.isEmpty) return;
    final root = _decodeMap(_localGet(_clearedKey));
    final convId = _conversationId(first, second);
    root.remove('${first}__$convId');
    root.remove('${second}__$convId');
    _localSet(_clearedKey, jsonEncode(root));
  }

  static Map<String, String> _accounts() {
    final decoded = _decodeMap(_localGet(_accountsKey));
    return decoded.map((key, value) => MapEntry(key, value.toString()));
  }

  static String? _accountRaw(String phone) => _accounts()[phone];

  static String? _localGet(String key) => _mem[key];

  static void _localSet(String key, String value) {
    _mem[key] = value;
    _dirty = true;
    _commit();
  }

  /// Публичные хелперы для мелких настроек (тема, оформление и т.п.).
  static String? getPref(String key) => _localGet(key);
  static void setPref(String key, String value) => _localSet(key, value);

  void _seed() {
    contacts = mockContacts();
    chats = <Chat>[];
    messages = <String, List<Message>>{};
  }

  void _removeDemoChats() {
    final demoIds = {'c1', 'c2', 'c3', 'c4', 'c5'};
    chats = chats.where((chat) => !demoIds.contains(chat.id)).toList();
    messages.removeWhere((chatId, _) => demoIds.contains(chatId));
  }

  void _resetLegacyTestChatsOnce() {
    if (getPref('tmessage_legacy_chats_reset_v1') == 'true') return;
    chats = <Chat>[];
    messages = <String, List<Message>>{};
    setPref('tmessage_legacy_chats_reset_v1', 'true');
    save();
  }

  Map<String, Object?> _toMap() {
    final acc = account;
    return {
    'account': acc == null
        ? null
        : {'id': acc.id, 'phone': acc.phone, 'name': acc.name, 'username': acc.username},
    'contacts': contacts.map(contactToMap).toList(),
    'chats': chats.map(chatToMap).toList(),
    'messages': messages
        .map((chatId, list) => MapEntry(chatId, list.map(messageToMap).toList())),
  };
  }

  void _decode(Map root) {
    final acc = root['account'];
    if (acc is Map) {
      final a = acc as Map;
      account = Account(
        id: (a['id'] as String?) ?? '',
        phone: (a['phone'] as String?) ?? '',
        name: (a['name'] as String?) ?? '',
        username: (a['username'] as String?) ?? '',
      );
    }
    final cs = root['contacts'];
    if (cs is List) {
      contacts = (cs as List).whereType<Map>().map((m) => contactFromMap(m as Map)).toList();
    }
    final ch = root['chats'];
    if (ch is List) {
      chats = (ch as List).whereType<Map>().map((m) => chatFromMap(m as Map)).toList();
    }
    final ms = root['messages'];
    if (ms is Map) {
      for (final e in (ms as Map).entries) {
        if (e.value is List) {
          messages[e.key] =
              (e.value as List).whereType<Map>().map((m) => messageFromMap(m as Map)).toList();
        }
      }
    }
  }
}