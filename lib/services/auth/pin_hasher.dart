import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';

/// Offline-safe PIN hashing (salted SHA-256). Never store plaintext PINs.
abstract final class PinHasher {
  static final _random = Random.secure();

  static String newSalt({int bytes = 16}) {
    final data = List<int>.generate(bytes, (_) => _random.nextInt(256));
    return base64UrlEncode(data);
  }

  static String newToken({int bytes = 24}) {
    final data = List<int>.generate(bytes, (_) => _random.nextInt(256));
    return base64UrlEncode(data);
  }

  static String hashPin(String pin, String salt) {
    final normalized = pin.trim();
    final bytes = utf8.encode('$salt:$normalized');
    return sha256.convert(bytes).toString();
  }

  static bool verifyPin({
    required String pin,
    required String salt,
    required String expectedHash,
  }) {
    final actual = hashPin(pin, salt);
    return _constantTimeEquals(actual, expectedHash);
  }

  static String hashToken(String token) {
    return sha256.convert(utf8.encode(token)).toString();
  }

  static bool _constantTimeEquals(String a, String b) {
    if (a.length != b.length) return false;
    var result = 0;
    for (var i = 0; i < a.length; i++) {
      result |= a.codeUnitAt(i) ^ b.codeUnitAt(i);
    }
    return result == 0;
  }
}
