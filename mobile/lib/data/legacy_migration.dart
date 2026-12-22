// Moves everything the original app saved in its WebView database into this
// app's database, once, on the first start after the update.
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:webcrypto/webcrypto.dart';

import '../domain/daily_log.dart';
import '../services/legacy_data.dart';
import '../services/secure_vault.dart';
import 'health_store.dart';

/// The data is still in the original's database, untouched. [cause] says what
/// went wrong and may name a type of error, never what was in a record.
class LegacyMigrationFailed implements Exception {
  const LegacyMigrationFailed(this.cause);
  final String cause;
  @override
  String toString() => 'LegacyMigrationFailed ($cause)';
}

/// Does nothing when it has already finished. Until then the app must not open
/// the database for anything else: this replaces its whole content, so it can
/// be repeated after a crash.
///
/// The original's data and key are only read. Throws [LegacyMigrationFailed].
Future<void> migrateLegacyData(
  HealthStore store,
  SecureVault vault,
  LegacyDataSource source, {
  Future<void> Function()? onStart,
}) async {
  if (await store.legacyOutcome() != null) return;
  if (!await source.exists()) return store.setLegacyOutcome('no-data');
  await onStart?.call();
  try {
    final old = await source.read();
    if (old == null) return await store.setLegacyOutcome('no-data');
    final records = await _decryptAll(old, vault);
    if (!await store.replaceAll(records)) return;
    _compare(records, await store.everything());
    await store.setLegacyOutcome('moved');
  } on LegacyMigrationFailed {
    rethrow;
  } on LegacyReadFailed catch (error) {
    throw LegacyMigrationFailed('read ${error.code}');
  } on Object catch (error) {
    // Only the type: the text of an error could quote a record.
    throw LegacyMigrationFailed('${error.runtimeType}');
  }
}

Future<Map<RecordKind, List<JsonMap>>> _decryptAll(
  LegacyDatabase old,
  SecureVault vault,
) async {
  final kinds = RecordKind.values.asNameMap();
  for (final MapEntry(key: table, value: count) in old.counts.entries) {
    if (old.tables[table]?.length != count) {
      throw const LegacyMigrationFailed('incomplete read');
    }
    if (count > 0 && !kinds.containsKey(table)) {
      throw const LegacyMigrationFailed('unknown table');
    }
  }

  AesGcmSecretKey? key;
  if (old.tables.values.flattened.any(_isEncrypted)) {
    final stored = await vault.read(SecureSecretKeys.dbEncryptionKey);
    if (stored == null) throw const LegacyMigrationFailed('key missing');
    key = await AesGcmSecretKey.importRawKey(base64.decode(stored));
  }
  return {
    for (final kind in RecordKind.values)
      kind: await Future.wait([
        for (final row in old.tables[kind.name] ?? const <JsonMap>[])
          _decrypt(kind, row, key),
      ]),
  };
}

bool _isEncrypted(JsonMap row) => row['__lunaraEnc'] == 1;

/// Port of `decryptRecord` in app/src/db/encryption.ts.
Future<JsonMap> _decrypt(
  RecordKind kind,
  JsonMap row,
  AesGcmSecretKey? key,
) async {
  // Saved by a version from before encryption.
  if (!_isEncrypted(row)) return row;
  final plain = await key!.decryptBytes(
    base64.decode(row['data']! as String),
    base64.decode(row['iv']! as String),
  );
  return {
    kind.keyField: row[kind.keyField],
    ...jsonDecode(utf8.decode(plain)) as JsonMap,
  };
}

void _compare(
  Map<RecordKind, List<JsonMap>> expected,
  Map<RecordKind, List<JsonMap>> saved,
) {
  const same = DeepCollectionEquality();
  for (final kind in RecordKind.values) {
    final before = expected[kind] ?? const [];
    final after = {for (final row in saved[kind]!) row[kind.keyField]: row};
    if (before.length != after.length ||
        !before.every((row) => same.equals(row, after[row[kind.keyField]]))) {
      throw LegacyMigrationFailed('check failed for ${kind.name}');
    }
  }
}
