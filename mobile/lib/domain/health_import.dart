// Pure half of app/src/native/healthImport.ts: turning health-store samples
// into daily log fields without replacing what the user typed.
import 'daily_log.dart';
import 'js_math.dart';
import 'js_text.dart';

/// One sample from the health store, as the native side reports it.
extension type HealthSample(JsonMap json) {
  String get id => json['id'] as String? ?? '';

  /// menstrualFlow | basalBodyTemperature | ovulationTest | weight | sleep |
  /// steps
  String get type => json['type'] as String;
  String get startDate => json['startDate'] as String;
  String get endDate => json['endDate'] as String;

  /// Calendar date on the device, when the native side knows it.
  String? get localDate => json['localDate'] as String?;
  Object? get value => json['value'];
  String? get source => json['source'] as String?;
  String? get sourceBundleIdentifier =>
      json['sourceBundleIdentifier'] as String?;
  bool get menstrualCycleStart =>
      (json['metadata'] as Map?)?['menstrualCycleStart'] == true;
}

const Map<String, String> _typeField = {
  'menstrualFlow': 'flow',
  'basalBodyTemperature': 'bbt',
  'ovulationTest': 'opk',
  'weight': 'weightKg',
  'sleep': 'sleepMinutes',
  'steps': 'steps',
};
const List<String> _flowOrder = ['light', 'medium', 'heavy'];

class _HealthDay {
  final JsonMap values = {};
  final Map<String, JsonMap> provenance = {};
}

String? _sampleDate(HealthSample sample) {
  final start = sample.startDate;
  final date =
      sample.localDate ?? (start.length > 10 ? start.substring(0, 10) : start);
  return RegExp(r'^\d{4}-\d{2}-\d{2}$').hasMatch(date) ? date : null;
}

String _sampleKey(HealthSample sample) {
  if (sample.id.trim().isNotEmpty) return '${sample.type}:${sample.id}';
  final value = sample.value;
  return [
    sample.type,
    sample.startDate,
    sample.endDate,
    value is num ? jsNumberText(value) : '$value',
    sample.sourceBundleIdentifier ?? sample.source ?? '',
  ].join(':');
}

/// The day's new value for a field, or null when the sample is unusable.
Object? _combine(HealthSample sample, Object? current) {
  final value = sample.value;
  final number = value is num && value.isFinite ? value : null;
  switch (sample.type) {
    case 'menstrualFlow':
      if (!_flowOrder.contains(value)) return null;
      return current != null &&
              _flowOrder.indexOf(current as String) >=
                  _flowOrder.indexOf(value! as String)
          ? current
          : value;
    case 'ovulationTest':
      // A positive result says more than a negative one on the same day.
      if (value != 'positive' && value != 'negative') return null;
      return value == 'positive' ? value : current ?? value;
    case 'basalBodyTemperature':
      return number == null ? null : jsRound(number * 100);
    case 'weight':
      return number == null ? null : jsRound(number * 10) / 10;
    case 'sleep' || 'steps':
      return number == null ? null : (current as num? ?? 0) + jsRound(number);
  }
  return null;
}

(Map<String, _HealthDay>, int uniqueSamples) _group(
  List<HealthSample> samples,
  String provider,
) {
  final days = <String, _HealthDay>{};
  final seen = <String>{};
  for (final sample in samples) {
    final key = _sampleKey(sample);
    if (!seen.add(key)) continue;
    final date = _sampleDate(sample);
    final field = _typeField[sample.type];
    if (date == null || field == null) continue;
    final value = _combine(sample, days[date]?.values[field]);
    if (value == null) continue;

    final day = days.putIfAbsent(date, _HealthDay.new);
    day.values[field] = value;
    final before = day.provenance[field];
    final ids = {
      ...?stringList(before?['sampleIds']),
      if (sample.id.isEmpty) key else sample.id,
    }.toList()..sort();
    final source = sample.source?.trim() ?? '';
    final names = {
      ...?stringList(before?['sourceNames']),
      if (source.isNotEmpty) source,
    }.toList()..sort();
    day.provenance[field] = {
      'provider': provider,
      'sampleIds': ids,
      if (names.isNotEmpty) 'sourceNames': names,
      if (field == 'flow')
        'menstrualCycleStart':
            before?['menstrualCycleStart'] == true ||
            sample.menstrualCycleStart,
    };
  }
  return (days, seen.length);
}

class HealthImportConflict {
  const HealthImportConflict(this.date, this.field);
  final String date;
  final String field;
  JsonMap toJson() => {'date': date, 'field': field};
}

class HealthImportResult {
  const HealthImportResult({
    required this.samplesReceived,
    required this.uniqueSamples,
    required this.daysConsidered,
    required this.fieldsChanged,
    required this.changedLogs,
    required this.skippedConflicts,
    this.deletedDays = 0,
  });
  final int samplesReceived;
  final int uniqueSamples;
  final int daysConsidered;
  final int fieldsChanged;

  /// The days to save.
  final List<DailyLog> changedLogs;

  /// Values left alone because the user entered their own.
  final List<HealthImportConflict> skippedConflicts;

  /// Days left out because the person deleted them. Not in the original.
  final int deletedDays;

  JsonMap toJson() => {
    'samplesReceived': samplesReceived,
    'uniqueSamples': uniqueSamples,
    'daysConsidered': daysConsidered,
    'daysChanged': changedLogs.length,
    'fieldsChanged': fieldsChanged,
    'fieldsSkippedForUserData': skippedConflicts.length,
    'skippedConflicts': [for (final item in skippedConflicts) item.toJson()],
  };
}

bool _sameOrigin(Map<Object?, Object?>? stored, JsonMap incoming) {
  bool sameList(String key) {
    final a = stringList(stored?[key]) ?? const [];
    final b = stringList(incoming[key]) ?? const [];
    return a.length == b.length && a.indexed.every((e) => b[e.$1] == e.$2);
  }

  return stored != null &&
      stored['provider'] == incoming['provider'] &&
      stored['menstrualCycleStart'] == incoming['menstrualCycleStart'] &&
      sameList('sampleIds') &&
      sameList('sourceNames');
}

/// Works out which days change when [samples] are imported over [stored].
/// Importing the same samples again changes nothing.
HealthImportResult importHealthSamples({
  required List<HealthSample> samples,
  required Map<String, DailyLog> stored,
  required String provider,
  required String importedAt,
  Set<String> deletedDays = const {},
}) {
  final (days, uniqueSamples) = _group(samples, provider);
  final changedLogs = <DailyLog>[];
  final conflicts = <HealthImportConflict>[];
  var fieldsChanged = 0;
  var leftOut = 0;
  for (final MapEntry(key: date, value: day) in days.entries) {
    if (deletedDays.contains(date) && !stored.containsKey(date)) {
      leftOut++;
      continue;
    }
    final current = stored[date]?.json ?? {'date': date};
    final imports = {...?stored[date]?.healthImports};
    final changes = <String, Object?>{};
    for (final MapEntry(key: field, :value) in day.values.entries) {
      final origin = imports[field] as Map?;
      // Without an import record, the user typed or confirmed this value.
      if (current[field] != null && origin == null) {
        conflicts.add(HealthImportConflict(date, field));
        continue;
      }
      final incoming = day.provenance[field]!;
      if (current[field] == value && _sameOrigin(origin, incoming)) continue;
      changes[field] = value;
      imports[field] = {...incoming, 'importedAt': importedAt};
      if (field == 'flow') {
        changes['periodStart'] = incoming['menstrualCycleStart'] == true
            ? true
            : null;
      }
      fieldsChanged += 1;
    }
    if (changes.isEmpty) continue;
    changedLogs.add(
      DailyLog(current).copyWith({...changes, 'healthImports': imports}),
    );
  }
  return HealthImportResult(
    samplesReceived: samples.length,
    uniqueSamples: uniqueSamples,
    daysConsidered: days.length,
    fieldsChanged: fieldsChanged,
    changedLogs: changedLogs,
    skippedConflicts: conflicts,
    deletedDays: leftOut,
  );
}

/// Removes imported values, optionally from one [provider]. Values the user
/// typed carry no import record, so they are never touched.
({List<DailyLog> changedLogs, int fieldsCleared}) removeHealthImports(
  List<DailyLog> logs, [
  String? provider,
]) {
  final changed = <DailyLog>[];
  var fieldsCleared = 0;
  for (final log in logs) {
    final fields = [
      for (final entry in (log.healthImports ?? const {}).entries)
        if (provider == null || (entry.value as Map?)?['provider'] == provider)
          entry.key,
    ];
    if (fields.isEmpty) continue;
    changed.add(
      clearHealthImportProvenance(
        log,
        fields,
      ).copyWith({for (final field in fields) field: null}),
    );
    fieldsCleared += fields.length;
  }
  return (changedLogs: changed, fieldsCleared: fieldsCleared);
}
