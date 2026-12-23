// Pregnancy dating and timeline. Port of app/src/engine/pregnancy.ts and
// app/src/engine/pregnancyDating.ts.
import 'dart:math' as math;

import 'package:collection/collection.dart';

import 'cycle.dart';

/// 40 weeks from the last menstrual period (Naegele's rule).
const int gestationDays = 280;
const int _conceptionDays = 266;
const int _day3TransferDays = 263;
const int _day5TransferDays = 261;

/// First through 13w6d, second 14w0d–27w6d, third from 28w0d.
int trimesterForWeek(int week) => week < 14
    ? 1
    : week < 28
    ? 2
    : 3;

class GestationInfo {
  const GestationInfo({
    required this.week,
    required this.dayOfWeek,
    required this.dueDate,
    required this.daysRemaining,
  });

  /// Completed weeks.
  final int week;

  /// 0–6 within the current week.
  final int dayOfWeek;
  final ISODate dueDate;
  final int daysRemaining;
  int get trimester => trimesterForWeek(week);

  Map<String, Object?> toJson() => {
    'week': week,
    'dayOfWeek': dayOfWeek,
    'dueDate': dueDate,
    'trimester': trimester,
    'daysRemaining': daysRemaining,
  };
}

GestationInfo? gestation(ISODate lmp, ISODate today) {
  final elapsed = daysBetween(lmp, today);
  if (elapsed < 0 || elapsed > gestationDays + 21) return null;
  return GestationInfo(
    week: elapsed ~/ 7,
    dayOfWeek: elapsed % 7,
    dueDate: addDays(lmp, gestationDays),
    daysRemaining: math.max(gestationDays - elapsed, 0),
  );
}

class PregnancyDatingInput {
  const PregnancyDatingInput({
    required this.method,
    required this.date,
    this.clinicianConfirmed = false,
  });

  /// clinician-edd | lmp | conception | ivf-day-3 | ivf-day-5
  final String method;

  /// The assigned due date for `clinician-edd`; otherwise the LMP, conception
  /// or embryo-transfer date.
  final ISODate date;
  final bool clinicianConfirmed;
}

const _datingMethods = {
  'clinician-edd',
  'lmp',
  'conception',
  'ivf-day-3',
  'ivf-day-5',
};

/// Whether [value] is a stored dating the app can use. A damaged file can hold
/// anything.
bool isPregnancyDating(Object? value) =>
    value is Map &&
    _datingMethods.contains(value['method']) &&
    value['inputDate'] is String &&
    isCalendarDate(value['inputDate'] as String);

class PregnancyDatingResult {
  const PregnancyDatingResult({
    required this.method,
    required this.inputDate,
    required this.estimatedDueDate,
    required this.gestationalStart,
    required this.authority,
    required this.explanation,
  });
  final String method;
  final ISODate inputDate;
  final ISODate estimatedDueDate;

  /// A synthetic gestational day zero for a consistent week/day display.
  final ISODate gestationalStart;

  /// clinician-assigned | art-derived | user-estimated
  final String authority;
  final String explanation;
  bool get provisional => authority != 'clinician-assigned';

  Map<String, Object?> toJson() => {
    'method': method,
    'inputDate': inputDate,
    'estimatedDueDate': estimatedDueDate,
    'gestationalStart': gestationalStart,
    'authority': authority,
    'provisional': provisional,
    'explanation': explanation,
  };
}

/// Resolves one dating input. A clinician-assigned due date is accepted
/// directly; calculated dates stay visibly provisional.
PregnancyDatingResult resolvePregnancyDating(PregnancyDatingInput input) {
  final (offset, authority, explanation) = switch (input.method) {
    'clinician-edd' => (
      0,
      'clinician-assigned',
      'This is the due date assigned by your clinician. Selenya uses it as the current timeline anchor.',
    ),
    'conception' => (
      _conceptionDays,
      'user-estimated',
      'This estimate adds 266 days to the conception date. A clinician may revise it using ultrasound or other records.',
    ),
    'ivf-day-3' => (
      _day3TransferDays,
      'art-derived',
      'This estimate uses the embryo transfer date and a day-3 embryo age. Your fertility clinic’s assigned due date takes precedence.',
    ),
    'ivf-day-5' => (
      _day5TransferDays,
      'art-derived',
      'This estimate uses the embryo transfer date and a day-5 embryo age. Your fertility clinic’s assigned due date takes precedence.',
    ),
    _ => (
      gestationDays,
      'user-estimated',
      'This provisional estimate adds 280 days to the first day of the last menstrual period. It assumes conventional cycle timing and may be revised clinically.',
    ),
  };
  final dueDate = addDays(input.date, offset);
  return PregnancyDatingResult(
    method: input.method,
    inputDate: input.date,
    estimatedDueDate: dueDate,
    gestationalStart: addDays(dueDate, -gestationDays),
    authority: input.clinicianConfirmed ? 'clinician-assigned' : authority,
    explanation: explanation,
  );
}

/// Picks the strongest explicitly supplied source: clinician-assigned due
/// date, clinic-confirmed ART dating, other ART dating, conception, then LMP.
PregnancyDatingResult? selectPregnancyDating(
  List<PregnancyDatingInput> inputs,
) {
  if (inputs.isEmpty) return null;
  int priority(PregnancyDatingInput input) => switch (input.method) {
    'clinician-edd' => 5,
    'ivf-day-3' || 'ivf-day-5' => input.clinicianConfirmed ? 4 : 3,
    'conception' => 2,
    _ => 1,
  };
  final sorted = [...inputs];
  mergeSort(sorted, compare: (a, b) => priority(b) - priority(a));
  return resolvePregnancyDating(sorted.first);
}

class PregnancyTimeline {
  const PregnancyTimeline({
    required this.week,
    required this.dayOfWeek,
    required this.daysRemaining,
    required this.dating,
  });
  final int week;
  final int dayOfWeek;
  final int daysRemaining;
  final PregnancyDatingResult dating;
  int get trimester => trimesterForWeek(week);

  /// Days since the due date, or 0 until then. [daysRemaining] stays at 0.
  int get daysPast => math.max(week * 7 + dayOfWeek - gestationDays, 0);
  ISODate get estimatedDueDate => dating.estimatedDueDate;

  Map<String, Object?> toJson() => {
    'week': week,
    'dayOfWeek': dayOfWeek,
    'trimester': trimester,
    'daysRemaining': daysRemaining,
    'estimatedDueDate': estimatedDueDate,
    'dating': dating.toJson(),
  };
}

PregnancyTimeline? pregnancyTimeline(
  PregnancyDatingResult dating,
  ISODate today,
) {
  final elapsed = daysBetween(dating.gestationalStart, today);
  if (elapsed < 0 || elapsed > gestationDays + 21) return null;
  return PregnancyTimeline(
    week: elapsed ~/ 7,
    dayOfWeek: elapsed % 7,
    daysRemaining: math.max(daysBetween(today, dating.estimatedDueDate), 0),
    dating: dating,
  );
}
