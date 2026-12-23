// Port of app/src/crypto/vault.ts: AES-256-GCM with a PBKDF2-SHA256 key, for
// exports, cloud backups and the app PIN. The format is shared with files that
// already exist, so none of these values may change.
//
// package:webcrypto derives keys in its own isolate, so a 600,000-iteration
// derivation does not block the UI.
import 'dart:convert';
import 'dart:typed_data';

import 'package:webcrypto/webcrypto.dart';

const int _iterations = 600000;
const int _pinIterations = 200000;

/// Upper bound for a file's own iteration count, so a crafted file cannot hang
/// the app. Every real file uses 600,000.
const int _maxIterations = 10000000;

/// Wrong passphrase, or a damaged file.
class DecryptionFailed implements Exception {
  const DecryptionFailed();
  @override
  String toString() => 'Could not decrypt.';
}

Uint8List randomBytes(int length) {
  final bytes = Uint8List(length);
  fillRandomBytes(bytes);
  return bytes;
}

Future<Uint8List> _pbkdf2(String secret, List<int> salt, int iterations) async {
  final material = await Pbkdf2SecretKey.importRawKey(utf8.encode(secret));
  return material.deriveBits(256, Hash.sha256, salt, iterations);
}

/// Encrypts [payload] into the `{v, kdf, iter, salt, iv, data}` envelope.
Future<Map<String, Object?>> encryptJson(Object? payload, String secret) async {
  final salt = randomBytes(16);
  final iv = randomBytes(12);
  final key = await AesGcmSecretKey.importRawKey(
    await _pbkdf2(secret, salt, _iterations),
  );
  final data = await key.encryptBytes(utf8.encode(jsonEncode(payload)), iv);
  return {
    'v': 1,
    'kdf': 'PBKDF2-SHA256',
    'iter': _iterations,
    'salt': base64.encode(salt),
    'iv': base64.encode(iv),
    'data': base64.encode(data),
  };
}

/// Throws [DecryptionFailed] for a wrong secret, and [FormatException] when
/// [envelope] is not one of our files.
Future<Object?> decryptJson(
  Map<String, Object?> envelope,
  String secret,
) async {
  final iterations = envelope['iter'];
  final salt = envelope['salt'];
  final iv = envelope['iv'];
  final data = envelope['data'];
  if (iterations is! int ||
      iterations < 1 ||
      iterations > _maxIterations ||
      salt is! String ||
      iv is! String ||
      data is! String) {
    throw const FormatException('Not an encrypted export file');
  }
  final key = await AesGcmSecretKey.importRawKey(
    await _pbkdf2(secret, base64.decode(salt), iterations),
  );
  final Uint8List plain;
  try {
    plain = await key.decryptBytes(base64.decode(data), base64.decode(iv));
  } on OperationError {
    throw const DecryptionFailed();
  }
  return jsonDecode(utf8.decode(plain));
}

String normalizeRecoveryCode(String code) =>
    code.toUpperCase().replaceAll(RegExp('[^A-Z0-9]'), '');

Future<String> _blobId(String prefix, String code) async {
  final digest = await Hash.sha256.digestBytes(
    utf8.encode('$prefix${normalizeRecoveryCode(code)}'),
  );
  return [for (final byte in digest) byte.toRadixString(16).padLeft(2, '0')]
      .join()
      .substring(0, 40);
}

/// Opaque storage id for a cloud backup. The relay sees only this.
Future<String> backupBlobId(String code) => _blobId('lunara-blob-id:', code);

/// Storage id for a partner copy; a separate namespace on the same relay.
Future<String> partnerBlobId(String code) =>
    _blobId('lunara-partner-id:', code);

Future<String> hashPin(String pin, String saltBase64) async => base64.encode(
  await _pbkdf2(pin, base64.decode(saltBase64), _pinIterations),
);

String newSalt() => base64.encode(randomBytes(16));
