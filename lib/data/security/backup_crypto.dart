import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:pointycastle/export.dart';

/// Optional password encryption for backups (BRD §11.2): AES-256-GCM with
/// a PBKDF2-HMAC-SHA256 derived key (120k iterations, random 16-byte salt,
/// random 12-byte nonce). pointycastle is one of the local-only runtime
/// dependencies documented in README/docs; none uses the network.
/// Passwords are never stored.
class BackupCrypto {
  BackupCrypto._();
  static const iterations = 120000;

  static Uint8List _random(int n) {
    final r = Random.secure();
    return Uint8List.fromList(List.generate(n, (_) => r.nextInt(256)));
  }

  static Uint8List deriveKey(
    String password,
    Uint8List salt, [
    int rounds = iterations,
  ]) {
    final derivator = PBKDF2KeyDerivator(HMac(SHA256Digest(), 64))
      ..init(Pbkdf2Parameters(salt, rounds, 32));
    return derivator.process(Uint8List.fromList(utf8.encode(password)));
  }

  static String encrypt(String plaintext, String password) {
    final salt = _random(16);
    final nonce = _random(12);
    final key = deriveKey(password, salt);
    final cipher = GCMBlockCipher(AESEngine())
      ..init(true, AEADParameters(KeyParameter(key), 128, nonce, Uint8List(0)));
    final out = cipher.process(Uint8List.fromList(utf8.encode(plaintext)));
    return jsonEncode({
      'midadEncryptedBackup': 1,
      'kdf': 'PBKDF2-HMAC-SHA256',
      'iterations': iterations,
      'cipher': 'AES-256-GCM',
      'salt': base64Encode(salt),
      'nonce': base64Encode(nonce),
      'data': base64Encode(out),
    });
  }

  static bool isEncrypted(String raw) {
    try {
      final j = jsonDecode(raw);
      return j is Map && j['midadEncryptedBackup'] == 1;
    } catch (_) {
      return false;
    }
  }

  /// Returns plaintext, or null on wrong password / tampered data
  /// (GCM authentication failure).
  static String? decrypt(String raw, String password) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      final salt = base64Decode(j['salt'] as String);
      final nonce = base64Decode(j['nonce'] as String);
      final data = base64Decode(j['data'] as String);
      final rounds = (j['iterations'] as num?)?.toInt() ?? iterations;
      final key = deriveKey(password, Uint8List.fromList(salt), rounds);
      final cipher = GCMBlockCipher(AESEngine())
        ..init(
          false,
          AEADParameters(
            KeyParameter(key),
            128,
            Uint8List.fromList(nonce),
            Uint8List(0),
          ),
        );
      return utf8.decode(cipher.process(Uint8List.fromList(data)));
    } catch (_) {
      return null;
    }
  }

  // ---- App-lock PIN hashing (salted PBKDF2, constant-time compare) ----
  static ({String hash, String salt}) hashPin(String pin) {
    final salt = _random(16);
    final key = deriveKey(pin, salt, 60000);
    return (hash: base64Encode(key), salt: base64Encode(salt));
  }

  static bool verifyPin(String pin, String hashB64, String saltB64) {
    if (hashB64.isEmpty || saltB64.isEmpty) return false;
    try {
      final expected = base64Decode(hashB64);
      final actual = deriveKey(
        pin,
        Uint8List.fromList(base64Decode(saltB64)),
        60000,
      );
      if (expected.length != actual.length) return false;
      var diff = 0;
      for (var i = 0; i < expected.length; i++) {
        diff |= expected[i] ^ actual[i];
      }
      return diff == 0;
    } catch (_) {
      return false;
    }
  }
}
