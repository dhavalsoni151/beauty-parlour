import 'dart:convert';
import 'dart:math';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';

/// Stored PINs look like `pbkdf2$<rounds>$<salt>$<hash>`. The salt stops two
/// phones with the same PIN having the same hash, and the many rounds make
/// guessing slow. The rounds are stored so they can be raised later.
const _scheme = 'pbkdf2';
const _rounds = 30000;

Future<String> hashPin(String pin) async {
  final random = Random.secure();
  final salt = base64Encode(List.generate(16, (_) => random.nextInt(256)));
  return [_scheme, _rounds, salt, await _derive(pin, salt, _rounds)].join(r'$');
}

/// Also accepts PINs saved by older versions; see [isOldPinHash].
Future<bool> pinMatches(String pin, String stored) async {
  if (isOldPinHash(stored)) {
    return sha256.convert(utf8.encode(pin)).toString() == stored;
  }
  final parts = stored.split(r'$');
  if (parts.length != 4) return false;
  final rounds = int.tryParse(parts[1]);
  if (rounds == null || rounds < 1) return false;
  return await _derive(pin, parts[2], rounds) == parts[3];
}

/// Older versions stored a plain SHA-256 hash, without a salt.
bool isOldPinHash(String stored) => !stored.startsWith('$_scheme\$');

/// Runs in the background so the screen doesn't freeze.
Future<String> _derive(String pin, String salt, int rounds) =>
    compute(_pbkdf2, (pin, salt, rounds));

/// PBKDF2-HMAC-SHA256, first 32-byte block (RFC 8018).
String _pbkdf2((String, String, int) input) {
  final (pin, salt, rounds) = input;
  final hmac = Hmac(sha256, utf8.encode(pin));
  var block = hmac.convert([...base64Decode(salt), 0, 0, 0, 1]).bytes;
  final result = Uint8List.fromList(block);
  for (var i = 1; i < rounds; i++) {
    block = hmac.convert(block).bytes;
    for (var j = 0; j < result.length; j++) {
      result[j] ^= block[j];
    }
  }
  return base64Encode(result);
}

@visibleForTesting
String pbkdf2ForTest(String pin, String salt, int rounds) =>
    _pbkdf2((pin, salt, rounds));
