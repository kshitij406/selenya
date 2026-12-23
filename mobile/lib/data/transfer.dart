// Port of app/src/db/transfer.ts: the export file and backup payload.
//
// Differs on purpose: the original exported the recovery code and partner
// codes in plain text, and an import wrote them back over local values. It
// also left out the contraception history. The original ignores that part of
// a file from this app.
import 'dart:convert';

import '../domain/daily_log.dart';
import '../domain/engine/cycle.dart' show isCalendarDate;
import '../domain/engine/pregnancy.dart' show isPregnancyDating;
import '../domain/js_text.dart';
import '../domain/setting_keys.dart';
import 'crypto.dart';
import 'health_store.dart';

/// Settings that stay on this device: secrets, PIN lock state, and state that
/// ties the device to a relay or a partner. Left out of every export and
/// ignored in every import, including old files that contain them.
const Set<String> deviceOnlySettings = {
  SK.pinSalt,
  SK.pinHash,
  SK.pinFailCount,
  SK.pinLockUntil,
  SK.pinLockWait,
  SK.aiKey,
  SK.recoveryCode,
  SK.partnerShareCode,
  SK.partnerViewCode,
  SK.partnerViewerMode,
  SK.partnerViewerLabel,
  SK.partnerLastSyncedAt,
  SK.backupEndpoint,
  SK.legacyUnreadable,
  SK.safetyListOpenedFor,
  SK.contraceptionQuestionClosed,
  SK.deletedDays,
  SK.appearance,
  SK.haptics,
};

Future<JsonMap> collectExport(HealthStore store) async => {
  'app': 'lunara',
  'v': 1,
  'exportedAt': jsIsoString(DateTime.now()),
  'dailyLogs': [for (final log in await store.dailyLogs()) log.json],
  'settings': [
    for (final MapEntry(:key, :value) in (await store.settings()).entries)
      if (!deviceOnlySettings.contains(key)) {'key': key, 'value': value},
  ],
  'contentBookmarks': await store.bookmarks(),
  'healthProfile': (await store.healthProfile()).json,
  'contraceptionRegimens': [
    for (final entry in await store.contraceptionRegimens()) entry.json,
  ],
};

/// Text of the plain export file.
Future<String> exportFile(HealthStore store) async =>
    const JsonEncoder.withIndent('  ').convert(await collectExport(store));

/// Text of the passphrase-protected export file.
Future<String> encryptedExportFile(
  HealthStore store,
  String passphrase,
) async =>
    jsonEncode(await encryptJson(await collectExport(store), passphrase));

/// Reads a picked file. Throws [FormatException] if it is not a JSON object.
JsonMap parseExportFile(String text) {
  final value = jsonDecode(
    text.startsWith('\uFEFF') ? text.substring(1) : text,
  );
  if (value is! Map) throw const FormatException('Not a Lunara export file');
  return value.cast<String, Object?>();
}

/// Whether [file] needs a passphrase to open.
bool isEncryptedExport(JsonMap file) => file['kdf'] != null;

/// What an import would find on this phone. [changed] days are here and in the
/// file, and not the same. [deleted] days are in the file, and the person
/// deleted them here. They do not count as [added].
typedef ImportPreview = ({
  int days,
  int added,
  int changed,
  int deleted,
  bool empty,
});

enum ImportChoice {
  /// Adds what is missing. Where both have a record, the one that was changed
  /// last stays, and without both dates the one on this phone.
  keepNewer,

  /// Every record in the file replaces the one on this phone.
  useFile,
}

/// Asked before anything is written. Null leaves everything as it is.
typedef ConfirmImport = Future<ImportChoice?> Function(ImportPreview preview);

/// Asked when the file has [days] that the person deleted here. True brings
/// them back, false leaves them out, null leaves everything as it is.
typedef ConfirmDeleted = Future<bool?> Function(int days);

/// An import that was not confirmed.
class ImportDeclined implements Exception {
  const ImportDeclined();
}

/// Checked days from [payload]. Malformed rows are skipped, because the file
/// may come from anywhere.
List<JsonMap> _daysIn(Map payload) => [
  for (final log in _rows(payload, 'dailyLogs', _isValidDailyLog))
    _dropBadFields(log),
];

List<JsonMap> _rows(Map payload, String key, bool Function(JsonMap) isValid) =>
    [
      for (final row in payload[key] as List? ?? const [])
        if (row is Map<String, Object?> && isValid(row)) row,
    ];

Map _checked(Object? payload) =>
    payload is Map && payload['app'] == 'lunara' && payload['v'] == 1
    ? payload
    : throw const FormatException('Not a Lunara export file');

/// Compares [payload] with the store and writes nothing.
Future<ImportPreview> previewImport(HealthStore store, Object? payload) async {
  final incoming = {
    for (final log in _daysIn(_checked(payload))) log['date']: log,
  };
  final stored = {for (final log in await store.dailyLogs()) log.date: log};
  final missing = incoming.keys.where((date) => !stored.containsKey(date));
  final deleted = await store.deletedDays();
  final back = missing.where(deleted.contains).length;
  return (
    days: incoming.length,
    added: missing.length - back,
    deleted: back,
    changed: incoming.entries
        .where(
          (entry) =>
              stored.containsKey(entry.key) &&
              !sameEntries(stored[entry.key]!, DailyLog(entry.value)),
        )
        .length,
    empty: stored.isEmpty,
  );
}

/// The settings that repeat an answer of the health profile.
const _profileSettings = {
  SK.goal,
  SK.birthYear,
  SK.cycleLength,
  SK.pregnancyLMP,
};

/// Whether [incoming] was changed after [stored]. False when either has no
/// date, so a day from before days had one stays as it is.
bool _isNewer(JsonMap incoming, JsonMap stored) {
  DateTime? changed(JsonMap record) => switch (record['updatedAt']) {
    final String text => DateTime.tryParse(text),
    _ => null,
  };
  final (mine, theirs) = (changed(stored), changed(incoming));
  return mine != null && theirs != null && theirs.isAfter(mine);
}

/// Merges an export into the store, all or nothing, and first saves a copy of
/// what is here. Returns how many days it wrote. With days on this phone,
/// [confirm] is asked first, and null throws [ImportDeclined]. An empty phone
/// takes the file as it is, and so does a call without [confirm]. Days that the
/// person deleted here stay out unless [confirmDeleted] says yes.
Future<int> applyImport(
  HealthStore store,
  Object? content, {
  ConfirmImport? confirm,
  ConfirmDeleted? confirmDeleted,
}) async {
  final payload = _checked(content);
  final preview = await previewImport(store, payload);
  var choice = ImportChoice.useFile;
  if (confirm != null && !preview.empty) {
    choice = await confirm(preview) ?? (throw const ImportDeclined());
  }
  var bringBack = false;
  if (preview.deleted > 0 && confirmDeleted != null) {
    bringBack =
        await confirmDeleted(preview.deleted) ?? (throw const ImportDeclined());
  }
  final profile = payload['healthProfile'];
  final file = {
    RecordKind.dailyLogs: _daysIn(payload),
    RecordKind.settings: _rows(
      payload,
      'settings',
      (row) =>
          _isName(row['key']) &&
          row['value'] is String &&
          !deviceOnlySettings.contains(row['key']) &&
          (row['key'] != SK.pregnancyLMP ||
              row['value'] == '' ||
              _isDate(row['value'])),
    ),
    RecordKind.contentBookmarks: _rows(
      payload,
      'contentBookmarks',
      (row) => _isName(row['slug']) && row['savedAt'] is String,
    ),
    // Missing in files from the original. Entries here are then left alone.
    RecordKind.contraceptionRegimens: [
      for (final entry in _rows(
        payload,
        'contraceptionRegimens',
        _isValidRegimen,
      ))
        _dropBadRegimenFields(entry),
    ],
  };
  return store.transaction(() async {
    await _saveCopy(store);
    if (!bringBack) {
      final here = {for (final log in await store.dailyLogs()) log.date};
      final deleted = (await store.deletedDays()).difference(here);
      file[RecordKind.dailyLogs]!.removeWhere(
        (log) => deleted.contains(log['date']),
      );
    }
    var takesProfile = profile is Map<String, Object?>;
    if (choice == ImportChoice.keepNewer) {
      takesProfile =
          takesProfile && _isNewer(profile, (await store.healthProfile()).json);
      final everything = await store.everything();
      for (final MapEntry(key: kind, value: rows) in file.entries) {
        final here = {
          for (final row in everything[kind]!) row[kind.keyField]: row,
        };
        rows.retainWhere((row) {
          final stored = here[row[kind.keyField]];
          return stored == null ||
              _isNewer(row, stored) ||
              (kind == RecordKind.settings &&
                  takesProfile &&
                  _profileSettings.contains(row['key']));
        });
      }
    }
    await store.putAll({
      ...file,
      if (takesProfile)
        RecordKind.healthProfiles: [
          (await store.mergedHealthProfile(
            _safeProfile(profile as Map<String, Object?>),
          )).json,
        ],
    });
    final days = file[RecordKind.dailyLogs]!;
    await store.forgetDeletedDays([
      for (final log in days) log['date'] as String,
    ]);
    return days.length;
  });
}

const _keptCopies = 3;
const _copiedKinds = [
  RecordKind.dailyLogs,
  RecordKind.contentBookmarks,
  RecordKind.contraceptionRegimens,
];

/// Encrypted like every other record, and never leaves this phone.
Future<void> _saveCopy(HealthStore store) async {
  final all = await store.everything();
  final copies = all[RecordKind.importCopies]!;
  // Numbered, because the phone's clock can be set back.
  final number = copies.isEmpty
      ? 1
      : int.parse(copies.last['id'] as String) + 1;
  await store.putAll({
    RecordKind.importCopies: [
      {
        'id': '$number'.padLeft(9, '0'),
        'savedAt': jsIsoString(DateTime.now()),
        for (final kind in _copiedKinds) kind.name: all[kind],
        RecordKind.settings.name: [
          for (final row in all[RecordKind.settings]!)
            if (!deviceOnlySettings.contains(row['key'])) row,
        ],
        RecordKind.healthProfiles.name: all[RecordKind.healthProfiles],
        SK.deletedDays: [...await store.deletedDays()],
      },
    ],
  });
  // One was just added.
  for (final old in copies.reversed.skip(_keptCopies - 1)) {
    await store.deleteImportCopy(old['id'] as String);
  }
}

/// Makes everything as it was before the last import, or changes nothing. What
/// was logged since then goes too. The PIN and other settings of this phone
/// stay. Returns whether there was a copy.
Future<bool> undoLastImport(HealthStore store) => store.transaction(() async {
  final copy = (await store.importCopies()).lastOrNull;
  if (copy == null) return false;
  List<JsonMap> rows(RecordKind kind) => [
    for (final row in copy[kind.name] as List)
      (row as Map).cast<String, Object?>(),
  ];
  for (final kind in _copiedKinds) {
    await store.clearKind(kind);
  }
  for (final key in (await store.settings()).keys) {
    if (!deviceOnlySettings.contains(key)) await store.removeSetting(key);
  }
  await store.putAll({
    for (final kind in [
      ..._copiedKinds,
      RecordKind.settings,
      RecordKind.healthProfiles,
    ])
      kind: rows(kind),
  });
  // A copy from before deleted days were remembered has no list.
  if (copy[SK.deletedDays] case final List<Object?> dates) {
    await store.setDeletedDays({...dates.cast<String>()});
  }
  await store.deleteImportCopy(copy['id'] as String);
  return true;
});

Future<int> decryptImport(
  HealthStore store,
  JsonMap envelope,
  String passphrase, {
  ConfirmImport? confirm,
  ConfirmDeleted? confirmDeleted,
}) async => applyImport(
  store,
  await decryptJson(envelope, passphrase),
  confirm: confirm,
  confirmDeleted: confirmDeleted,
);

bool _isName(Object? value) => value is String && value.isNotEmpty;
bool _isDate(Object? value) => value is String && isCalendarDate(value);
bool _isStringList(Object? value) =>
    value is List && value.every((item) => item is String);

bool _isValidDailyLog(JsonMap log) {
  bool ok(String key, bool Function(Object? value) test) =>
      !log.containsKey(key) || test(log[key]);
  return _isDate(log['date']) &&
      ok('flow', const {'light', 'medium', 'heavy', 'clots'}.contains) &&
      ok('checkInComplete', (value) => value is bool) &&
      ok('periodStart', (value) => value is bool) &&
      ok('symptoms', _isStringList) &&
      ok('moods', _isStringList) &&
      ok('events', _isStringList) &&
      ok('bbt', (value) => value is num) &&
      ok('weightKg', (value) => value is num) &&
      ok('waterMl', (value) => value is num) &&
      ok('sleepMinutes', (value) => value is num) &&
      ok('steps', (value) => value is num) &&
      ok('notes', (value) => value is String);
}

/// The original never checked these fields. A wrong type would crash typed
/// Dart code, so only the bad field is dropped and the day is kept.
JsonMap _dropBadFields(JsonMap log) => {
  for (final MapEntry(:key, :value) in log.entries)
    if (switch (key) {
      'discharge' || 'sex' || 'opk' || 'pregnancyTest' => value is String,
      'intimacyEvents' ||
      'digestion' ||
      'activities' ||
      'lifestyle' => _isStringList(value),
      'symptomRatings' || 'healthImports' =>
        value is Map && value.values.every((item) => item is Map),
      'safetyCheckIn' =>
        value is Map && value.values.every((item) => item is bool),
      'updatedAt' => value is String && DateTime.tryParse(value) != null,
      _ => true,
    })
      key: value,
};

bool _isValidRegimen(JsonMap entry) =>
    _isName(entry['id']) &&
    _isName(entry['method']) &&
    _isDate(entry['startDate']);

JsonMap _dropBadRegimenFields(JsonMap entry) => {
  for (final MapEntry(:key, :value) in entry.entries)
    if (switch (key) {
      'endDate' || 'nextRenewalDate' => _isDate(value),
      'renewalIntervalDays' => value is num,
      'productName' || 'notes' || 'createdAt' || 'updatedAt' => value is String,
      _ => true,
    })
      key: value,
};

/// Keeps the profile fields whose type matches what the app reads.
JsonMap _safeProfile(JsonMap profile) {
  const numbers = {
    'birthYear',
    'typicalCycleLength',
    'typicalPeriodLength',
    'numberOfBabies',
    'heightCm',
    'weightKg',
  };
  const lists = {
    'goals',
    'conditions',
    'abnormalities',
    'baselineSymptoms',
    'hormonalSignals',
    'sleepGoals',
    'mentalHealthSignals',
    'sexualWellnessGoals',
  };
  const flags = {'minimumAgeConfirmed', 'localOnly'};
  const sections = {
    'cycle',
    'reproductive',
    'wellbeing',
    'biometrics',
    'permissions',
    'privacy',
  };
  const versions = {'schemaVersion', 'onboardingVersion'};
  bool fits(String key, Object? value) => switch (key) {
    _ when numbers.contains(key) || versions.contains(key) => value is num,
    _ when lists.contains(key) => _isStringList(value),
    _ when flags.contains(key) => value is bool,
    'pregnancyDating' => isPregnancyDating(value),
    'pregnancyLmp' || 'lastPeriodStart' => value == null || _isDate(value),
    'consentLedger' => value is List && value.every((item) => item is Map),
    // Every other known field is text. Unknown fields may hold anything.
    _ => value is! Map && value is! List && value is! num && value is! bool,
  };
  return {
    for (final MapEntry(:key, :value) in profile.entries)
      if (sections.contains(key))
        key: {
          if (value is Map)
            for (final field in value.entries)
              if (fits('${field.key}', field.value))
                '${field.key}': field.value,
        }
      else if (fits(key, value))
        key: value,
  };
}
