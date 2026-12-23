// The one forecast. Every screen, reminder, widget, report and the assistant
// use this, so no two of them can give different dates or miss a pause.
import '../contraception.dart';
import '../daily_log.dart';
import '../health_profile.dart';
import '../pregnancy_end.dart';
import 'cycle.dart';
import 'cycle_forecast.dart';
import 'day_safety.dart';
import 'prediction_context.dart';

/// Estimates return after this many period starts: two whole cycles.
const _startsToResume = 3;

/// Why nothing can be estimated on [today] although periods are logged.
PredictionReason? _pauseOn(
  ISODate today,
  List<DailyLog> logs,
  HealthProfile profile,
  List<ISODate> periodStarts,
) {
  bool resumedSince(ISODate date) =>
      periodStarts.where((start) => start.compareTo(date) > 0).length >=
      _startsToResume;
  final ended = endedPregnancy(profile);
  if (ended != null && ended.paused) {
    return const PredictionReason(
      'pregnancy-ended',
      'suppresses',
      'Predictions are off until you turn them on.',
    );
  }
  if (ended != null && !resumedSince(ended.date)) {
    return const PredictionReason(
      'recent-pregnancy',
      'suppresses',
      'Bleeding after a pregnancy is not always a period, and cycles can take '
          'time to return. Estimates start again after three periods are '
          'logged.',
    );
  }
  final test = positiveTestBefore(today, logs);
  if (test != null &&
      (ended == null || test.compareTo(ended.date) > 0) &&
      !resumedSince(test)) {
    return const PredictionReason(
      'positive-test',
      'suppresses',
      'You logged a positive or faint pregnancy test. Estimates start again '
          'after a negative test, or after three more periods.',
    );
  }
  // Setup asks about a recent birth without its date. The day of the answer is
  // the nearest thing to it.
  final answered = profile.createdAt.split('T').first;
  if (profile.conditions.contains('postpartum') &&
      !(isCalendarDate(answered) && resumedSince(addDays(answered, -1)))) {
    return const PredictionReason(
      'recent-birth',
      'suppresses',
      'You said that you gave birth recently. Bleeding after a birth is not a '
          'period, and cycles can take time to return. Estimates start again '
          'after three periods are logged.',
    );
  }
  return null;
}

class Forecast {
  const Forecast._({
    required this.today,
    required this.periodStarts,
    required this.ovulations,
    required this.context,
    required this.diagnostics,
  });

  /// [logs] is the whole history. Days after [today] do not count.
  factory Forecast({
    required ISODate today,
    required List<DailyLog> logs,
    required HealthProfile profile,
    required List<ContraceptionRegimen> regimens,
  }) {
    bool upToToday(ISODate date) => date.compareTo(today) <= 0;
    final periodStarts = periodStartsFromLogs(logs, today: today);
    final ovulations = ovulationsFromLogs(logs).where(upToToday).toList();
    final recentStart = addDays(today, -27);
    final forecast = buildCycleForecast(
      EngineInput(
        periodStarts: periodStarts,
        ovulations: ovulations,
        today: today,
      ),
      CycleForecastOptions(
        baselineCycleLength: profile.cycle.typicalCycleLength,
        positiveOpkDates: [
          for (final log in logs)
            if (log.opk == 'positive' &&
                upToToday(log.date) &&
                log.date.compareTo(recentStart) >= 0)
              log.date,
        ],
        bbtShiftDates: ovulations,
      ),
    );
    return Forecast._(
      today: today,
      periodStarts: periodStarts,
      ovulations: ovulations,
      context: applyPredictionContext(
        forecast.prediction,
        profile,
        completedCycles: forecast.diagnostics.completedCycleCount,
        bbtShiftEstimateCount: ovulations.length,
        positiveOpkThisCycle: forecast.diagnostics.evidence.any(
          (item) => item.kind == ForecastEvidenceKind.opkSuggestive,
        ),
        hormonal: hormonalOn(
          today,
          profile.reproductive.contraception,
          regimens,
        ),
        pause: _pauseOn(today, logs, profile, periodStarts),
      ),
      diagnostics: forecast.diagnostics,
    );
  }

  final ISODate today;

  /// Up to [today], the oldest first.
  final List<ISODate> periodStarts;
  final List<ISODate> ovulations;
  final PersonalizedPrediction context;
  final CycleForecastDiagnostics diagnostics;

  Prediction get prediction => context.prediction;

  /// Every day that may be fertile when the period comes as early or as late as
  /// its estimate says. Null when fertile days are hidden or unknown.
  DateWindow? get fertileRange {
    final range = diagnostics.fertileWindowRange;
    if (prediction.fertileWindow == null || range == null) return null;
    final extra =
        prediction.uncertaintyDays -
        daysBetween(
          diagnostics.periodWindow!.start,
          prediction.nextPeriodStart!,
        );
    final start = addDays(range.start, -extra);
    final cycleStart = periodStarts.last;
    return DateWindow(
      start: start.compareTo(cycleStart) < 0 ? cycleStart : start,
      end: addDays(range.end, extra),
    );
  }

  /// Why something is hidden, or null when nothing is.
  PredictionReason? get pause => context.reasons
      .where((reason) => reason.effect == 'suppresses')
      .firstOrNull;
}
