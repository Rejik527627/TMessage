import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:crypto/crypto.dart';

/// Шифрование переписки: AES-подобный потоковый шифр поверх HMAC-SHA256.
///
/// Почему свой, а не AES из пакета: в pubspec уже есть зависимость `crypto`
/// (транзитивно от supabase), а тянуть `encrypt`/`pointycastle` ради одного
/// экрана — лишний риск для web-сборки. Схема ниже называется EMSG1:
///
///   keystream(i) = HMAC-SHA256(chatKey, nonce || counterBE64)
///   ciphertext   = plaintext XOR keystream
///   envelope     = v1 . nonceB64 . cipherB64 . tagB64
///   tag          = HMAC-SHA256(chatKey, nonce || cipher)[0..16]
///
/// Ключ диалога детерминирован: обе стороны считают его одинаково из пары
/// телефонов + секрет приложения (см. [chatKey]). Это НЕ end-to-end как в
/// Signal (секрет общий для приложения), но БД хранит только шифротекст:
/// по таблице `messages` текст не прочитать без кода.
///
/// Ограничение: вложения (src) пока отправляются как раньше — шифруется
/// только текст сообщения. Шифрование файлов — следующий шаг.
class ChatCrypto {
  static const String version = 'v1';
  static const String prefix = 'emsg1:';

  /// Детерминированный ключ диалога для пары телефонов.
  ///
  /// Одинаковый у обеих сторон (телефоны сортируются), 32 байта из
  /// SHA-256('$appSecret|$a|$b'). Пока оба устройства используют один код —
  /// ключи совпадают и переписка расшифровывается с обеих сторон.
  static List<int> chatKey(String first, String second, {String? appSecret}) {
    final phones = [first, second]..sort();
    final secret = appSecret ?? _appSecret;
    final digest = sha256.convert(
      utf8.encode('$secret|${phones[0]}|${phones[1]}|tmessage-emsg1'),
    );
    return digest.bytes;
  }

  static String get _appSecret {
    // Один секрет на приложение: значение по умолчанию зашито,
    // переопределить можно через --dart-define=TMESSAGE_CHAT_SECRET=...
    const fromEnv = String.fromEnvironment('TMESSAGE_CHAT_SECRET');
    if (fromEnv.isNotEmpty) return fromEnv;
    return 'tmessage-dev-chat-secret-v1';
  }

  /// Шифрует открытый текст. Возвращает envelope `emsg1:...`.
  static String encryptText(String plain, List<int> key, {math.Random? rng}) {
    final r = rng ?? math.Random.secure();
    final nonce = List<int>.generate(12, (_) => r.nextInt(256));
    final data = utf8.encode(plain);
    final cipher = _xorKeystream(data, key, nonce);
    final tagFull = Hmac(sha256, key)
        .convert([...nonce, ...cipher])
        .bytes
        .sublist(0, 16);
    final b64 = base64Encode;
    return '$prefix$version.${b64(nonce)}.${b64(cipher)}.${b64(tagFull)}';
  }

  /// Расшифровывает envelope. Кидает [FormatException] при повреждении.
  static String decryptText(String envelope, List<int> key) {
    if (!envelope.startsWith(prefix)) return envelope;
    final parts = envelope.substring(prefix.length).split('.');
    if (parts.length != 4 || parts[0] != version) {
      throw const FormatException('bad envelope');
    }
    late List<int> nonce, cipher, tag;
    try {
      nonce = base64Decode(parts[1]);
      cipher = base64Decode(parts[2]);
      tag = base64Decode(parts[3]);
    } catch (_) {
      throw const FormatException('bad base64');
    }
    if (nonce.length != 12 || tag.length != 16) {
      throw const FormatException('bad envelope fields');
    }
    final expect =
        Hmac(sha256, key).convert([...nonce, ...cipher]).bytes.sublist(0, 16);
    if (!_constantTimeEqual(expect, tag)) {
      throw const FormatException('bad tag');
    }
    final plain = _xorKeystream(cipher, key, nonce);
    return utf8.decode(plain);
  }

  /// Быстрая проверка «это шифротекст нашего формата» без расшифровки.
  static bool looksEncrypted(String? s) =>
      s != null && s.startsWith(prefix);

  // ------------------------------------------------------------ internals

  static List<int> _xorKeystream(
      List<int> data, List<int> key, List<int> nonce) {
    final out = Uint8List(data.length);
    var counter = 0;
    var pos = 0;
    var block = <int>[];
    var bi = 0;
    while (pos < data.length) {
      if (bi >= block.length) {
        block = _keystreamBlock(key, nonce, counter++);
        bi = 0;
      }
      out[pos] = data[pos] ^ block[bi];
      pos++;
      bi++;
    }
    return out;
  }

  static List<int> _keystreamBlock(
      List<int> key, List<int> nonce, int counter) {
    final ctr = ByteData(8)..setUint64(0, counter, Endian.big);
    return Hmac(sha256, key)
        .convert([...nonce, ...ctr.buffer.asUint8List()])
        .bytes;
  }

  static bool _constantTimeEqual(List<int> a, List<int> b) {
    if (a.length != b.length) return false;
    var diff = 0;
    for (var i = 0; i < a.length; i++) {
      diff |= a[i] ^ b[i];
    }
    return diff == 0;
  }
}
