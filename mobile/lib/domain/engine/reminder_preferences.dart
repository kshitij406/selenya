// Reviewed reminder presets and their stored settings. Port of
// app/src/engine/reminderPreferences.ts.
import 'dart:convert';

import 'package:collection/collection.dart';

import '../daily_log.dart';
import 'cycle.dart';
import 'forecast.dart';
import 'reminders.dart';

const String reminderSettingsKey = 'reminderPlansV1';

class ReminderDefinition {
  const ReminderDefinition({
    required this.id,
    required this.label,
    required this.detail,
    required this.monogram,
    required this.cadence,
    required this.defaultTime,
    required this.kind,
    required this.route,
    required this.recurrence,
  });
  final String id;
  final String label;
  final String detail;
  final String monogram;
  final String cadence;
  final String defaultTime;
  final String kind;
  final String route;
  final ReminderRecurrence recurrence;

  JsonMap toJson() => {
    'id': id,
    'label': label,
    'detail': detail,
    'monogram': monogram,
    'cadence': cadence,
    'defaultTime': defaultTime,
    'plan': {'kind': kind, 'route': route, 'recurrence': recurrence.toJson()},
  };
}

const _daily = ReminderRecurrence(type: 'daily');

const List<ReminderDefinition> reminderDefinitions = [
  ReminderDefinition(
    id: 'cycle',
    label: 'Cycle check-in',
    detail: 'Log or review your cycle',
    monogram: 'C',
    cadence: 'Daily',
    defaultTime: '20:30',
    kind: 'period-log',
    route: 'today',
    recurrence: _daily,
  ),
  // Not in the original. Its date comes from the forecast each time reminders
  // are planned, and is not stored.
  ReminderDefinition(
    id: 'period',
    label: 'Period reminder',
    detail: 'The day before your period may start',
    monogram: 'P',
    cadence: 'Estimate',
    defaultTime: '09:00',
    kind: 'cycle-estimate',
    route: 'today',
    recurrence: ReminderRecurrence(type: 'dates', dates: []),
  ),
  ReminderDefinition(
    id: 'contraception',
    label: 'Contraception routine',
    detail: 'A private routine prompt',
    monogram: 'Rx',
    cadence: 'Daily',
    defaultTime: '09:00',
    kind: 'contraception-pill',
    route: 'today',
    recurrence: _daily,
  ),
  ReminderDefinition(
    id: 'medication',
    label: 'Medication',
    detail: 'Your scheduled routine',
    monogram: 'M',
    cadence: 'Daily',
    defaultTime: '09:00',
    kind: 'medication',
    route: 'today',
    recurrence: _daily,
  ),
  ReminderDefinition(
    id: 'bbt',
    label: 'Basal temperature',
    detail: 'Measure before getting up',
    monogram: '°',
    cadence: 'Daily',
    defaultTime: '07:00',
    kind: 'bbt',
    route: 'today',
    recurrence: _daily,
  ),
  ReminderDefinition(
    id: 'opk',
    label: 'Ovulation test',
    detail: 'Log the result you observe',
    monogram: 'O',
    cadence: 'Daily',
    defaultTime: '14:00',
    kind: 'opk',
    route: 'today',
    recurrence: _daily,
  ),
  ReminderDefinition(
    id: 'pregnancy',
    label: 'Pregnancy week',
    detail: 'Your weekly local update',
    monogram: 'W',
    cadence: 'Weekly',
    defaultTime: '09:00',
    kind: 'pregnancy-week',
    route: 'pregnancy',
    recurrence: ReminderRecurrence(type: 'weekdays', weekdays: [1]),
  ),
  ReminderDefinition(
    id: 'lifestyle',
    label: 'Lifestyle check-in',
    detail: 'Movement, sleep, water, notes',
    monogram: 'L',
    cadence: 'Daily',
    defaultTime: '20:00',
    kind: 'journaling',
    route: 'today',
    recurrence: _daily,
  ),
];

class ReminderPreferences {
  const ReminderPreferences({
    required this.privatePreviews,
    required this.quietHours,
    required this.plans,
  });
  final bool privatePreviews;
  final QuietHours quietHours;
  final List<ReminderPlan> plans;

  /// The plan behind a preset id such as `cycle`.
  ReminderPlan plan(String id) =>
      plans.firstWhere((plan) => plan.id == 'settings-$id');

  JsonMap toJson() => {
    'version': 1,
    'privatePreviews': privatePreviews,
    'quietHours': quietHours.toJson(),
    'plans': [for (final plan in plans) plan.toJson()],
  };
}

/// The day before the earliest day of the period estimate. Null when there is no
/// estimate or it is paused.
ISODate? periodReminderDate(Forecast forecast) =>
    switch (forecast.prediction.nextPeriodStart) {
      final next? => addDays(next, -forecast.prediction.uncertaintyDays - 1),
      null => null,
    };

/// Gives the period reminder its [date].
ReminderPreferences withPeriodDate(
  ReminderPreferences preferences,
  ISODate? date,
) => ReminderPreferences(
  privatePreviews: preferences.privatePreviews,
  quietHours: preferences.quietHours,
  plans: [
    for (final plan in preferences.plans)
      plan.id == 'settings-period'
          ? plan.copyWith(
              recurrence: ReminderRecurrence(type: 'dates', dates: [?date]),
            )
          : plan,
  ],
);

const Set<String> _permissions = {'not-requested', 'granted', 'denied'};

String _previewMode(bool private) => private ? 'private' : 'category';

bool _isTime(Object? value) =>
    value is String && reminderTimePattern.hasMatch(value);

ReminderPreferences defaultReminderPreferences({
  required String timeZone,
  required String startDate,
  String permission = 'not-requested',
  String? legacyTime,
}) {
  const quietHours = QuietHours(enabled: true, start: '22:00', end: '07:00');
  final migrate = _isTime(legacyTime);
  return ReminderPreferences(
    privatePreviews: true,
    quietHours: quietHours,
    plans: [
      for (final definition in reminderDefinitions)
        ReminderPlan(
          id: 'settings-${definition.id}',
          kind: definition.kind,
          enabled: migrate && definition.id == 'cycle',
          permission: permission,
          localTime: migrate && definition.id == 'cycle'
              ? legacyTime!
              : definition.defaultTime,
          timeZone: timeZone,
          recurrence: definition.recurrence.withStartDate(startDate),
          quietHours: quietHours,
          previewMode: _previewMode(true),
          route: definition.route,
        ),
    ],
  );
}

QuietHours _normalizedQuietHours(Object? value, QuietHours fallback) {
  if (value is! Map) return fallback;
  final enabled = value['enabled'];
  return QuietHours(
    enabled: enabled is bool ? enabled : fallback.enabled,
    start: _isTime(value['start']) ? value['start'] as String : fallback.start,
    end: _isTime(value['end']) ? value['end'] as String : fallback.end,
  );
}

/// Parses stored reminder settings defensively. Recurrence and kind stay tied
/// to the reviewed presets; only user-editable state is restored.
ReminderPreferences parseReminderPreferences(
  String? raw, {
  required String timeZone,
  required String startDate,
  String permission = 'not-requested',
  String? legacyTime,
}) {
  final fallback = defaultReminderPreferences(
    timeZone: timeZone,
    startDate: startDate,
    permission: permission,
    legacyTime: legacyTime,
  );
  if (raw == null || raw.isEmpty) return fallback;
  final Object? decoded;
  try {
    decoded = jsonDecode(raw);
  } on FormatException {
    return fallback;
  }
  if (decoded == null) return fallback;
  final stored = decoded is Map ? decoded : const <Object?, Object?>{};
  final previews = stored['privatePreviews'];
  final privatePreviews = previews is bool
      ? previews
      : fallback.privatePreviews;
  final quietHours = _normalizedQuietHours(
    stored['quietHours'],
    fallback.quietHours,
  );
  final plans = stored['plans'];
  final saved = plans is List ? plans.whereType<Map>().toList() : <Map>[];
  return ReminderPreferences(
    privatePreviews: privatePreviews,
    quietHours: quietHours,
    plans: [
      for (final plan in fallback.plans)
        () {
          final match = saved.firstWhereOrNull((item) => item['id'] == plan.id);
          final enabled = match?['enabled'];
          final savedPermission = match?['permission'];
          return plan.copyWith(
            enabled: enabled is bool ? enabled : null,
            permission: _permissions.contains(savedPermission)
                ? savedPermission as String
                : null,
            localTime: _isTime(match?['localTime'])
                ? match!['localTime'] as String
                : null,
            quietHours: quietHours,
            previewMode: _previewMode(privatePreviews),
            occurrenceRecords: parseOccurrenceRecords(
              match?['occurrenceRecords'],
            ),
          );
        }(),
    ],
  );
}

ReminderPreferences withReminderPermission(
  ReminderPreferences preferences,
  String permission,
) => ReminderPreferences(
  privatePreviews: preferences.privatePreviews,
  quietHours: preferences.quietHours,
  plans: [
    for (final plan in preferences.plans) plan.copyWith(permission: permission),
  ],
);

/// Applies the global privacy and quiet-hours controls to every plan.
ReminderPreferences withReminderGlobals(
  ReminderPreferences preferences, {
  bool? privatePreviews,
  QuietHours? quietHours,
}) {
  final previews = privatePreviews ?? preferences.privatePreviews;
  final quiet = quietHours ?? preferences.quietHours;
  return ReminderPreferences(
    privatePreviews: previews,
    quietHours: quiet,
    plans: [
      for (final plan in preferences.plans)
        plan.copyWith(quietHours: quiet, previewMode: _previewMode(previews)),
    ],
  );
}

ReminderPreferences updateReminderPlan(
  ReminderPreferences preferences,
  String id, {
  bool? enabled,
  String? localTime,
}) => ReminderPreferences(
  privatePreviews: preferences.privatePreviews,
  quietHours: preferences.quietHours,
  plans: [
    for (final plan in preferences.plans)
      plan.id == 'settings-$id'
          ? plan.copyWith(enabled: enabled, localTime: localTime)
          : plan,
  ],
);

/// Stores the outcome of a Complete or Snooze tap on the plan that owns it.
/// Unknown reminder ids leave the settings unchanged.
ReminderPreferences applyReminderAction(
  ReminderPreferences preferences, {
  required String reminderId,
  required String occurrenceKey,
  required ReminderAction action,
  required DateTime now,
}) => ReminderPreferences(
  privatePreviews: preferences.privatePreviews,
  quietHours: preferences.quietHours,
  plans: [
    for (final plan in preferences.plans)
      plan.id == reminderId
          ? updateReminderOccurrence(plan, occurrenceKey, action, now)
          : plan,
  ],
);

String serializeReminderPreferences(ReminderPreferences preferences) =>
    jsonEncode(preferences.toJson());
