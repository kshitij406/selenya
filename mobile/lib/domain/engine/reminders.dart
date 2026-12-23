// Local-first reminder planning. Port of app/src/engine/reminders.ts.
//
// The original expanded plans into a bounded set of one-time requests, which
// ran out when the app stayed closed. [planReminders] uses that only for single
// dates and snoozes. Nothing here talks to the operating system.
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../daily_log.dart';
import '../js_math.dart';
import '../js_text.dart';

/// Thrown for a plan the scheduler cannot use.
class ReminderPlanError implements Exception {
  const ReminderPlanError(this.message);
  final String message;
  @override
  String toString() => message;
}

class QuietHours {
  const QuietHours({
    required this.enabled,
    required this.start,
    required this.end,
  });
  QuietHours.fromJson(JsonMap json)
    : enabled = json['enabled'] == true,
      start = json['start'] as String,
      end = json['end'] as String;

  final bool enabled;
  final String start;
  final String end;

  QuietHours copyWith({bool? enabled, String? start, String? end}) =>
      QuietHours(
        enabled: enabled ?? this.enabled,
        start: start ?? this.start,
        end: end ?? this.end,
      );

  JsonMap toJson() => {'enabled': enabled, 'start': start, 'end': end};
}

/// One recurrence rule. [type] is once | dates | daily | weekdays |
/// interval-days | monthly; the other fields apply per type.
class ReminderRecurrence {
  const ReminderRecurrence({
    required this.type,
    this.date,
    this.dates,
    this.startDate,
    this.endDate,
    this.every,
    this.weekdays,
    this.day,
  });
  ReminderRecurrence.fromJson(JsonMap json)
    : type = json['type'] as String,
      date = json['date'] as String?,
      dates = stringList(json['dates']),
      startDate = json['startDate'] as String?,
      endDate = json['endDate'] as String?,
      every = json['every'] as num?,
      weekdays = (json['weekdays'] as List?)?.cast<int>(),
      day = json['day'] as num?;

  final String type;
  final String? date;
  final List<String>? dates;
  final String? startDate;
  final String? endDate;
  final num? every;

  /// ISO weekdays, Monday = 1.
  final List<int>? weekdays;
  final num? day;

  ReminderRecurrence withStartDate(String startDate) => ReminderRecurrence(
    type: type,
    date: date,
    dates: dates,
    startDate: startDate,
    endDate: endDate,
    every: every,
    weekdays: weekdays,
    day: day,
  );

  JsonMap toJson() => {
    'type': type,
    'date': ?date,
    'dates': ?dates,
    'weekdays': ?weekdays,
    'every': ?every,
    'day': ?day,
    'startDate': ?startDate,
    'endDate': ?endDate,
  };
}

class ReminderOccurrenceRecord {
  const ReminderOccurrenceRecord({
    required this.state,
    required this.changedAt,
    this.snoozedUntil,
  });
  ReminderOccurrenceRecord.fromJson(JsonMap json)
    : state = json['state'] as String,
      changedAt = json['changedAt'] as String? ?? '',
      snoozedUntil = json['snoozedUntil'] as String?;

  /// snoozed | completed | missed
  final String state;
  final String changedAt;
  final String? snoozedUntil;

  JsonMap toJson() => {
    'state': state,
    'changedAt': changedAt,
    'snoozedUntil': ?snoozedUntil,
  };
}

class ReminderPlan {
  const ReminderPlan({
    required this.id,
    required this.kind,
    required this.enabled,
    required this.permission,
    required this.localTime,
    required this.timeZone,
    required this.recurrence,
    this.quietHours,
    this.previewMode,
    this.route,
    this.occurrenceRecords,
  });
  ReminderPlan.fromJson(JsonMap json)
    : id = json['id'] as String,
      kind = json['kind'] as String,
      enabled = json['enabled'] == true,
      permission = json['permission'] as String,
      localTime = json['localTime'] as String,
      timeZone = json['timeZone'] as String,
      recurrence = ReminderRecurrence.fromJson(
        (json['recurrence'] as Map).cast(),
      ),
      quietHours = json['quietHours'] == null
          ? null
          : QuietHours.fromJson((json['quietHours'] as Map).cast()),
      previewMode = (json['preview'] as Map?)?['mode'] as String?,
      route = json['route'] as String?,
      occurrenceRecords = parseOccurrenceRecords(json['occurrenceRecords']);

  final String id;
  final String kind;
  final bool enabled;

  /// not-requested | granted | denied
  final String permission;
  final String localTime;
  final String timeZone;
  final ReminderRecurrence recurrence;
  final QuietHours? quietHours;

  /// `private` never names the category. `category` uses broad habit wording
  /// and still leaves out symptoms, results, fertility and medication names.
  final String? previewMode;
  final String? route;
  final Map<String, ReminderOccurrenceRecord>? occurrenceRecords;

  ReminderPlan copyWith({
    bool? enabled,
    String? permission,
    String? localTime,
    String? timeZone,
    ReminderRecurrence? recurrence,
    QuietHours? quietHours,
    String? previewMode,
    Map<String, ReminderOccurrenceRecord>? occurrenceRecords,
  }) => ReminderPlan(
    id: id,
    kind: kind,
    enabled: enabled ?? this.enabled,
    permission: permission ?? this.permission,
    localTime: localTime ?? this.localTime,
    timeZone: timeZone ?? this.timeZone,
    recurrence: recurrence ?? this.recurrence,
    quietHours: quietHours ?? this.quietHours,
    previewMode: previewMode ?? this.previewMode,
    route: route,
    occurrenceRecords: occurrenceRecords ?? this.occurrenceRecords,
  );

  JsonMap toJson() => {
    'id': id,
    'kind': kind,
    'enabled': enabled,
    'permission': permission,
    'localTime': localTime,
    'timeZone': timeZone,
    'recurrence': recurrence.toJson(),
    'quietHours': ?quietHours?.toJson(),
    if (previewMode != null) 'preview': {'mode': previewMode},
    'route': ?route,
    'occurrenceRecords': ?occurrenceRecords?.map(
      (key, record) => MapEntry(key, record.toJson()),
    ),
  };
}

/// Reads stored lifecycle records, skipping entries that are not usable.
Map<String, ReminderOccurrenceRecord>? parseOccurrenceRecords(Object? value) =>
    value is Map
    ? {
        for (final MapEntry(:key, value: record) in value.entries)
          if (record is Map && record['state'] is String)
            key as String: ReminderOccurrenceRecord.fromJson(record.cast()),
      }
    : null;

class MaterializedReminderRequest {
  const MaterializedReminderRequest({
    required this.id,
    required this.reminderId,
    required this.occurrenceKey,
    required this.kind,
    required this.fireAt,
    required this.title,
    required this.body,
    required this.route,
    required this.state,
    this.repeats,
    this.timeZone = 'UTC',
  });
  final int id;
  final String reminderId;
  final String occurrenceKey;
  final String kind;

  /// UTC ISO instant.
  final String fireAt;
  final String title;
  final String body;
  final String route;

  /// scheduled | snoozed
  final String state;

  /// daily | weekly, from [fireAt] on at the same local time. Null for once.
  final String? repeats;

  /// Whose clock a repeat follows.
  final String timeZone;

  JsonMap toJson() => {
    'repeats': ?repeats,
    'id': id,
    'reminderId': reminderId,
    'occurrenceKey': occurrenceKey,
    'kind': kind,
    'fireAt': fireAt,
    'title': title,
    'body': body,
    'route': route,
    'state': state,
  };
}

final RegExp _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');
final RegExp reminderTimePattern = RegExp(r'^([01]\d|2[0-3]):([0-5]\d)$');
const int _maxHorizonDays = 366;
const int _maxRequests = 128;
const int _idFloor = 100000;
const int _idRange = 2000000000;

DateTime _parseDate(String value, [String label = 'Date']) {
  if (!_datePattern.hasMatch(value)) {
    throw ReminderPlanError('$label must use YYYY-MM-DD.');
  }
  final [year, month, day] = value.split('-').map(int.parse).toList();
  final parsed = DateTime.utc(year, month, day);
  if (parsed.year != year || parsed.month != month || parsed.day != day) {
    throw ReminderPlanError('$label is not a valid calendar date.');
  }
  return parsed;
}

/// Minutes after midnight.
int _parseTime(String value, [String label = 'Reminder time']) {
  final match = reminderTimePattern.firstMatch(value);
  if (match == null) throw ReminderPlanError('$label must use HH:MM.');
  return int.parse(match[1]!) * 60 + int.parse(match[2]!);
}

bool _zonesLoaded = false;

tz.Location reminderLocation(String timeZone) => _location(timeZone);

tz.Location _location(String timeZone) {
  if (!_zonesLoaded) {
    tzdata.initializeTimeZones();
    _zonesLoaded = true;
  }
  if (timeZone == 'UTC') return tz.UTC;
  try {
    return tz.getLocation(timeZone);
  } on tz.LocationNotFoundException {
    throw ReminderPlanError('Unknown time zone: $timeZone');
  }
}

String _dateString(DateTime date) =>
    '${date.year.toString().padLeft(4, '0')}-'
    '${date.month.toString().padLeft(2, '0')}-'
    '${date.day.toString().padLeft(2, '0')}';

String _addLocalDays(String value, int days) {
  final date = _parseDate(value);
  return _dateString(DateTime.utc(date.year, date.month, date.day + days));
}

int _localDayDifference(String start, String end) =>
    _parseDate(end).difference(_parseDate(start)).inDays;

/// Wall-clock fields at [epochMs] in [zone], as a UTC-labelled DateTime.
DateTime _wallClock(int epochMs, tz.Location zone) {
  final local = tz.TZDateTime.fromMillisecondsSinceEpoch(zone, epochMs);
  return DateTime.utc(
    local.year,
    local.month,
    local.day,
    local.hour,
    local.minute,
  );
}

/// Converts a wall-clock time in an IANA zone to an instant. A wall time that
/// does not exist (spring-forward) becomes the first representable time after
/// the gap.
DateTime localDateTimeToInstant(String date, String time, String timeZone) {
  final day = _parseDate(date, 'Reminder date');
  final minutes = _parseTime(time);
  final zone = _location(timeZone);
  final desired = day.millisecondsSinceEpoch + minutes * 60000;
  DateTime instant(int ms) =>
      DateTime.fromMillisecondsSinceEpoch(ms, isUtc: true);
  bool reached(int ms) {
    final local = _wallClock(ms, zone);
    return _dateString(local) == date &&
        local.hour * 60 + local.minute >= minutes;
  }

  var guess = desired;
  for (var i = 0; i < 4; i++) {
    final difference = desired - _wallClock(guess, zone).millisecondsSinceEpoch;
    if (difference == 0) return instant(guess);
    guess += difference;
  }
  if (reached(guess)) return instant(guess);
  for (var step = 1; step <= 120; step++) {
    final candidate = guess + step * 60000;
    if (reached(candidate)) return instant(candidate);
  }
  return instant(guess);
}

void _validateRecurrence(ReminderRecurrence recurrence) {
  bool positiveInteger(num value) => value % 1 == 0 && value >= 1;
  void bounds() {
    final start = recurrence.startDate, end = recurrence.endDate;
    if (start != null && start.isNotEmpty) _parseDate(start, 'Start date');
    if (end != null && end.isNotEmpty) _parseDate(end, 'End date');
  }

  switch (recurrence.type) {
    case 'once':
      _parseDate(recurrence.date!, 'One-time date');
    case 'dates':
      for (final date in recurrence.dates!) {
        _parseDate(date, 'Scheduled date');
      }
    case 'daily':
      bounds();
      final every = recurrence.every;
      if (every != null && !positiveInteger(every)) {
        throw const ReminderPlanError(
          'Daily recurrence interval must be a positive integer.',
        );
      }
      if ((every ?? 1) > 1 && recurrence.startDate == null) {
        throw const ReminderPlanError(
          'Daily intervals longer than one day require a start date.',
        );
      }
    case 'weekdays':
      if (recurrence.weekdays!.isEmpty) {
        throw const ReminderPlanError('Choose at least one weekday.');
      }
      if (recurrence.weekdays!.any((day) => day < 1 || day > 7)) {
        throw const ReminderPlanError('Weekdays must use ISO values 1–7.');
      }
      bounds();
    case 'interval-days':
      bounds();
      if (!positiveInteger(recurrence.every!)) {
        throw const ReminderPlanError(
          'Interval must be a positive number of days.',
        );
      }
    case 'monthly':
      final day = recurrence.day!;
      if (!positiveInteger(day) || day > 31) {
        throw const ReminderPlanError('Monthly day must be between 1 and 31.');
      }
      bounds();
  }
}

void validateReminderPlan(ReminderPlan plan) {
  if (plan.id.trim().isEmpty) {
    throw const ReminderPlanError('Reminder ID cannot be empty.');
  }
  _parseTime(plan.localTime);
  _location(plan.timeZone);
  _validateRecurrence(plan.recurrence);
  final quiet = plan.quietHours;
  if (quiet != null && quiet.enabled) {
    _parseTime(quiet.start, 'Quiet-hours start');
    _parseTime(quiet.end, 'Quiet-hours end');
  }
}

bool _dateMatches(String date, ReminderRecurrence recurrence) {
  final start = recurrence.startDate, end = recurrence.endDate;
  if (recurrence.type != 'once' && recurrence.type != 'dates') {
    if (start != null && date.compareTo(start) < 0) return false;
    if (end != null && date.compareTo(end) > 0) return false;
  }
  return switch (recurrence.type) {
    'once' => date == recurrence.date,
    'dates' => recurrence.dates!.contains(date),
    'daily' =>
      _localDayDifference(start ?? date, date) % (recurrence.every ?? 1) == 0,
    'weekdays' => recurrence.weekdays!.contains(_parseDate(date).weekday),
    'interval-days' =>
      _localDayDifference(start!, date) % recurrence.every! == 0,
    'monthly' => _parseDate(date).day == recurrence.day,
    _ => false,
  };
}

({String date, String time}) _shiftOutOfQuietHours(
  String date,
  String time,
  QuietHours? quiet,
) {
  if (quiet == null || !quiet.enabled || quiet.start == quiet.end) {
    return (date: date, time: time);
  }
  final value = _parseTime(time);
  final start = _parseTime(quiet.start);
  final end = _parseTime(quiet.end);
  if (start < end) {
    return (date: date, time: value >= start && value < end ? quiet.end : time);
  }
  if (value >= start) return (date: _addLocalDays(date, 1), time: quiet.end);
  return (date: date, time: value < end ? quiet.end : time);
}

/// When a reminder set for [time] really arrives, if quiet hours move it.
String? quietArrival(String time, QuietHours? quiet) {
  final shifted = _shiftOutOfQuietHours('2000-01-01', time, quiet).time;
  return shifted == time ? null : shifted;
}

({String title, String body}) _copyFor(String kind, String? mode) {
  if ((mode ?? 'private') == 'private') {
    return (
      title: 'Selenya',
      body: 'A gentle moment to check in with yourself.',
    );
  }
  return switch (kind) {
    'medication' ||
    'contraception-pill' ||
    'contraception-ring' ||
    'contraception-patch' ||
    'contraception-injection' ||
    'contraception-iud' ||
    'contraception-implant' ||
    'prenatal-vitamin' => (
      title: 'Selenya reminder',
      body: 'It is time for a routine you scheduled.',
    ),
    'water' => (
      title: 'Selenya reminder',
      body: 'A hydration check-in is ready.',
    ),
    'sleep' => (
      title: 'Selenya reminder',
      body: 'Your wind-down check-in is ready.',
    ),
    'weight' || 'movement' => (
      title: 'Selenya reminder',
      body: 'Your wellness check-in is ready.',
    ),
    'journaling' => (
      title: 'Selenya reminder',
      body: 'A quiet reflection is ready when you are.',
    ),
    'pregnancy-week' => (
      title: 'Selenya update',
      body: 'Your weekly update is ready.',
    ),
    // This wording makes no claim about fertility, pregnancy, contraception
    // safety, test timing or the meaning of a cycle estimate.
    _ => (
      title: 'Selenya check-in',
      body: 'A check-in you scheduled is ready.',
    ),
  };
}

int _fnv1a(String value) {
  var hash = 0x811c9dc5;
  for (final unit in value.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  return hash;
}

int _notificationId(String key, Set<int> used) {
  var id = _idFloor + (_fnv1a(key) % _idRange);
  while (!used.add(id)) {
    id += 1;
    if (id >= _idFloor + _idRange) id = _idFloor;
  }
  return id;
}

String _localDateAt(DateTime instant, tz.Location zone) =>
    _dateString(_wallClock(instant.millisecondsSinceEpoch, zone));

class ReminderOccurrenceStatus {
  const ReminderOccurrenceStatus({
    required this.state,
    this.changedAt,
    this.snoozedUntil,
  });

  /// scheduled | snoozed | completed | missed
  final String state;
  final String? changedAt;
  final String? snoozedUntil;
}

/// Reads the explicit record first, otherwise classifies an elapsed occurrence
/// as missed after the grace period.
ReminderOccurrenceStatus reminderOccurrenceStatus(
  ReminderPlan plan,
  String occurrenceKey,
  DateTime scheduledFor,
  DateTime now, [
  int graceMinutes = 120,
]) {
  final record = plan.occurrenceRecords?[occurrenceKey];
  if (record != null) {
    return ReminderOccurrenceStatus(
      state: record.state,
      changedAt: record.changedAt,
      snoozedUntil: record.snoozedUntil,
    );
  }
  final deadline = scheduledFor.add(Duration(minutes: graceMinutes));
  return ReminderOccurrenceStatus(
    state: now.isAfter(deadline) ? 'missed' : 'scheduled',
  );
}

enum ReminderAction { complete, miss, snooze, reset }

/// Applies a lifecycle action without mutating the original plan. Snoozes are
/// bounded to 5 minutes–24 hours.
ReminderPlan updateReminderOccurrence(
  ReminderPlan plan,
  String occurrenceKey,
  ReminderAction action,
  DateTime changedAt, [
  num snoozeMinutes = 15,
]) {
  final records = {...?plan.occurrenceRecords};
  final changed = jsIsoString(changedAt);
  switch (action) {
    case ReminderAction.reset:
      records.remove(occurrenceKey);
    case ReminderAction.snooze:
      final minutes = math.max(5, math.min(24 * 60, jsRound(snoozeMinutes)));
      records[occurrenceKey] = ReminderOccurrenceRecord(
        state: 'snoozed',
        changedAt: changed,
        snoozedUntil: jsIsoString(changedAt.add(Duration(minutes: minutes))),
      );
    case ReminderAction.complete || ReminderAction.miss:
      records[occurrenceKey] = ReminderOccurrenceRecord(
        state: action == ReminderAction.complete ? 'completed' : 'missed',
        changedAt: changed,
      );
  }
  return plan.copyWith(occurrenceRecords: records);
}

DateTime _quietAdjustedSnooze(ReminderPlan plan, String snoozedUntil) {
  final instant = DateTime.tryParse(snoozedUntil);
  if (instant == null) {
    throw const ReminderPlanError('Snoozed time is invalid.');
  }
  final local = _wallClock(
    instant.millisecondsSinceEpoch,
    _location(plan.timeZone),
  );
  final shifted = _shiftOutOfQuietHours(
    _dateString(local),
    '${local.hour.toString().padLeft(2, '0')}:'
    '${local.minute.toString().padLeft(2, '0')}',
    plan.quietHours,
  );
  return localDateTimeToInstant(shifted.date, shifted.time, plan.timeZone);
}

/// Expands plans into a deterministic, sorted, bounded list of one-time
/// notification requests.
List<MaterializedReminderRequest> materializeReminderRequests(
  List<ReminderPlan> plans, {
  required DateTime now,
  num? horizonDays,
  num? limit,
}) {
  final horizon = math.max(
    1,
    math.min(_maxHorizonDays, jsRound(horizonDays ?? 60)),
  );
  final cap = math.max(1, math.min(_maxRequests, jsRound(limit ?? 64)));
  final fromMs = now.millisecondsSinceEpoch;
  final throughMs = fromMs + horizon * 86400000;
  final through = DateTime.fromMillisecondsSinceEpoch(throughMs, isUtc: true);
  final candidates =
      <({ReminderPlan plan, String key, String fireAt, String state})>[];

  final sortedPlans = [...plans];
  mergeSort(sortedPlans, compare: (a, b) => jsLocaleCompare(a.id, b.id));
  for (final plan in sortedPlans) {
    validateReminderPlan(plan);
    if (!plan.enabled || plan.permission != 'granted') continue;
    final zone = _location(plan.timeZone);
    final last = _addLocalDays(_localDateAt(through, zone), 1);
    for (
      var date = _addLocalDays(_localDateAt(now, zone), -1);
      date.compareTo(last) <= 0;
      date = _addLocalDays(date, 1)
    ) {
      if (!_dateMatches(date, plan.recurrence)) continue;
      final key = '${plan.id}:$date:${plan.localTime}';
      final record = plan.occurrenceRecords?[key];
      if (record?.state == 'completed' || record?.state == 'missed') continue;
      final DateTime fireAt;
      final snoozed = record?.state == 'snoozed';
      if (snoozed) {
        final until = record!.snoozedUntil;
        if (until == null || until.isEmpty) continue;
        fireAt = _quietAdjustedSnooze(plan, until);
      } else {
        final shifted = _shiftOutOfQuietHours(
          date,
          plan.localTime,
          plan.quietHours,
        );
        fireAt = localDateTimeToInstant(
          shifted.date,
          shifted.time,
          plan.timeZone,
        );
      }
      final ms = fireAt.millisecondsSinceEpoch;
      if (ms <= fromMs || ms > throughMs) continue;
      candidates.add((
        plan: plan,
        key: key,
        fireAt: jsIsoString(fireAt),
        state: snoozed ? 'snoozed' : 'scheduled',
      ));
    }
  }

  mergeSort(
    candidates,
    compare: (a, b) {
      final byTime = a.fireAt.compareTo(b.fireAt);
      if (byTime != 0) return byTime;
      final byPlan = jsLocaleCompare(a.plan.id, b.plan.id);
      return byPlan != 0 ? byPlan : jsLocaleCompare(a.key, b.key);
    },
  );
  final used = <int>{};
  return [
    for (final item in candidates.take(cap))
      () {
        final copy = _copyFor(item.plan.kind, item.plan.previewMode);
        return MaterializedReminderRequest(
          id: _notificationId(
            '${item.plan.id}|${item.key}|${item.fireAt}',
            used,
          ),
          reminderId: item.plan.id,
          occurrenceKey: item.key,
          kind: item.plan.kind,
          fireAt: item.fireAt,
          title: copy.title,
          body: copy.body,
          route: item.plan.route ?? 'today',
          state: item.state,
        );
      }(),
  ];
}

/// Daily for a plain daily reminder, weekly for one weekday, or null for what
/// the phone cannot repeat by itself.
String? _repeatOf(ReminderRecurrence recurrence) => switch (recurrence) {
  ReminderRecurrence(type: 'daily', :final every, endDate: null)
      when (every ?? 1) == 1 =>
    'daily',
  ReminderRecurrence(type: 'weekdays', :final weekdays?, endDate: null)
      when weekdays.length == 1 =>
    'weekly',
  _ => null,
};

/// What the phone should show from [now] on. A reminder with a steady rhythm
/// becomes one repeating request, so it goes on when the app stays closed.
/// Snoozes and single dates are asked for once.
List<MaterializedReminderRequest> planReminders(
  List<ReminderPlan> plans, {
  required DateTime now,
}) => [
  for (final plan in plans)
    if (plan.enabled && plan.permission == 'granted')
      ..._planOne(plan, now, _repeatOf(plan.recurrence)),
];

Iterable<MaterializedReminderRequest> _planOne(
  ReminderPlan plan,
  DateTime now,
  String? repeats,
) {
  if (repeats == null) {
    return materializeReminderRequests(
      [plan],
      now: now,
      horizonDays: _maxHorizonDays,
      limit: 8,
    );
  }
  // Nine days always hold the next turn of a weekly reminder.
  final coming = materializeReminderRequests([plan], now: now, horizonDays: 9);
  final next = coming.where((item) => item.state == 'scheduled').firstOrNull;
  return [
    ...coming.where((item) => item.state == 'snoozed'),
    if (next != null)
      MaterializedReminderRequest(
        id: _notificationId('${plan.id}|repeats', {}),
        reminderId: next.reminderId,
        occurrenceKey: next.occurrenceKey,
        kind: next.kind,
        fireAt: next.fireAt,
        title: next.title,
        body: next.body,
        route: next.route,
        state: next.state,
        repeats: repeats,
        timeZone: plan.timeZone,
      ),
  ];
}

/// Which turn of a repeating reminder was on screen at [now]. The phone repeats
/// one notification and does not say which day it was for.
String? latestOccurrenceKey(ReminderPlan plan, DateTime now) {
  final today = _localDateAt(now, _location(plan.timeZone));
  final weekdays = plan.recurrence.weekdays;
  for (var back = 0; back <= 8; back++) {
    final date = _addLocalDays(today, -back);
    if (weekdays != null && !weekdays.contains(_parseDate(date).weekday)) {
      continue;
    }
    final shifted = _shiftOutOfQuietHours(
      date,
      plan.localTime,
      plan.quietHours,
    );
    if (!localDateTimeToInstant(
      shifted.date,
      shifted.time,
      plan.timeZone,
    ).isAfter(now)) {
      return '${plan.id}:$date:${plan.localTime}';
    }
  }
  return null;
}
