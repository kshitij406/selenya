// Dated contraception history, and what each method does to the estimates. The
// first half is a port of the regimen part of app/src/db/schema.ts.
import 'daily_log.dart';
import 'engine/cycle.dart';
import 'engine/prediction_context.dart';
import 'taxonomy.dart';

extension type ContraceptionRegimen(JsonMap json) {
  String get id => json['id'] as String;
  String get method => json['method'] as String;
  String? get productName => json['productName'] as String?;
  ISODate get startDate => json['startDate'] as String;

  /// Unset means still active.
  ISODate? get endDate => json['endDate'] as String?;
  num? get renewalIntervalDays => json['renewalIntervalDays'] as num?;
  ISODate? get nextRenewalDate => json['nextRenewalDate'] as String?;
  String? get notes => json['notes'] as String?;
}

/// Most recently started first. Entries that start on the same day come out
/// in reverse storage order, as the original comparator does.
List<ContraceptionRegimen> sortRegimens(List<ContraceptionRegimen> entries) {
  final indexed = entries.indexed.toList()
    ..sort((a, b) {
      final byDate = b.$2.startDate.compareTo(a.$2.startDate);
      return byDate != 0 ? byDate : b.$1.compareTo(a.$1);
    });
  return [for (final (_, entry) in indexed) entry];
}

/// The regimen active on [date], if any.
ContraceptionRegimen? activeContraceptionRegimen(
  List<ContraceptionRegimen> entries,
  ISODate date,
) => entries.where((entry) => _activeOn(entry, date)).firstOrNull;

bool _activeOn(ContraceptionRegimen entry, ISODate date) {
  final end = entry.endDate;
  return entry.startDate.compareTo(date) <= 0 &&
      (end == null || end.isEmpty || end.compareTo(date) >= 0);
}

/// Whether [setupAnswer] still counts on [date]. It has no dates of its own,
/// so an entry for the same method that has started takes over from it.
bool setupMethodCounts(
  String setupAnswer,
  List<ContraceptionRegimen> entries,
  ISODate date,
) => !entries.any(
  (entry) =>
      entry.method == setupAnswer && entry.startDate.compareTo(date) <= 0,
);

/// Whether a hormonal method is in use on [date]. Which methods are hormonal
/// is the rule that setup uses.
bool hormonalOn(
  ISODate date,
  String setupAnswer,
  List<ContraceptionRegimen> entries,
) =>
    entries.any(
      (entry) =>
          isHormonalContraception(entry.method) && _activeOn(entry, date),
    ) ||
    (isHormonalContraception(setupAnswer) &&
        setupMethodCounts(setupAnswer, entries, date));

/// Shown after an emergency pill and beside an emergency coil.
const emergencyTestAdvice =
    'Take a pregnancy test if you have no normal period within 3 weeks.';

/// An entry was always chosen, so 'unknown' is an answer there.
bool _openEntry(ContraceptionRegimen entry) =>
    const {'other', 'unknown', methodNotKnown}.contains(entry.method);

/// Whether [method] is in use on [date], from an entry or from setup.
bool methodUsedOn(
  ISODate date,
  String method,
  String setupAnswer,
  List<ContraceptionRegimen> entries,
) =>
    entries.any((entry) => entry.method == method && _activeOn(entry, date)) ||
    (setupAnswer == method && setupMethodCounts(setupAnswer, entries, date));

/// Whether nobody can say what the method in use does to the cycle. An entry
/// for a known method answers the question that setup left open.
bool methodUnclearOn(
  ISODate date,
  String setupAnswer,
  List<ContraceptionRegimen> entries,
) {
  final active = entries.where((entry) => _activeOn(entry, date));
  return active.any(_openEntry) ||
      (const {'other', methodNotKnown}.contains(setupAnswer) &&
          active.isEmpty &&
          setupMethodCounts(setupAnswer, entries, date));
}

/// Whether the question was never answered, and no entry answers it.
bool methodUnansweredOn(
  ISODate date,
  String setupAnswer,
  List<ContraceptionRegimen> entries,
) =>
    setupAnswer == 'unknown' && !entries.any((entry) => _activeOn(entry, date));

/// Why fertile days are hidden from someone who did not say which method they
/// use, or null. The period estimate stays.
PredictionReason? methodNotGiven(
  ISODate date,
  String setupAnswer,
  List<ContraceptionRegimen> entries,
) {
  if (entries.any((entry) => _activeOn(entry, date))) return null;
  return switch (setupAnswer) {
    'unknown' => const PredictionReason(
      'method-unanswered',
      'suppresses',
      'Fertile days are hidden because Selenya does not know if you use '
          'contraception. $_periodMayBeWrong',
    ),
    'prefer-not-to-say' => const PredictionReason(
      'method-private',
      'suppresses',
      'Fertile days are hidden because you chose not to say if you use '
          'contraception. $_periodMayBeWrong',
    ),
    _ => null,
  };
}

const _periodMayBeWrong =
    'The period estimate may be wrong with hormonal contraception.';

/// The last day an emergency pill was logged, up to [date]. A coil fitted
/// within a week of it was the emergency method instead.
ISODate? _emergencyPillBefore(
  ISODate date,
  List<DailyLog> logs,
  List<ContraceptionRegimen> entries,
) {
  ISODate? last;
  for (final log in logs) {
    if (!(log.events?.contains(emergencyContraceptionEvent) ?? false) ||
        log.date.compareTo(date) > 0 ||
        (last != null && log.date.compareTo(last) <= 0) ||
        entries.any(
          (entry) =>
              const {emergencyCoil, 'copper-iud'}.contains(entry.method) &&
              daysBetween(log.date, entry.startDate).abs() <= 7,
        )) {
      continue;
    }
    last = log.date;
  }
  return last;
}

/// Why contraception stops every estimate on [today], or null.
PredictionReason? contraceptionPause(
  ISODate today,
  String setupAnswer,
  List<ContraceptionRegimen> entries,
  List<DailyLog> logs,
  List<ISODate> periodStarts,
) {
  int startsAfter(ISODate date) =>
      periodStarts.where((start) => start.compareTo(date) > 0).length;

  final pill = _emergencyPillBefore(today, logs, entries);
  if (pill != null && startsAfter(pill) == 0) {
    return const PredictionReason(
      'emergency-pill',
      'suppresses',
      'You logged emergency contraception. Your next period may come early or '
          'late. $emergencyTestAdvice Estimates start again when your next '
          'period is logged.',
    );
  }

  ISODate? lastInjection;
  for (final entry in entries) {
    final end = entry.endDate ?? '';
    if (entry.method == 'injection' &&
        end.isNotEmpty &&
        end.compareTo(today) < 0 &&
        (lastInjection == null || end.compareTo(lastInjection) > 0)) {
      lastInjection = end;
    }
  }
  if (lastInjection != null &&
      !entries.any(
        (entry) => entry.method == 'injection' && _activeOn(entry, today),
      ) &&
      startsAfter(lastInjection) < 3) {
    return const PredictionReason(
      'injection-ended',
      'suppresses',
      'You stopped the injection. Periods and fertility can take up to a year '
          'to return, but pregnancy is possible before that. Estimates start '
          'again after three periods are logged.',
    );
  }

  if (methodUnclearOn(today, setupAnswer, entries)) {
    return const PredictionReason(
      'method-unclear',
      'suppresses',
      'Selenya does not know which contraception you use, and some methods '
          'change periods and ovulation. Choose your method in Medicine to see '
          'estimates.',
    );
  }
  return null;
}

/// Fertile days are not useful after sterilization. Periods go on.
const sterilizationReason = PredictionReason(
  'sterilization',
  'suppresses',
  'Fertile days are hidden because of sterilization. You can show them in '
      'Medicine.',
);
