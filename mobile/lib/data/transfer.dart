// Port of app/src/db/transfer.ts: the export file and backup payload.
//
// Differs on purpose: the original exported the recovery code and partner
// codes in plain text, and an import wrote them back over local values. It
// also left out the contraception history. The original ignores that part of
// a file from this app.
import 'dart:convert';

import 'package:collection/collection.dart';

import '../domain/daily_log.dart';
import '../domain/engine/cycle.dart' show isCalendarDate;
import '../domain/engine/pregnancy.dart' show isPregnancyDating;
import '../domain/js_text.dart';
import '../domain/pregnancy_end.dart' show isPregnancyEnd;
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

/// What an import would do to the days on this phone.
typedef ImportPreview = ({int days, int added, int replaced, bool empty});

/// Asked before anything is written. False leaves everything as it is.
typedef ConfirmImport = Future<bool> Function(ImportPreview preview);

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
  const same = DeepCollectionEquality();
  return (
    days: incoming.length,
    added: incoming.keys.where((date) => !stored.containsKey(date)).length,
    replaced: incoming.entries
        .where(
          (entry) =>
              stored.containsKey(entry.key) &&
              !same.equals(stored[entry.key]!.json, entry.value),
        )
        .length,
    empty: stored.isEmpty,
  );
}

/// Merges an export into the store, all or nothing. Returns how many days it
/// held. A day in the file replaces the whole stored day. With days on this
/// phone, [confirm] is asked first, and no throws [ImportDeclined].
Future<int> applyImport(
  HealthStore store,
  Object? content, {
  ConfirmImport? confirm,
}) async {
  final payload = _checked(content);
  if (confirm != null) {
    final preview = await previewImport(store, payload);
    if (!preview.empty && !await confirm(preview)) throw const ImportDeclined();
  }
  final dailyLogs = _daysIn(payload);
  final profile = payload['healthProfile'];
  await store.transaction(() async {
    await store.putAll({
      RecordKind.dailyLogs: dailyLogs,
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
      if (profile is Map<String, Object?>)
        RecordKind.healthProfiles: [
          (await store.mergedHealthProfile(_safeProfile(profile))).json,
        ],
    });
  });
  return dailyLogs.length;
}

Future<int> decryptImport(
  HealthStore store,
  JsonMap envelope,
  String passphrase, {
  ConfirmImport? confirm,
}) async => applyImport(
  store,
  await decryptJson(envelope, passphrase),
  confirm: confirm,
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
    'pregnancyEnd' => isPregnancyEnd(value),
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
