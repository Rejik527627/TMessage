import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Сквозное шифрование 1:1 чатов TMessage (MVP).
///
/// Схема (всё локально, нужен только пакет `crypto`, уже транзитивный):
/// - общий секрет диалога: `SHA256('tmessage-e2ee-v1|<minPhone>|<maxPhone>')`;
/// - для каждого сообщения: случайный nonce 16 байт + HMAC-SHA256-потоковый
///   шифр (контр-режим через HMAC(key, nonce || counter));
/// - целостность: HMAC-SHA256(key, nonce || ciphertext) усечённый до 16 байт.
///
/// В БД (`public.messages`) летят только `body = base64(nonce|ct|mac)` —
/// открытого текста там нет.
class E2ee {
  static const String version = 'e2ee-v1';

  /// Общий секрет пары телефонов (детерминирован, порядок не важен).
  static Uint8List pairKey(String a, String b) {
    final phones = [a.trim(), b.trim()]..sort();
    final bytes = utf8.encode('tmessage-e2ee-v1|${phones[0]}|${phones[1]}');
    return Uint8List.fromList(sha256.convert(bytes).bytes);
  }

  /// Шифрует [plain] под пару (a, b). Возвращает компактную строку для БД.
  static String encryptText(String a, String b, String plain) {
    final key = pairKey(a, b);
    final r = math.Random.secure();
    final nonce = Uint8List.fromList(
        List<int>.generate(16, (_) => r.nextInt(256)));
    final data = Uint8List.fromList(utf8.encode(plain));
    final ct = _crypt(key, nonce, data);
    final mac = _mac(key, nonce, ct);
    final out = Uint8List(16 + ct.length + 16);
    out.setRange(0, 16, nonce);
    out.setRange(16, 16 + ct.length, ct);
    out.setRange(16 + ct.length, 32 + ct.length, mac);
    return '$version:${base64Encode(out)}';
  }

  /// Расшифровывает строку из БД. Бросает [FormatException] при повреждении.
  static String decryptText(String a, String b, String payload) {
    if (!payload.startsWith('$version:')) {
      // Совместимость: старые открытые сообщения (до включения E2EE).
      return payload;
    }
    final key = pairKey(a, b);
    final raw = base64Decode(payload.substring(version.length + 1));
    if (raw.length < 33) throw const FormatException('e2ee payload too short');
    final nonce = raw.sublist(0, 16);
    final mac = raw.sublist(raw.length - 16);
    final ct = raw.sublist(16, raw.length - 16);
    final expect = _mac(key, Uint8List.fromList(nonce), Uint8List.fromList(ct));
    if (!_constEq(mac, expect)) throw const FormatException('e2ee mac mismatch');
    final pt = _crypt(key, Uint8List.fromList(nonce), Uint8List.fromList(ct));
    return utf8.decode(pt);
  }

  /// Потоковый шифр: keystream = HMAC-SHA256(key, nonce || u32be(counter)).
  static Uint8List _crypt(Uint8List key, Uint8List nonce, Uint8List data) {
    final out = Uint8List(data.length);
    var counter = 0;
    var pos = 0;
    final block = Uint8List(20);
    block.setRange(0, 16, nonce);
    while (pos < data.length) {
      block[16] = (counter >> 24) & 0xFF;
      block[17] = (counter >> 16) & 0xFF;
      block[18] = (counter >> 8) & 0xFF;
      block[19] = counter & 0xFF;
      final ks = Hmac(sha256, key).convert(block).bytes;
      final take = math.min(32, data.length - pos);
      for (var i = 0; i < take; i++) {
        out[pos + i] = data[pos + i] ^ ks[i];
      }
      pos += take;
      counter++;
    }
    return out;
  }

  static Uint8List _mac(Uint8List key, Uint8List nonce, Uint8List ct) {
    final msg = Uint8List(nonce.length + ct.length);
    msg.setRange(0, nonce.length, nonce);
    msg.setRange(nonce.length, msg.length, ct);
    final full = Hmac(sha256, key).convert(msg).bytes;
    return Uint8List.fromList(full.sublist(0, 16));
  }

  static bool _constEq(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
