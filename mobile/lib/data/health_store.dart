// Port of app/src/db/encryption.ts and the storage half of db/schema.ts.
import 'dart:convert';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';
import 'package:webcrypto/webcrypto.dart';

import '../domain/contraception.dart';
import '../domain/daily_log.dart';
import '../domain/engine/cycle.dart' show ISODate;
import '../domain/health_import.dart';
import '../domain/health_profile.dart';
import '../domain/js_text.dart';
import '../domain/setting_keys.dart';
import '../services/secure_vault.dart';
import 'crypto.dart';
import 'database.dart';

/// Kinds of stored record, each with the field that is its primary key.
enum RecordKind {
  dailyLogs('date'),
  settings('key'),
  contentBookmarks('slug'),
  healthProfiles('id'),
  contraceptionRegimens('id'),

  /// Defined by the original app, which never wrote to it. Kept so that moving
  /// its data over leaves nothing behind.
  cycles('startDate'),

  /// What was here before an import. Not in the original, and in no export.
  importCopies('id');

  const RecordKind(this.keyField);
  final String keyField;
}

/// The vault has no key, yet encrypted records exist. Creating a new key would
/// make them unreadable for good, so the app must stop instead.
class DatabaseKeyMissing implements Exception {
  const DatabaseKeyMissing();
  @override
  String toString() => 'The key for your saved data is missing on this device.';
}

/// Encrypted storage for everything the user records. Each record is sealed
/// with AES-256-GCM under a random key that only the device vault holds.
class HealthStore {
  HealthStore(this._db, this._vault);
  final AppDatabase _db;
  final SecureVault _vault;
  Future<AesGcmSecretKey>? _pendingKey;

  /// Goes up when everything is deleted. A record sealed before that must not
  /// be written after it, because its key is gone.
  int _erasures = 0;

  static String _now() => jsIsoString(DateTime.now());

  Future<AesGcmSecretKey> _key() =>
      _pendingKey ??= _loadOrCreateKey().onError<Object>((error, stack) {
        _pendingKey = null; // let a later attempt try again
        return Future.error(error, stack);
      });

  Future<AesGcmSecretKey> _loadOrCreateKey() async {
    final stored = await _vault.read(SecureSecretKeys.dbEncryptionKey);
    if (stored != null) {
      return AesGcmSecretKey.importRawKey(base64.decode(stored));
    }
    final existing = await (_db.select(
      _db.encryptedRecords,
    )..limit(1)).getSingleOrNull();
    if (existing != null) throw const DatabaseKeyMissing();
    final fresh = randomBytes(32);
    await _vault.write(SecureSecretKeys.dbEncryptionKey, base64.encode(fresh));
    return AesGcmSecretKey.importRawKey(fresh);
  }

  /// Ties the ciphertext to its row, so rows cannot be swapped unnoticed.
  static List<int> _rowTag(String kind, String id) => utf8.encode('$kind/$id');

  Future<EncryptedRow> _seal(RecordKind kind, JsonMap record) async {
    final key = await _key();
    final id = record[kind.keyField] as String;
    final iv = randomBytes(12);
    return EncryptedRow(
      kind: kind.name,
      id: id,
      iv: iv,
      data: await key.encryptBytes(
        utf8.encode(jsonEncode(record)),
        iv,
        additionalData: _rowTag(kind.name, id),
      ),
    );
  }

  Future<JsonMap> _open(EncryptedRow row) async {
    final key = await _key();
    final plain = await key.decryptBytes(
      row.data,
      row.iv,
      additionalData: _rowTag(row.kind, row.id),
    );
    return (jsonDecode(utf8.decode(plain)) as Map).cast<String, Object?>();
  }

  Selectable<EncryptedRow> _rows(RecordKind kind) =>
      _db.select(_db.encryptedRecords)
        ..where((row) => row.kind.equals(kind.name))
        ..orderBy([(row) => OrderingTerm(expression: row.id)]);

  Future<List<JsonMap>> _all(RecordKind kind) async =>
      Future.wait((await _rows(kind).get()).map(_open));

  Stream<List<JsonMap>> _watchAll(RecordKind kind) =>
      _rows(kind).watch().asyncMap((rows) => Future.wait(rows.map(_open)));

  Future<JsonMap?> _get(RecordKind kind, String id) async {
    final row =
        await (_db.select(_db.encryptedRecords)
              ..where((row) => row.kind.equals(kind.name) & row.id.equals(id)))
            .getSingleOrNull();
    return row == null ? null : _open(row);
  }

  Future<void> _delete(RecordKind kind, String id) => (_db.delete(
    _db.encryptedRecords,
  )..where((row) => row.kind.equals(kind.name) & row.id.equals(id))).go();

  Future<List<EncryptedRow>> _sealAll(Map<RecordKind, List<JsonMap>> records) =>
      Future.wait([
        for (final MapEntry(key: kind, value: items) in records.entries)
          for (final item in items) _seal(kind, item),
      ]);

  /// Writes every record or none of them.
  Future<void> putAll(Map<RecordKind, List<JsonMap>> records) async {
    final erasures = _erasures;
    final rows = await _sealAll(records);
    if (erasures != _erasures) throw StateError('Deleted while saving');
    await _db.batch(
      (batch) => batch.insertAllOnConflictUpdate(_db.encryptedRecords, rows),
    );
  }

  Future<void> _put(RecordKind kind, JsonMap record) => putAll({
    kind: [record],
  });

  Future<T> transaction<T>(Future<T> Function() action) =>
      _db.transaction(action);

  // Moving the original app's data over. See legacy_migration.dart.

  static const _legacyMilestone = 'legacy-web-data';

  /// How moving the original's data ended, or null if that is still to do.
  Future<String?> legacyOutcome() => milestone(_legacyMilestone);

  Future<void> setLegacyOutcome(String outcome) =>
      setMilestone(_legacyMilestone, outcome);

  static const _updateNotice = 'update-notice';

  /// Whether to say what is different from the original app.
  Future<bool> updateNoticeDue() async =>
      await legacyOutcome() == 'moved' &&
      await milestone(_updateNotice) == null;

  Future<void> updateNoticeDone() => setMilestone(_updateNotice, 'done');

  /// Something this installation has done once. Never holds health data.
  Future<String?> milestone(String name) async => (await (_db.select(
    _db.milestones,
  )..where((row) => row.name.equals(name))).getSingleOrNull())?.outcome;

  Future<void> setMilestone(String name, String outcome) => _db
      .into(_db.milestones)
      .insertOnConflictUpdate(Milestone(name: name, outcome: outcome));

  Future<JsonMap?> record(RecordKind kind, String id) => _get(kind, id);

  /// Makes [records] the only content of the database, or changes nothing. Does
  /// nothing if another start of the app has finished the move, because the
  /// user may have added to it since. Returns whether it wrote.
  Future<bool> replaceAll(Map<RecordKind, List<JsonMap>> records) async {
    // Sealed first: the transaction then only writes.
    final rows = await _sealAll(records);
    return _db.transaction(() async {
      if (await legacyOutcome() != null) return false;
      await _db.delete(_db.encryptedRecords).go();
      await _db.batch((batch) => batch.insertAll(_db.encryptedRecords, rows));
      return true;
    });
  }

  /// Every record, read back from the database and decrypted.
  Future<Map<RecordKind, List<JsonMap>>> everything() async => {
    for (final kind in RecordKind.values) kind: await _all(kind),
  };

  /// Deletes every record, then every secret including the database key.
  Future<void> eraseEverything() async {
    await _db.delete(_db.encryptedRecords).go();
    await _vault.clear();
    _erasures++;
    _pendingKey = null;
    // Anything saved in the meantime, which nothing can open any more.
    await _db.delete(_db.encryptedRecords).go();
  }

  Future<void> close() => _db.close();

  // Daily logs, ordered by date.

  Future<List<DailyLog>> dailyLogs() async => [
    for (final json in await _all(RecordKind.dailyLogs)) DailyLog(json),
  ];

  Stream<List<DailyLog>> watchDailyLogs() =>
      _watchAll(RecordKind.dailyLogs)
          .map((items) => [for (final json in items) DailyLog(json)]);

  Future<DailyLog?> dailyLog(String date) async {
    final json = await _get(RecordKind.dailyLogs, date);
    return json == null ? null : DailyLog(json);
  }

  Future<void> putDailyLog(DailyLog log) =>
      _put(RecordKind.dailyLogs, log.json);

  Future<void> deleteDailyLog(String date) =>
      _delete(RecordKind.dailyLogs, date);

  /// Saves what the person entered for a day, and when, if it changed anything.
  Future<void> saveEditedDay(DailyLog log) => transaction(() async {
    final stored = await dailyLog(log.date);
    final same =
        stored != null &&
        sameEntries(normalizeDailyLog(stored), normalizeDailyLog(log));
    await putDailyLog(
      log.copyWith({'updatedAt': same ? stored.updatedAt : _now()}),
    );
    await forgetDeletedDays([log.date]);
  });

  /// Deletes a day that the person emptied, and remembers its date.
  Future<void> deleteEditedDay(ISODate date) => transaction(() async {
    if (await dailyLog(date) == null) return;
    await deleteDailyLog(date);
    await setDeletedDays({...await deletedDays(), date});
  });

  /// Days that the person deleted and that did not come back since.
  Future<Set<ISODate>> deletedDays() async =>
      switch (await setting(SK.deletedDays)) {
        final text? => {...(jsonDecode(text) as List).cast<String>()},
        null => {},
      };

  Future<void> forgetDeletedDays(Iterable<ISODate> dates) async {
    final deleted = await deletedDays();
    final left = deleted.difference(dates.toSet());
    if (left.length < deleted.length) await setDeletedDays(left);
  }

  Future<void> setDeletedDays(Set<ISODate> dates) => dates.isEmpty
      ? removeSetting(SK.deletedDays)
      : setSetting(SK.deletedDays, jsonEncode([...dates]..sort()));

  /// Copies health-store samples into the logs. See [importHealthSamples].
  Future<HealthImportResult> applyHealthSamples(
    List<HealthSample> samples,
    String provider, {
    String? importedAt,
  }) => transaction(() async {
    final result = importHealthSamples(
      samples: samples,
      stored: {for (final log in await dailyLogs()) log.date: log},
      provider: provider,
      importedAt: importedAt ?? _now(),
      deletedDays: await deletedDays(),
    );
    await _putLogs(result.changedLogs);
    return result;
  });

  Future<({int daysChanged, int fieldsCleared})> clearHealthImports([
    String? provider,
  ]) => transaction(() async {
    final result = removeHealthImports(await dailyLogs(), provider);
    await _putLogs(result.changedLogs);
    return (
      daysChanged: result.changedLogs.length,
      fieldsCleared: result.fieldsCleared,
    );
  });

  Future<void> _putLogs(List<DailyLog> logs) => putAll({
    RecordKind.dailyLogs: [for (final log in logs) log.json],
  });

  // Settings.

  Future<Map<String, String>> settings() async =>
      _settingsMap(await _all(RecordKind.settings));

  Stream<Map<String, String>> watchSettings() =>
      _watchAll(RecordKind.settings).map(_settingsMap);

  /// The original could store a setting without a value. It counts as not set.
  static Map<String, String> _settingsMap(List<JsonMap> items) => {
    for (final item in items)
      if (item['value'] case final String value) item['key'] as String: value,
  };

  Future<String?> setting(String key) async =>
      (await _get(RecordKind.settings, key))?['value'] as String?;

  Future<void> setSetting(String key, String value) =>
      _put(RecordKind.settings, {'key': key, 'value': value});

  Future<void> removeSetting(String key) => _delete(RecordKind.settings, key);

  // Article bookmarks: slug and savedAt.

  Future<List<JsonMap>> bookmarks() => _all(RecordKind.contentBookmarks);

  Stream<List<JsonMap>> watchBookmarks() =>
      _watchAll(RecordKind.contentBookmarks);

  Future<void> addBookmark(String slug) =>
      _put(RecordKind.contentBookmarks, {'slug': slug, 'savedAt': _now()});

  Future<void> removeBookmark(String slug) =>
      _delete(RecordKind.contentBookmarks, slug);

  // Health profile.

  Future<HealthProfile?> _storedProfile() async {
    final json = await _get(RecordKind.healthProfiles, 'primary');
    return json == null
        ? null
        : normalizeHealthProfile(json, json['updatedAt'] as String? ?? _now());
  }

  /// The saved profile, or one derived from older settings. Never writes.
  Future<HealthProfile> healthProfile() async =>
      await _storedProfile() ??
      healthProfileFromLegacySettings(await settings(), _now());

  Stream<HealthProfile> watchHealthProfile() =>
      _watchAll(RecordKind.healthProfiles).asyncMap((_) => healthProfile());

  /// Saves the derived profile once, at startup.
  Future<HealthProfile> ensureHealthProfile() async {
    final stored = await _storedProfile();
    if (stored != null) return stored;
    final profile = await healthProfile();
    await _put(RecordKind.healthProfiles, profile.json);
    return profile;
  }

  /// The profile that [putHealthProfile] would save for [patch].
  Future<HealthProfile> mergedHealthProfile(JsonMap patch) async =>
      mergeHealthProfile(await _storedProfile(), patch, _now());

  Future<HealthProfile> putHealthProfile(JsonMap patch) =>
      transaction(() async {
        final profile = await mergedHealthProfile(patch);
        await _put(RecordKind.healthProfiles, profile.json);
        return profile;
      });

  // Copies from before an import, the newest last.

  Future<List<JsonMap>> importCopies() => _all(RecordKind.importCopies);

  Stream<List<JsonMap>> watchImportCopies() =>
      _watchAll(RecordKind.importCopies);

  Future<void> deleteImportCopy(String id) =>
      _delete(RecordKind.importCopies, id);

  /// Deletes every record of [kind]. Only for putting a saved copy back.
  Future<void> clearKind(RecordKind kind) => (_db.delete(
    _db.encryptedRecords,
  )..where((row) => row.kind.equals(kind.name))).go();

  // Contraception history.

  Future<List<ContraceptionRegimen>> contraceptionRegimens() async =>
      _regimens(await _all(RecordKind.contraceptionRegimens));

  Stream<List<ContraceptionRegimen>> watchContraceptionRegimens() =>
      _watchAll(RecordKind.contraceptionRegimens).map(_regimens);

  static List<ContraceptionRegimen> _regimens(List<JsonMap> items) =>
      sortRegimens([for (final json in items) ContraceptionRegimen(json)]);

  Future<ContraceptionRegimen> addContraceptionRegimen(JsonMap entry) async {
    final now = _now();
    final record = {
      ...entry,
      'id': const Uuid().v4(),
      'createdAt': now,
      'updatedAt': now,
    }..removeWhere((_, value) => value == null);
    await _put(RecordKind.contraceptionRegimens, record);
    return ContraceptionRegimen(record);
  }

  /// A null in [patch] clears that field.
  Future<void> updateContraceptionRegimen(String id, JsonMap patch) =>
      transaction(() async {
        final existing = await _get(RecordKind.contraceptionRegimens, id);
        if (existing == null) return;
        await _put(
          RecordKind.contraceptionRegimens,
          {...existing, ...patch, 'updatedAt': _now()}
            ..removeWhere((_, value) => value == null),
        );
      });

  Future<void> deleteContraceptionRegimen(String id) =>
      _delete(RecordKind.contraceptionRegimens, id);
}
