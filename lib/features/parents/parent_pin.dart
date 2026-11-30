import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';

enum PinResult { accepted, incorrect, locked }

Future<List<int>> _derivePin(({String pin, List<int> salt}) input) async {
  final kdf = Pbkdf2(
    macAlgorithm: Hmac.sha256(),
    iterations: 600000,
    bits: 256,
  );
  return (await kdf.deriveKeyFromPassword(
    password: input.pin,
    nonce: input.salt,
  )).extractBytes();
}

class ParentPin {
  ParentPin({FlutterSecureStorage? storage, DateTime Function()? now})
    : _storage =
          storage ??
          const FlutterSecureStorage(
            iOptions: IOSOptions(
              accessibility: KeychainAccessibility.unlocked_this_device,
            ),
          ),
      _now = now ?? DateTime.now;

  static const _key = 'khelkadam.parent-pin.v1';
  final FlutterSecureStorage _storage;
  final DateTime Function() _now;

  Future<Map<String, dynamic>?> _read() async {
    final raw = await _storage.read(key: _key);
    return raw == null ? null : jsonDecode(raw) as Map<String, dynamic>;
  }

  Future<bool> configured() async => await _read() != null;

  Future<List<int>> _derive(String pin, List<int> salt) =>
      compute(_derivePin, (pin: pin, salt: salt));

  Future<void> _write(Map<String, dynamic> value) =>
      _storage.write(key: _key, value: jsonEncode(value));

  Future<void> setPin(String pin) async {
    if (!RegExp(r'^\d{6}$').hasMatch(pin)) {
      throw ArgumentError('Expected six digits');
    }
    final random = Random.secure();
    final salt = List.generate(16, (_) => random.nextInt(256));
    await _write({
      'version': 1,
      'salt': base64Encode(salt),
      'verifier': base64Encode(await _derive(pin, salt)),
      'failedAttempts': 0,
      'lockedUntilMs': 0,
    });
  }

  Future<PinResult> verify(String pin) async {
    final record = await _read();
    if (record == null) return PinResult.incorrect;
    if (record['version'] != 1) {
      throw const FormatException('Unsupported PIN record');
    }
    final now = _now().millisecondsSinceEpoch;
    if (now < (record['lockedUntilMs'] as int)) return PinResult.locked;
    final actual = await _derive(pin, base64Decode(record['salt'] as String));
    final expected = base64Decode(record['verifier'] as String);
    if (expected.length != actual.length) {
      throw const FormatException('Invalid PIN verifier');
    }
    var difference = 0;
    for (var i = 0; i < expected.length; i++) {
      difference |= actual[i] ^ expected[i];
    }
    if (difference == 0) {
      await _write({...record, 'failedAttempts': 0, 'lockedUntilMs': 0});
      return PinResult.accepted;
    }
    final failures = (record['failedAttempts'] as int) + 1;
    await _write({
      ...record,
      'failedAttempts': failures >= 5 ? 0 : failures,
      'lockedUntilMs': failures >= 5
          ? _now().millisecondsSinceEpoch + 60000
          : 0,
    });
    return failures >= 5 ? PinResult.locked : PinResult.incorrect;
  }

  Future<void> remove() => _storage.delete(key: _key);
}
