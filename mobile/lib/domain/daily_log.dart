// Daily log record and its pure helpers. Port of the DailyLog part of
// app/src/db/schema.ts.
//
// The record stays the raw JSON map underneath, so fields this version does
// not know about survive a load, save and export unchanged.
import 'package:collection/collection.dart';

import 'engine/cycle.dart';

typedef JsonMap = Map<String, Object?>;

List<String>? stringList(Object? value) => value is List
    ? [
        for (final item in value)
          if (item is String) item,
      ]
    : null;

/// One day of self-reported data, keyed by its date ('YYYY-MM-DD').
extension type DailyLog(JsonMap json) {
  DailyLog.empty(ISODate date) : json = {'date': date};

  ISODate get date => json['date'] as String;

  /// Explicit coverage marker; a missing marker never means "nothing happened".
  bool? get checkInComplete => json['checkInComplete'] as bool?;

  /// light | medium | heavy | clots
  String? get flow => json['flow'] as String?;

  /// Explicit start marker supplied by an imported health record.
  bool? get periodStart => json['periodStart'] as bool?;
  List<String>? get symptoms => stringList(json['symptoms']);
  JsonMap? get symptomRatings =>
      (json['symptomRatings'] as Map?)?.cast<String, Object?>();
  List<String>? get moods => stringList(json['moods']);
  List<String>? get events => stringList(json['events']);
  String? get discharge => json['discharge'] as String?;

  /// Legacy single-select value; `intimacyEvents` is canonical.
  String? get sex => json['sex'] as String?;
  List<String>? get intimacyEvents => stringList(json['intimacyEvents']);
  String? get pregnancyTest => json['pregnancyTest'] as String?;
  List<String>? get digestion => stringList(json['digestion']);
  List<String>? get activities => stringList(json['activities']);
  List<String>? get lifestyle => stringList(json['lifestyle']);

  /// Basal body temperature, °C ×100.
  num? get bbt => json['bbt'] as num?;

  /// positive | negative
  String? get opk => json['opk'] as String?;
  num? get weightKg => json['weightKg'] as num?;
  num? get waterMl => json['waterMl'] as num?;
  num? get sleepMinutes => json['sleepMinutes'] as num?;
  num? get steps => json['steps'] as num?;
  String? get notes => json['notes'] as String?;

  /// When the person last edited this day. Missing on days from before this
  /// was kept, and on days that only an import has written.
  String? get updatedAt => json['updatedAt'] as String?;
  JsonMap? get healthImports =>
      (json['healthImports'] as Map?)?.cast<String, Object?>();
  SafetyCheckIn? get safetyCheckIn {
    final value = json['safetyCheckIn'] as Map?;
    return value == null ? null : SafetyCheckIn(value.cast<String, Object?>());
  }

  /// Copy with [changes] applied; a null value removes the field.
  DailyLog copyWith(JsonMap changes) {
    final next = {...json, ...changes};
    next.removeWhere((key, value) => value == null);
    return DailyLog(next);
  }
}

/// Structured answers to the questions engine/safety.dart rules on.
extension type const SafetyCheckIn(JsonMap json) {
  bool? operator [](String key) => json[key] as bool?;
}

/// Whether two versions of a day hold the same, whenever they were edited.
bool sameEntries(DailyLog a, DailyLog b) => const DeepCollectionEquality()
    .equals({...a.json, 'updatedAt': null}, {...b.json, 'updatedAt': null});

bool _filled(String? value) => value != null && value.isNotEmpty;

bool _any(List<String>? value) => value != null && value.isNotEmpty;

/// The day's intimacy selections. The legacy `sex` field counts only when the
/// richer list is missing, so an explicitly cleared list stays empty.
List<String> intimacyEventsOf(DailyLog log) =>
    log.intimacyEvents ?? (_filled(log.sex) ? [log.sex!] : const []);

/// Whether protected or unprotected sex is logged. Drive levels and other
/// selections do not count.
bool hasLoggedSex(DailyLog log) =>
    intimacyEventsOf(log)
        .any((event) => event == 'protected' || event == 'unprotected');

/// Reads old single-value intimacy logs without rewriting history.
DailyLog normalizeDailyLog(DailyLog log) {
  final events = log.intimacyEvents;
  return log.copyWith({
    'intimacyEvents': events == null
        ? (_filled(log.sex) ? [log.sex!] : null)
        : events.toSet().toList(),
  });
}

/// Gives imported fields back to the user after a manual edit.
DailyLog clearHealthImportProvenance(DailyLog log, List<String> fields) {
  final next = {...log.json};
  if (fields.contains('flow')) next.remove('periodStart');
  final imports = log.healthImports;
  if (imports == null) return DailyLog(next);
  final kept = {...imports}..removeWhere((key, _) => fields.contains(key));
  if (kept.isEmpty) {
    next.remove('healthImports');
  } else {
    next['healthImports'] = kept;
  }
  return DailyLog(next);
}

/// A complete symptom-free check-in is data; an untouched draft is not.
bool dailyLogHasEntry(DailyLog log) =>
    log.checkInComplete == true ||
    _filled(log.flow) ||
    _any(log.symptoms) ||
    (log.symptomRatings?.isNotEmpty ?? false) ||
    _any(log.moods) ||
    _any(log.events) ||
    _filled(log.discharge) ||
    _filled(log.sex) ||
    _any(log.intimacyEvents) ||
    _filled(log.pregnancyTest) ||
    _any(log.digestion) ||
    _any(log.activities) ||
    _any(log.lifestyle) ||
    log.bbt != null ||
    _filled(log.opk) ||
    log.weightKg != null ||
    log.waterMl != null ||
    log.sleepMinutes != null ||
    log.steps != null ||
    _filled(log.notes?.trim()) ||
    (log.safetyCheckIn?.json.values.any((value) => value == true) ?? false);

/// Days without an entry that still belong to the same bleeding.
const joinedGapDays = 2;

/// Light bleeding this soon after a period start does not begin a new period.
const _shortestCycleDays = 15;

/// First day of each period. One or two days without an entry do not split a
/// period, and light bleeding soon after one does not start the next, unless
/// Apple Health marked it as a start. Days after [today] can be logged by
/// mistake and do not count.
List<ISODate> periodStartsFromLogs(Iterable<DailyLog> logs, {ISODate? today}) {
  final flowLogs = logs.where((log) => log.flow != null).toList()
    ..sort((a, b) => a.date.compareTo(b.date));
  final runs = <List<DailyLog>>[];
  for (final log in flowLogs) {
    final previous = runs.lastOrNull?.last.date;
    if (previous == null ||
        log.periodStart == true ||
        daysBetween(previous, log.date) > joinedGapDays + 1) {
      runs.add([log]);
    } else {
      runs.last.add(log);
    }
  }
  final starts = <ISODate>[];
  for (final run in runs) {
    final start = run.first.date;
    final spotting =
        starts.isNotEmpty &&
        run.first.periodStart != true &&
        daysBetween(starts.last, start) < _shortestCycleDays &&
        run.every((log) => log.flow == 'light');
    if (!spotting && start != starts.lastOrNull) starts.add(start);
  }
  return [
    for (final start in starts)
      if (today == null || start.compareTo(today) <= 0) start,
  ];
}

/// Retrospective temperature-shift estimates. A positive ovulation test only
/// suggests an LH surge, so it is deliberately not used here.
List<ISODate> ovulationsFromLogs(Iterable<DailyLog> logs) =>
    detectBbtShiftEstimates([
      for (final log in logs)
        if (log.bbt != null) TemperatureReading(date: log.date, bbt: log.bbt!),
    ]);
