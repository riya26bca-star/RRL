import 'dart:convert';
import 'dart:math';

import 'package:cryptography/cryptography.dart';

class PasswordHash {
  const PasswordHash({
    required this.hash,
    required this.salt,
    required this.iterations,
  });

  final String hash;
  final String salt;
  final int iterations;
}

/// Derives password hashes with PBKDF2-HMAC-SHA-256 and a unique random salt.
class PasswordHasher {
  PasswordHasher({
    this.iterations = defaultIterations,
    Random? random,
  }) : _random = random ?? Random.secure() {
    if (iterations < 1 || iterations > maximumIterations) {
      throw ArgumentError.value(iterations, 'iterations', 'Out of range.');
    }
  }

  static const int defaultIterations = 600000;
  static const int maximumIterations = 2000000;
  static const int _saltLength = 16;
  static const int _hashLength = 32;
  static const String algorithmId = 'pbkdf2_hmac_sha256';

  final int iterations;
  final Random _random;

  Future<PasswordHash> hash(String password) async {
    final salt = List<int>.generate(
      _saltLength,
      (_) => _random.nextInt(256),
      growable: false,
    );
    final derived = await _derive(password, salt, iterations);
    return PasswordHash(
      hash: base64UrlEncode(derived),
      salt: base64UrlEncode(salt),
      iterations: iterations,
    );
  }

  Future<bool> verify({
    required String password,
    required String encodedHash,
    required String encodedSalt,
    required int iterations,
  }) async {
    if (iterations < 1 || iterations > maximumIterations) {
      throw const FormatException('Stored password hash settings are invalid.');
    }
    final expectedHash = base64Url.decode(encodedHash);
    final salt = base64Url.decode(encodedSalt);
    if (expectedHash.length != _hashLength || salt.length != _saltLength) {
      throw const FormatException('Stored password hash data is invalid.');
    }
    final actualHash = await _derive(password, salt, iterations);
    return _constantTimeEquals(expectedHash, actualHash);
  }

  Future<List<int>> _derive(String password, List<int> salt, int rounds) async {
    final algorithm = Pbkdf2(
      macAlgorithm: Hmac.sha256(),
      iterations: rounds,
      bits: _hashLength * 8,
    );
    final key = await algorithm.deriveKey(
      secretKey: SecretKey(utf8.encode(password)),
      nonce: salt,
    );
    return key.extractBytes();
  }

  bool _constantTimeEquals(List<int> first, List<int> second) {
    var difference = first.length ^ second.length;
    final length = first.length > second.length ? first.length : second.length;
    for (var index = 0; index < length; index++) {
      final firstByte = index < first.length ? first[index] : 0;
      final secondByte = index < second.length ? second[index] : 0;
      difference |= firstByte ^ secondByte;
    }
    return difference == 0;
  }
}
