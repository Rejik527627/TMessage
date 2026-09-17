import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:http/http.dart' as http;

import 'package:tmessage/src/store.dart';

/// REST-клиент Node-сервера TMessage (server/, порт 4000).
///
/// Авторизация: телефон + OTP-код (как и раньше). Сервер выдаёт JWT (30 дней),
/// он хранится локально и отправляется в заголовке Authorization: Bearer.
class ApiClient {
  ApiClient._();

  /// Адрес сервера. На web/Windows — localhost; для Android-устройства
  /// меняем на IP компьютера в локальной сети (см. setBaseUrl).
  static String _baseUrl = 'http://127.0.0.1:4000';
  static String get baseUrl => _baseUrl;
  static void setBaseUrl(String url) => _baseUrl = url;

  /// В web подставляет хост текущей страницы (localhost или IP в локальной
  /// сети) вместо 127.0.0.1 — иначе при открытии с телефона по IP запросы
  /// уходили бы на сам телефон. Вызывается один раз при старте.
  static void adaptToWebHost() {
    if (!kIsWeb) return;
    try {
      final host = Uri.base.host;
      if (host.isNotEmpty && host != '127.0.0.1' && host != 'localhost') {
        _baseUrl = '${Uri.base.scheme}://$host:4000';
      }
    } catch (_) {}
  }

  static const _tokenKey = 'tmessage_jwt_v1';
  static String? _token;
  static String? get token => _token;
  static bool get isAuthorized => (_token ?? '').isNotEmpty;

  /// true, если последняя verifyOtp создала новый аккаунт
  /// (сервер возвращает isNew). Используется экраном входа.
  static bool lastIsNew = false;

  // ─── низкоуровневые помощники ────────────────────────────────────────

  static void _loadToken() {
    if (_token != null) return;
    try {
      _token = LocalDb.getPref(_tokenKey);
    } catch (_) {}
  }

  static Future<void> _saveToken(String? value) async {
    _token = (value == null || value.isEmpty) ? null : value;
    try {
      LocalDb.setPref(_tokenKey, _token ?? '');
    } catch (_) {}
  }

  static Map<String, String> _headers({bool json = true}) {
    _loadToken();
    final h = <String, String>{};
    if (json) h['Content-Type'] = 'application/json; charset=utf-8';
    if (_token != null && _token!.isNotEmpty) h['Authorization'] = 'Bearer $_token';
    return h;
  }

  static dynamic _decode(http.Response r) {
    dynamic body;
    try {
      body = jsonDecode(utf8.decode(r.bodyBytes));
    } catch (_) {
      body = null;
    }
    if (r.statusCode >= 400) {
      final msg = (body is Map && body['error'] is String)
          ? body['error'] as String
          : 'Ошибка сервера (${r.statusCode})';
      throw ApiError(msg, statusCode: r.statusCode);
    }
    return body;
  }

  static Future<dynamic> get(String path) async {
    final r = await http.get(Uri.parse('$_baseUrl$path'), headers: _headers());
    return _decode(r);
  }

  static Future<dynamic> post(String path, Map<String, dynamic> body) async {
    final r = await http.post(
      Uri.parse('$_baseUrl$path'),
      headers: _headers(),
      body: jsonEncode(body),
    );
    return _decode(r);
  }

  static Future<dynamic> put(String path, Map<String, dynamic> body) async {
    final r = await http.put(
      Uri.parse('$_baseUrl$path'),
      headers: _headers(),
      body: jsonEncode(body),
    );
    return _decode(r);
  }

  static Future<dynamic> delete(String path) async {
    final r = await http.delete(Uri.parse('$_baseUrl$path'), headers: _headers());
    return _decode(r);
  }

  // ─── Auth: телефон + OTP ─────────────────────────────────────────────

  /// Запросить код. В dev-режиме сервер вернёт devCode (показываем на экране).
  static Future<String?> sendOtp(String phone) async {
    final res = await post('/api/auth/otp/send', {'phone': phone});
    return (res is Map) ? (res['devCode'] as String?) : null;
  }

  /// Проверить код. При успехе сохраняет JWT и возвращает профиль.
  static Future<TmUser> verifyOtp(String phone, String code) async {
    final res = await post('/api/auth/otp/verify', {'phone': phone, 'code': code});
    if (res is! Map || res['token'] == null) {
      throw ApiError('Неверный код');
    }
    await _saveToken(res['token'] as String);
    lastIsNew = res['isNew'] == true;
    return TmUser.fromMap((res['user'] as Map).cast<String, dynamic>());
  }

  /// Текущий профиль по JWT. Бросает ApiError, если токен невалиден.
  static Future<TmUser> fetchMe() async {
    final res = await get('/api/auth/me');
    return TmUser.fromMap((res['user'] as Map).cast<String, dynamic>());
  }

  static Future<void> signOut() => _saveToken(null);

  // ─── Users ───────────────────────────────────────────────────────────

  /// Поиск пользователей (по телефону и имени, минимум 3 символа).
  static Future<List<TmUser>> searchUsers(String query) async {
    if (query.trim().length < 3) return <TmUser>[];
    final res = await get('/api/users/search?q=${Uri.encodeQueryComponent(query.trim())}');
    if (res is! List) return <TmUser>[];
    return res.map((u) => TmUser.fromMap((u as Map).cast<String, dynamic>())).toList();
  }

  static Future<TmUser> getUser(String id) async {
    final res = await get('/api/users/$id');
    return TmUser.fromMap((res as Map).cast<String, dynamic>());
  }

  static Future<TmUser> updateProfile({
    String? displayName,
    String? bio,
    String? birthday,
  }) async {
    final body = <String, dynamic>{};
    if (displayName != null) body['displayName'] = displayName;
    if (bio != null) body['bio'] = bio;
    if (birthday != null) body['birthday'] = birthday;
    final res = await put('/api/users/profile', body);
    return TmUser.fromMap((res as Map).cast<String, dynamic>());
  }

  /// Загрузка аватара (multipart). Возвращает обновлённый профиль.
  static Future<TmUser> uploadAvatar(Uint8List bytes, String filename) async {
    _loadToken();
    final req = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/users/avatar'))
      ..files.add(http.MultipartFile.fromBytes('avatar', bytes, filename: filename));
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    final streamed = await req.send();
    final r = await http.Response.fromStream(streamed);
    final res = _decode(r);
    return TmUser.fromMap((res as Map).cast<String, dynamic>());
  }

  /// Удалить аватар (DELETE /api/users/avatar).
  static Future<void> removeAvatar() => delete('/api/users/avatar');

  /// Загрузка файла для сообщения (до 50MB). Возвращает /uploads/... URL.
  static Future<UploadedFile> uploadFile(Uint8List bytes, String filename) async {
    _loadToken();
    final req = http.MultipartRequest('POST', Uri.parse('$_baseUrl/api/messages/upload'))
      ..files.add(http.MultipartFile.fromBytes('file', bytes, filename: filename));
    if (_token != null) req.headers['Authorization'] = 'Bearer $_token';
    final streamed = await req.send();
    final r = await http.Response.fromStream(streamed);
    final res = _decode(r);
    return UploadedFile(
      url: (res as Map)['url'] as String? ?? '',
      originalName: res['originalName'] as String? ?? filename,
      size: (res['size'] as num?)?.toInt() ?? bytes.length,
    );
  }

  /// Текущий пользователь (тот же ответ, что и [fetchMe]).
  static Future<TmUser?> me() async {
    try {
      return await fetchMe();
    } on ApiError {
      return null;
    }
  }

  /// Выход из аккаунта: удаляет JWT локально.
  static Future<void> clearToken() => _saveToken(null);

  // ─── Chats ───────────────────────────────────────────────────────────

  /// Все чаты текущего пользователя (с участниками и последними сообщениями).
  static Future<List<Map<String, dynamic>>> getChats() async {
    final res = await get('/api/chats');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((c) => (c as Map).cast<String, dynamic>()).toList();
  }

  /// Создать/найти личный чат с пользователем [otherUserId].
  static Future<String> createPersonalChat(String otherUserId) async {
    final res = await post('/api/chats/personal', {'userId': otherUserId});
    return (res as Map)['id'] as String? ?? '';
  }

  static Future<Map<String, dynamic>?> getChat(String chatId) async {
    final res = await get('/api/chats/$chatId');
    return (res is Map) ? res.cast<String, dynamic>() : null;
  }

  // ─── Messages ────────────────────────────────────────────────────────

  /// История сообщений чата.
  static Future<List<Map<String, dynamic>>> fetchMessages(String chatId) async {
    final res = await get('/api/messages/chat/$chatId?limit=200');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((m) => (m as Map).cast<String, dynamic>()).toList();
  }

  /// Редактирование текста сообщения.
  static Future<void> editMessage(String messageId, String content) =>
      put('/api/messages/$messageId', {'content': content}).then((_) {});

  /// Удаление сообщения.
  static Future<void> deleteMessage(String messageId) =>
      delete('/api/messages/$messageId').then((_) {});

  /// Закреплённый список медиа чата (`/api/messages/chat/:id/shared`).
  static Future<Map<String, dynamic>> sharedMedia(String chatId) async {
    final res = await get('/api/messages/chat/$chatId/shared');
    return (res is Map) ? res.cast<String, dynamic>() : <String, dynamic>{};
  }

  // ─── Chats: операции ────────────────────────────────────────────────

  /// Чат «Избранное» (создаётся автоматически).
  static Future<String> getFavoritesChat() async {
    final res = await post('/api/chats/favorites', <String, dynamic>{});
    return (res as Map)['id'] as String? ?? '';
  }

  /// Создать групповой чат.
  static Future<String> createGroupChat({
    required String name,
    required List<String> memberIds,
  }) async {
    final res = await post('/api/chats/group', {'name': name, 'memberIds': memberIds});
    return (res as Map)['id'] as String? ?? '';
  }

  /// Переименовать / сменить аватар чата.
  static Future<void> updateChat(String chatId, Map<String, dynamic> patch) =>
      put('/api/chats/$chatId', patch).then((_) {});

  /// Добавить участников в группу (тело: userIds[]).
  static Future<void> addChatMembers(String chatId, List<String> userIds) =>
      post('/api/chats/$chatId/members', {'userIds': userIds}).then((_) {});

  /// Удалить участника из группы.
  static Future<void> removeChatMember(String chatId, String userId) =>
      delete('/api/chats/$chatId/members/$userId').then((_) {});

  /// Очистить историю чата (для всех).
  static Future<void> clearChat(String chatId) =>
      post('/api/chats/$chatId/clear', <String, dynamic>{}).then((_) {});

  /// Удалить чат у себя.
  static Future<void> deleteChat(String chatId) =>
      delete('/api/chats/$chatId').then((_) {});

  /// Переключить закрепление чата (сервер делает toggle, тело не нужно).
  static Future<void> togglePinChat(String chatId) =>
      post('/api/chats/$chatId/pin', <String, dynamic>{}).then((_) {});

  // ─── Stories ─────────────────────────────────────────────────────────

  /// Истории всех пользователей (сгруппированные по автору).
  static Future<List<Map<String, dynamic>>> getStories() async {
    final res = await get('/api/stories');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((s) => (s as Map).cast<String, dynamic>()).toList();
  }

  /// Создать историю.
  static Future<void> createStory({
    required String type,
    String? mediaUrl,
    String? content,
    String? bgColor,
  }) =>
      post('/api/stories', <String, dynamic>{
        'type': type,
        if (mediaUrl != null) 'mediaUrl': mediaUrl,
        if (content != null) 'content': content,
        if (bgColor != null) 'bgColor': bgColor,
      }).then((_) {});

  /// Отметить историю просмотренной.
  static Future<void> viewStory(String storyId) =>
      post('/api/stories/$storyId/view', <String, dynamic>{}).then((_) {});

  /// Кто смотрел историю.
  static Future<List<Map<String, dynamic>>> storyViewers(String storyId) async {
    final res = await get('/api/stories/$storyId/viewers');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((v) => (v as Map).cast<String, dynamic>()).toList();
  }

  /// Удалить свою историю.
  static Future<void> deleteStory(String storyId) =>
      delete('/api/stories/$storyId').then((_) {});

  // ─── Friends ─────────────────────────────────────────────────────────

  static Future<List<Map<String, dynamic>>> getFriends() async {
    final res = await get('/api/friends');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((f) => (f as Map).cast<String, dynamic>()).toList();
  }

  static Future<List<Map<String, dynamic>>> getFriendRequests() async {
    final res = await get('/api/friends/requests');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((f) => (f as Map).cast<String, dynamic>()).toList();
  }

  static Future<List<Map<String, dynamic>>> getOutgoingRequests() async {
    final res = await get('/api/friends/outgoing');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((f) => (f as Map).cast<String, dynamic>()).toList();
  }

  static Future<Map<String, dynamic>> friendStatus(String userId) async {
    final res = await get('/api/friends/status/$userId');
    return (res is Map) ? res.cast<String, dynamic>() : <String, dynamic>{};
  }

  static Future<void> sendFriendRequest(String userId) =>
      post('/api/friends/request', {'userId': userId}).then((_) {});

  static Future<void> acceptFriend(String id) =>
      post('/api/friends/$id/accept', <String, dynamic>{}).then((_) {});

  static Future<void> declineFriend(String id) =>
      post('/api/friends/$id/decline', <String, dynamic>{}).then((_) {});

  static Future<void> removeFriend(String id) =>
      delete('/api/friends/$id').then((_) {});

  // ── Прочее ─────────────────────────────────────────────────────────

  /// Глобальный поиск по сообщениям.
  static Future<List<Map<String, dynamic>>> searchMessages(String query) async {
    final res = await get('/api/users/messages/search?q=${Uri.encodeComponent(query)}');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((m) => (m as Map).cast<String, dynamic>()).toList();
  }

  /// Настройки профиля (скрытие просмотров историй и т.п.).
  static Future<void> updateSettings(Map<String, dynamic> settings) =>
      put('/api/users/settings', settings).then((_) {});

  /// ICE-серверы (STUN/TURN) для WebRTC-звонков.
  static Future<List<Map<String, dynamic>>> iceServers() async {
    final res = await get('/api/ice-servers');
    if (res is! List) return <Map<String, dynamic>>[];
    return res.map((s) => (s as Map).cast<String, dynamic>()).toList();
  }
}

class ApiError implements Exception {
  final String message;
  final int? statusCode;
  ApiError(this.message, {this.statusCode});
  @override
  String toString() => message;
}

class UploadedFile {
  final String url;
  final String originalName;
  final int size;
  const UploadedFile({required this.url, required this.originalName, required this.size});
}

/// Профиль пользователя сервера.
class TmUser {
  final String id;
  final String phone;
  final String displayName;
  final String avatar;
  final String bio;
  final String birthday;
  final bool isOnline;
  final String lastSeen;

  const TmUser({
    required this.id,
    required this.phone,
    required this.displayName,
    this.avatar = '',
    this.bio = '',
    this.birthday = '',
    this.isOnline = false,
    this.lastSeen = '',
  });

  factory TmUser.fromMap(Map<String, dynamic> r) => TmUser(
        id: r['id'] as String? ?? '',
        phone: r['phone'] as String? ?? '',
        displayName: r['displayName'] as String? ?? 'Пользователь',
        avatar: r['avatar'] as String? ?? '',
        bio: r['bio'] as String? ?? '',
        birthday: r['birthday'] as String? ?? '',
        isOnline: r['isOnline'] == true,
        lastSeen: r['lastSeen'] as String? ?? '',
      );
}
