import 'dart:async';

import 'package:socket_io_client/socket_io_client.dart' as io;

import 'package:tmessage/src/cloud/api_client.dart';

/// Realtime-слой TMessage: Socket.IO соединение с Node-сервером.
///
/// Все «живые» события идут через сокет (как в референсе telega):
/// отправка сообщений, статусы прочтения, «печатает», реакции,
/// онлайн-статусы, сигналинг звонков.
class TmSocket {
  TmSocket._();
  static final TmSocket instance = TmSocket._();

  io.Socket? _socket;
  bool _connecting = false;

  final StreamController<Map<String, dynamic>> _onEvent = StreamController<Map<String, dynamic>>.broadcast();
  final StreamController<bool> _onConnection = StreamController<bool>.broadcast();

  /// Любое событие от сервера: name + payload.
  Stream<Map<String, dynamic>> get eventStream => _onEvent.stream;
  /// true = подключено, false = потеряно.
  Stream<bool> get connectionStream => _onConnection.stream;

  bool get isConnected => _socket != null && _socket!.connected;

  Future<void> connect() async {
    if (!ApiClient.isAuthorized || _connecting || isConnected) return;
    _connecting = true;
    try {
      final socket = io.io(
        ApiClient.baseUrl,
        io.OptionBuilder()
            .setTransports(['websocket'])
            .setAuth({'token': ApiClient.token})
            .disableAutoConnect()
            .build(),
      );

      socket.onConnect((_) {
        _onConnection.add(true);
      });
      socket.onDisconnect((_) {
        _onConnection.add(false);
      });
      socket.onConnectError((err) {
        _onConnection.add(false);
      });
      socket.onAny((event, data) {
        _onEvent.add({'name': event, 'data': data});
      });

      socket.connect();
      _socket = socket;
    } finally {
      _connecting = false;
    }
  }

  void emit(String event, Map<String, dynamic> data) {
    _socket?.emit(event, data);
  }

  /// Отправить событие с одиночным строковым аргументом
  /// (сервер слушает `join_chat`/`leave_chat` именно так — голой строкой chatId).
  void emitRaw(String event, String value) {
    _socket?.emit(event, value);
  }

  /// Войти в комнату чата. Сервер сам добавляет все чаты при коннекте,
  /// но при создании нового чата / открытии чата нужен явный join,
  /// иначе realtime-события (`new_message` и т.п.) до клиента не дойдут.
  void joinChat(String chatId) => emitRaw('join_chat', chatId);

  void leaveChat(String chatId) => emitRaw('leave_chat', chatId);

  void disconnect() {
    _socket?.dispose();
    _socket = null;
    _onConnection.add(false);
  }
}
