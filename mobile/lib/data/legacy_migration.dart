// Moves everything the original app saved in its WebView database into this
// app's database, once, on the first start after the update.
import 'dart:convert';

import 'package:collection/collection.dart';
import 'package:intl/intl.dart';
import 'package:webcrypto/webcrypto.dart';

import '../domain/daily_log.dart';
import '../domain/dates.dart';
import '../domain/setting_keys.dart';
import '../services/legacy_data.dart';
import '../services/secure_vault.dart';
import 'health_store.dart';

/// The data is still in the original's database, untouched. [cause] says what
/// went wrong and may name a type of error, never what was in a record.
class LegacyMigrationFailed implements Exception {
  const LegacyMigrationFailed(this.cause, {this.canLeaveOut = const []});
  final String cause;

  /// The unreadable records, when the user may go on without them.
  final List<UnreadableRecord> canLeaveOut;
  @override
  String toString() => 'LegacyMigrationFailed ($cause)';
}

/// A record that the key does not open. [id] is a date for some kinds, and null
/// when even that is damaged.
typedef UnreadableRecord = ({RecordKind kind, String? id});

/// Remembers, across starts, that records could not be read.
const _failedBefore = 'legacy-unreadable-seen';

/// Does nothing when it has already finished. Until then the app must not open
/// the database for anything else: this replaces its whole content, so it can
/// be repeated after a crash.
///
/// The original's data and key are only read. Throws [LegacyMigrationFailed].
///
/// Records that cannot be read stop it, unless they are all in [leaveOut],
/// which the user agreed to. It offers that from the second failure on, and
/// only when the key works and most records can be read.
Future<void> migrateLegacyData(
  HealthStore store,
  SecureVault vault,
  LegacyDataSource source, {
  Future<void> Function()? onStart,
  List<UnreadableRecord> leaveOut = const [],
}) async {
  if (await store.legacyOutcome() != null) return;
  if (!await source.exists()) return store.setLegacyOutcome('no-data');
  await onStart?.call();
  try {
    final old = await source.read();
    if (old == null) return await store.setLegacyOutcome('no-data');
    final (:records, :unreadable, :opened) = await _decryptAll(old, vault);
    if (unreadable.isNotEmpty) {
      if (!unreadable.every(leaveOut.contains)) {
        final second = await store.milestone(_failedBefore) != null;
        await store.setMilestone(_failedBefore, 'yes');
        throw LegacyMigrationFailed(
          '${unreadable.length} of ${opened + unreadable.length} records '
          'unreadable',
          canLeaveOut: second && opened > unreadable.length ? unreadable : [],
        );
      }
      _repairSettings(records[RecordKind.settings]!, unreadable);
    }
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

typedef _Decrypted = ({
  Map<RecordKind, List<JsonMap>> records,
  List<UnreadableRecord> unreadable,

  /// How many encrypted records the key opened.
  int opened,
});

Future<_Decrypted> _decryptAll(LegacyDatabase old, SecureVault vault) async {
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
  final unreadable = <UnreadableRecord>[];
  var opened = 0;
  Future<JsonMap?> open(RecordKind kind, JsonMap row) async {
    final id = row[kind.keyField];
    try {
      if (id is! String) throw const FormatException('no key');
      final record = await _decrypt(kind, row, key);
      if (_isEncrypted(row)) opened++;
      return record;
    } on Object {
      unreadable.add((kind: kind, id: id is String ? id : null));
      return null;
    }
  }

  final records = {
    for (final kind in RecordKind.values)
      kind: [
        ...(await Future.wait([
          for (final row in old.tables[kind.name] ?? const <JsonMap>[])
            open(kind, row),
        ])).nonNulls,
      ],
  };
  return (records: records, unreadable: unreadable, opened: opened);
}

/// Keeps the app usable without some of its settings, and lists what is
/// missing among them, encrypted like the rest.
void _repairSettings(
  List<JsonMap> settings,
  List<UnreadableRecord> unreadable,
) {
  bool lost(String key) =>
      unreadable.contains((kind: RecordKind.settings, id: key));
  // Half a PIN would lock the user out.
  if (lost(SK.pinHash) || lost(SK.pinSalt)) {
    settings.removeWhere((row) => _pinParts.contains(row['key']));
  }
  // It only ever held this. Without it, setup would replace the profile.
  if (lost(SK.onboarded)) settings.add({'key': SK.onboarded, 'value': '1'});
  settings.add({
    'key': SK.legacyUnreadable,
    'value': _encodeUnreadable(unreadable),
  });
}

const _pinParts = {SK.pinHash, SK.pinSalt};

String _encodeUnreadable(List<UnreadableRecord> records) => jsonEncode([
  for (final (:kind, :id) in records) {'kind': kind.name, 'id': id},
]);

/// The records that were left out when the data moved.
List<UnreadableRecord> leftBehind(Map<String, String> settings) => [
  for (final item in jsonDecode(settings[SK.legacyUnreadable] ?? '[]') as List)
    (
      kind: RecordKind.values.byName((item as Map)['kind'] as String),
      id: item['id'] as String?,
    ),
];

/// Tries the records that were left out again. What the user has saved since
/// then always wins: an old day only fills in what the new one lacks.
Future<({int recovered, int remaining})> retryLeftBehind(
  HealthStore store,
  SecureVault vault,
  LegacyDataSource source,
) async {
  final wanted = leftBehind(await store.settings());
  final old = await source.read();
  if (old == null) throw const LegacyMigrationFailed('old data gone');
  final (:records, :unreadable, opened: _) = await _decryptAll(old, vault);
  final found = <RecordKind, Map<String, JsonMap>>{
    for (final MapEntry(key: kind, value: rows) in records.entries)
      kind: {
        for (final row in rows)
          if (wanted.contains((kind: kind, id: row[kind.keyField])))
            row[kind.keyField]! as String: row,
      },
  };
  final settings = found[RecordKind.settings]!;
  // A PIN works only as a pair, and both parts must be the old ones.
  final pinStillLost = unreadable.any(
    (record) =>
        record.kind == RecordKind.settings && _pinParts.contains(record.id),
  );
  if (settings.keys.any(_pinParts.contains) && !pinStillLost) {
    for (final row in records[RecordKind.settings]!) {
      if (_pinParts.contains(row['key'])) settings['${row['key']}'] = row;
    }
  }
  final remaining = [
    for (final record in wanted)
      if (!(found[record.kind]?.containsKey(record.id) ?? false)) record,
  ];
  await store.transaction(() async {
    if (pinStillLost || await store.setting(SK.pinHash) != null) {
      settings.removeWhere((key, _) => _pinParts.contains(key));
    }
    final writes = <RecordKind, List<JsonMap>>{};
    for (final MapEntry(key: kind, value: rows) in found.entries) {
      writes[kind] = [
        for (final MapEntry(key: id, value: row) in rows.entries)
          ?_merged(kind, row, await store.record(kind, id)),
      ];
    }
    await store.putAll(writes);
    remaining.isEmpty
        ? await store.removeSetting(SK.legacyUnreadable)
        : await store.setSetting(
            SK.legacyUnreadable,
            _encodeUnreadable(remaining),
          );
  });
  return (
    recovered: wanted.length - remaining.length,
    remaining: remaining.length,
  );
}

/// What to save for an old record when [current] may exist. Null for nothing.
JsonMap? _merged(RecordKind kind, JsonMap old, JsonMap? current) =>
    switch (kind) {
      _ when current == null => old,
      RecordKind.dailyLogs => {...old, ...current},
      // Made up at the first start and never edited since.
      RecordKind.healthProfiles
          when current['createdAt'] == current['updatedAt'] =>
        old,
      _ => null,
    };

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

const _kindNames = {
  RecordKind.dailyLogs: ('daily entry', 'daily entries'),
  RecordKind.cycles: ('cycle', 'cycles'),
  RecordKind.settings: ('setting', 'settings'),
  RecordKind.contentBookmarks: ('saved article', 'saved articles'),
  RecordKind.healthProfiles: ('health profile', 'health profiles'),
  RecordKind.contraceptionRegimens: (
    'contraception entry',
    'contraception entries',
  ),
};

/// How many records there are, of what kind, and their dates when known.
String describeUnreadable(List<UnreadableRecord> records) {
  final parts = <String>[];
  for (final MapEntry(key: kind, value: (one, many)) in _kindNames.entries) {
    final ids = [
      for (final record in records)
        if (record.kind == kind) record.id,
    ];
    if (ids.isEmpty) continue;
    final dated = kind == RecordKind.dailyLogs || kind == RecordKind.cycles;
    final dates = [
      if (dated)
        for (final id in ids.nonNulls.sorted())
          _isDate(id) ? DateFormat.yMMMd().format(dateOf(id)) : 'unknown date',
      if (dated)
        for (final id in ids)
          if (id == null) 'unknown date',
    ];
    parts.add(
      '${ids.length} ${ids.length == 1 ? one : many}'
      '${dates.isEmpty ? '' : ' (${dates.join('; ')})'}',
    );
  }
  final count = records.length;
  return '$count old ${count == 1 ? 'record' : 'records'} could not be read: '
      '${parts.join(', ')}.';
}

bool _isDate(String text) => RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(text);
