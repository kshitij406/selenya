// Port of app/src/lib/backup.ts and the delete half of lib/partnerSharing.ts.
// Creating cloud backups and partner copies is not offered in this app.
import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/daily_log.dart';
import '../domain/setting_keys.dart';
import 'crypto.dart';
import 'health_store.dart';
import 'transfer.dart';

/// A relay problem, worded for the user. Never holds a code or response body.
class RelayException implements Exception {
  const RelayException(this.message);
  final String message;
  @override
  String toString() => message;
}

/// Client for the backup Worker in workers/backup, which stores opaque blobs.
class RelayClient {
  RelayClient(this._http, {this.timeout = const Duration(seconds: 20)});
  final http.Client _http;
  final Duration timeout;

  Future<http.Response> _send(String method, String endpoint, String id) async {
    final base = Uri.tryParse(endpoint.trim().replaceFirst(RegExp(r'/$'), ''));
    // Plain http only reaches this computer, for tests.
    final local = base?.host == 'localhost' && base!.isScheme('http');
    if (base == null ||
        base.host.isEmpty ||
        !base.isScheme('https') && !local) {
      throw const RelayException(
        'That backup address must start with https://.',
      );
    }
    try {
      final request = http.Request(method, Uri.parse('$base/v1/blob/$id'))
        ..followRedirects = false; // It could lead away from https.
      return await _http
          .send(request)
          .then(http.Response.fromStream)
          .timeout(timeout);
    } on Object {
      throw const RelayException(
        'Could not reach the backup server. Check your network connection.',
      );
    }
  }

  /// Downloads and merges a cloud backup. Returns the number of days in it.
  Future<int> restoreBackup(
    HealthStore store,
    String endpoint,
    String code, {
    ConfirmImport? confirm,
    ConfirmDeleted? confirmDeleted,
  }) async {
    final response = await _send('GET', endpoint, await backupBlobId(code));
    if (response.statusCode == 404) {
      throw const RelayException('No backup found for that recovery code.');
    }
    if (response.statusCode != 200) {
      throw RelayException('Restore failed (${response.statusCode})');
    }
    final JsonMap envelope;
    try {
      envelope = parseExportFile(utf8.decode(response.bodyBytes));
    } on FormatException {
      throw const RelayException('The backup server sent an unexpected reply.');
    }
    final count = await applyImport(
      store,
      await _decrypt(envelope, code),
      confirm: confirm,
      confirmDeleted: confirmDeleted,
    );
    await store.setSetting(SK.recoveryCode, normalizeRecoveryCode(code));
    await store.setSetting(SK.backupEndpoint, endpoint.trim());
    return count;
  }

  /// The original encrypts with the code as shown, dashes included, but
  /// decrypts with the dashes removed, so its own restore always fails. Try
  /// the shown form first, then the bare one.
  Future<Object?> _decrypt(JsonMap envelope, String code) async {
    final bare = normalizeRecoveryCode(code);
    final shown = RegExp('.{1,4}').allMatches(bare).map((m) => m[0]).join('-');
    for (final secret in {shown, bare}) {
      try {
        return await decryptJson(envelope, secret);
      } on DecryptionFailed {
        continue;
      }
    }
    throw const RelayException(
      'Could not decrypt — is the recovery code correct?',
    );
  }

  /// Deletes the copy made for a partner and forgets its code.
  Future<void> stopSharing(HealthStore store) async {
    final settings = await store.settings();
    final code = settings[SK.partnerShareCode] ?? '';
    if (code.isEmpty) return;
    await _deleteBlob(
      settings[SK.backupEndpoint] ?? '',
      await partnerBlobId(code),
    );
    await store.removeSetting(SK.partnerShareCode);
  }

  Future<void> _deleteBlob(String endpoint, String id) async {
    final response = await _send('DELETE', endpoint, id);
    if (response.statusCode != 200) {
      throw RelayException('Delete failed (${response.statusCode})');
    }
  }
}

enum RemoteCopy { backup, partner }

/// Deletes the user's copies on the relay, then everything on this device.
///
/// The original erased only the device. Remote copies go first because the
/// codes that address them are part of the local data. Local data is erased
/// even when a remote delete fails; the result lists the copies that may
/// still exist so the user can be told.
///
/// A code for viewing someone else's data is not used: that copy is not the
/// user's to delete.
Future<List<RemoteCopy>> eraseAllData(
  HealthStore store,
  RelayClient relay,
) async {
  final settings = await store.settings();
  final endpoint = settings[SK.backupEndpoint] ?? '';

  Future<RemoteCopy?> remove(
    RemoteCopy copy,
    String? code,
    Future<String> Function(String code) blobId,
  ) async {
    if (code == null || code.isEmpty) return null;
    try {
      await relay._deleteBlob(endpoint, await blobId(code));
      return null;
    } on RelayException {
      return copy;
    }
  }

  final failed = await Future.wait([
    remove(RemoteCopy.backup, settings[SK.recoveryCode], backupBlobId),
    remove(RemoteCopy.partner, settings[SK.partnerShareCode], partnerBlobId),
  ]);
  await store.eraseEverything();
  return failed.nonNulls.toList();
}
