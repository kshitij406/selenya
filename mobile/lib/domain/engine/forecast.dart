// The one forecast. Every screen, reminder, widget, report and the assistant
// use this, so no two of them can give different dates or miss a pause.
import '../contraception.dart';
import '../daily_log.dart';
import '../health_profile.dart';
import 'cycle.dart';
import 'cycle_forecast.dart';
import 'prediction_context.dart';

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
    // Starts come from every log, so a run that began earlier stays one period.
    final periodStarts = periodStartsFromLogs(logs).where(upToToday).toList();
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

  /// Why something is hidden, or null when nothing is.
  PredictionReason? get pause => context.reasons
      .where((reason) => reason.effect == 'suppresses')
      .firstOrNull;
}
