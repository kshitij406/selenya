// What Today shows for one day. Port of the data half of
// app/src/screens/Today.tsx.
import '../../app/providers.dart' show storedPregnancyDating;
import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/cycle_forecast.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/perimenopause.dart';
import '../../domain/engine/prediction_context.dart';
import '../../domain/engine/pregnancy.dart';
import '../../domain/engine/safety.dart';
import '../../domain/health_profile.dart';

const Map<String, String> pregnancyDatingLabels = {
  'clinician-edd': 'clinician-assigned due date',
  'lmp': 'last-period date',
  'conception': 'conception date',
  'ivf-day-3': 'day-3 embryo transfer',
  'ivf-day-5': 'day-5 embryo transfer',
};

/// How certain the app is about pregnancy, for the safety rules.
String pregnancySafetyStatus(HealthProfile profile, String? pregnancyTest) =>
    profile.primaryGoal == 'pregnancy' ||
        profile.reproductive.pregnancyDating != null
    ? 'confirmed'
    : pregnancyTest == 'positive' || pregnancyTest == 'faint'
    ? 'possible'
    : 'none';

class TodayModel {
  TodayModel._({
    required this.date,
    required this.goal,
    required this.log,
    required this.context,
    required this.diagnostics,
    required this.pregnancy,
    required this.periScore,
    required this.patterns,
    required this.safety,
  });

  factory TodayModel({
    required ISODate date,
    required List<DailyLog> logs,
    required HealthProfile profile,
    required Map<String, String> settings,
  }) {
    final history = [
      for (final log in logs)
        if (log.date.compareTo(date) <= 0) log,
    ];
    bool upToDate(ISODate other) => other.compareTo(date) <= 0;
    // Starts come from every log, so a run that began earlier stays one period.
    final periodStarts = periodStartsFromLogs(logs).where(upToDate).toList();
    final ovulations = ovulationsFromLogs(logs).where(upToDate).toList();
    final recentStart = addDays(date, -27);
    final recent = [
      for (final log in history)
        if (log.date.compareTo(recentStart) >= 0) log,
    ];
    final forecast = buildCycleForecast(
      EngineInput(
        periodStarts: periodStarts,
        ovulations: ovulations,
        today: date,
      ),
      CycleForecastOptions(
        baselineCycleLength: profile.cycle.typicalCycleLength,
        positiveOpkDates: [
          for (final log in recent)
            if (log.opk == 'positive') log.date,
        ],
        bbtShiftDates: ovulations,
      ),
    );
    final dating = storedPregnancyDating(profile, settings);
    final log = history.where((log) => log.date == date).firstOrNull;
    return TodayModel._(
      date: date,
      goal: profile.primaryGoal,
      log: log,
      context: applyPredictionContext(
        forecast.prediction,
        profile,
        completedCycles: forecast.diagnostics.completedCycleCount,
        bbtShiftEstimateCount: ovulations.length,
        positiveOpkThisCycle: forecast.diagnostics.evidence.any(
          (item) => item.kind == ForecastEvidenceKind.opkSuggestive,
        ),
      ),
      diagnostics: forecast.diagnostics,
      pregnancy: dating == null ? null : pregnancyTimeline(dating, date),
      periScore: periWindowSummary(recent, date).score,
      patterns: analyzePatterns(history, periodStarts),
      safety: evaluateSafetyTriage(
        buildSafetyTriageInput(
          log?.safetyCheckIn,
          pregnancyStatus: pregnancySafetyStatus(profile, log?.pregnancyTest),
        ),
      ),
    );
  }

  final ISODate date;
  final String goal;
  final DailyLog? log;
  final PersonalizedPrediction context;
  final CycleForecastDiagnostics diagnostics;
  final PregnancyTimeline? pregnancy;
  final int periScore;
  final List<PatternInsight> patterns;
  final SafetyTriageResult safety;

  Prediction get prediction => context.prediction;

  int? get daysToOvulation => prediction.ovulationDate == null
      ? null
      : daysBetween(date, prediction.ovulationDate!);

  bool get fertileSoon => switch (daysToOvulation) {
    final days? => days >= 0 && days <= 5,
    null => false,
  };

  /// Days past the upper end of the period estimate, or 0.
  int get daysLate => periodTimingStatus(
    date,
    prediction.nextPeriodStart,
    prediction.uncertaintyDays,
  ).daysBeyondWindow;

  /// What to say when there is no period to count from.
  ({String title, String body}) get startNotice {
    // An old period start tells how long tracking lapsed, not where the cycle
    // is, so ask for a fresh date instead of counting across the gap.
    if (diagnostics.stale) {
      return (
        title: 'Let’s pick this back up',
        body: 'It has been a while since a period was logged, so Selenya paused its estimates. Add your most recent period to restart them.',
      );
    }
    if (goal == 'peri') {
      return (
        title: 'Notice the pattern',
        body: 'Cycle timing and the symptoms you choose to log are summarized privately.',
      );
    }
    return (
      title: 'Start with your dates',
      body: 'Add two period starts to unlock a personal estimate and uncertainty range.',
    );
  }

  String get predictionBasis => switch (context.evidenceMode) {
    PredictionEvidenceMode.suppressed =>
      'Some forecasts are responsibly paused',
    PredictionEvidenceMode.insufficient => 'Waiting for real cycle history',
    PredictionEvidenceMode.baselineCalendar =>
      'Broad calendar starting estimate',
    PredictionEvidenceMode.cycleHistoryPlusSignals =>
      'Cycle history with retrospective signals',
    PredictionEvidenceMode.cycleHistory => 'Personal cycle history',
  };
}

/// How much a day's log holds, for the pregnancy mode tile.
({int count, String detail}) loggedSignals(DailyLog? log) {
  const nothing = 'No check-in recorded for this date';
  if (log == null) return (count: 0, detail: nothing);
  String spaced(String id) => id.replaceAll('-', ' ');
  final named = [
    ...?log.symptoms,
    ...?log.moods,
    if (log.flow case final flow?) '$flow flow',
    if (log.discharge case final discharge?)
      '${discharge.replaceFirst('-', ' ')} discharge',
    if (log.opk case final opk?) '$opk ovulation test',
    ...intimacyEventsOf(log).map(spaced),
  ];
  final structured =
      (log.digestion?.length ?? 0) +
      (log.activities?.length ?? 0) +
      (log.lifestyle?.length ?? 0);
  final others = [
    log.checkInComplete == true,
    log.bbt != null,
    log.pregnancyTest != null,
    log.weightKg != null,
    log.waterMl != null,
    log.sleepMinutes != null,
    log.steps != null,
    log.notes?.trim().isNotEmpty ?? false,
  ].where((present) => present).length;
  final count =
      named.length +
      others +
      (structured > 0 ? structured : log.events?.length ?? 0);
  return (
    count: count,
    detail: named.isNotEmpty
        ? named.take(2).join(' · ')
        : log.checkInComplete == true && count == 1
        ? 'Check-in marked complete'
        : count > 0
        ? 'Measurements or notes recorded'
        : nothing,
  );
}
