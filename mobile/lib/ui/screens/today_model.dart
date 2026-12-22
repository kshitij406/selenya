// What Today shows for one day. Port of the data half of
// app/src/screens/Today.tsx.
import '../../app/providers.dart' show storedPregnancyDating;
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/cycle_forecast.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/perimenopause.dart';
import '../../domain/engine/prediction_context.dart';
import '../../domain/engine/pregnancy.dart';
import '../../domain/engine/safety.dart';
import '../../domain/health_profile.dart';

enum HeroTone { period, ovulation, fertile, cycle, peri, empty }

typedef PhaseHero = ({
  HeroTone tone,
  String eyebrow,
  String title,
  String body,
});

enum InsightTone { rose, teal, blue }

/// Where a tile leads: a report, the conception guide or the log sheet.
enum InsightAction { cycle, ttc, symptoms }

typedef DailyInsight = ({
  String eyebrow,
  String value,
  String detail,
  InsightTone tone,
  InsightAction action,
});

const Map<String, String> pregnancyDatingLabels = {
  'clinician-edd': 'clinician-assigned due date',
  'lmp': 'last-period date',
  'conception': 'conception date',
  'ivf-day-3': 'day-3 embryo transfer',
  'ivf-day-5': 'day-5 embryo transfer',
};

String _days(int count) => '$count ${count == 1 ? 'day' : 'days'}';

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

  PhaseHero get hero {
    final cycleDay = prediction.cycleDay;
    final toOvulation = daysToOvulation;
    // An old period start tells how long tracking lapsed, not where the cycle
    // is, so ask for a fresh date instead of counting across the gap.
    if (diagnostics.stale) {
      return (
        tone: HeroTone.empty,
        eyebrow: 'Your cycle',
        title: 'Let’s pick this back up',
        body: 'It has been a while since a period was logged, so Selenya paused its estimates. Add your most recent period to restart them.',
      );
    }
    if (cycleDay != null && cycleDay <= 5) {
      return (
        tone: HeroTone.period,
        eyebrow: 'Period:',
        title: 'Day $cycleDay',
        body: 'Your period day, based on the flow dates you logged.',
      );
    }
    if (toOvulation == 0) {
      return (
        tone: HeroTone.ovulation,
        eyebrow: 'Estimated today',
        title: 'Ovulation may be today',
        body:
            'A calendar estimate with an uncertainty window of about ±${prediction.uncertaintyDays} days.',
      );
    }
    if (toOvulation != null && toOvulation > 0 && toOvulation <= 5) {
      return (
        tone: HeroTone.fertile,
        eyebrow: 'Estimated fertile window',
        title: 'Ovulation in ${_days(toOvulation)}',
        body: 'Logging discharge, ovulation tests, and temperature can add useful context.',
      );
    }
    if (goal == 'peri') {
      return (
        tone: HeroTone.peri,
        eyebrow: 'Midlife tracking',
        title: cycleDay != null ? 'Cycle day $cycleDay' : 'Notice the pattern',
        body: 'Cycle timing and the symptoms you choose to log are summarized privately.',
      );
    }
    if (cycleDay != null) {
      return (
        tone: HeroTone.cycle,
        eyebrow: goal == 'ttc' ? 'Trying to conceive' : 'Your cycle',
        title: 'Cycle day $cycleDay',
        body: 'A simple day count from the first day of your most recent logged period.',
      );
    }
    return (
      tone: HeroTone.empty,
      eyebrow: 'Your cycle',
      title: 'Start with your dates',
      body: 'Add two period starts to unlock a personal estimate and uncertainty range.',
    );
  }

  /// The line on the hero's button, or null when there is no estimate.
  String? get estimate {
    final toOvulation = daysToOvulation;
    final String? text;
    if (goal == 'ttc' && toOvulation != null && toOvulation >= 0) {
      text = 'Ovulation estimated in ${_days(toOvulation)}';
    } else if (prediction.nextPeriodStart case final next?) {
      final days = daysBetween(date, next);
      // Past the estimate, say how far; "in 0 days" would read as today.
      text = days > 0
          ? 'Next period estimated in ${_days(days)}'
          : days == 0
          ? 'Next period estimated today'
          : 'Estimated period was ${_days(-days)} ago';
    } else {
      return null;
    }
    return prediction.source == PredictionSource.baseline
        ? '$text · starting-length estimate'
        : '$text · ±${prediction.uncertaintyDays} days';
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

  CyclePhase? get _estimatedPhase {
    final cycleDay = prediction.cycleDay;
    final toOvulation = daysToOvulation;
    if (cycleDay == null) return null;
    if (cycleDay <= 5) return CyclePhase.menstrual;
    if (toOvulation == null) return null;
    if (toOvulation > 2) return CyclePhase.follicular;
    return toOvulation >= -1 ? CyclePhase.ovulatory : CyclePhase.luteal;
  }

  PatternInsight? get _expectedPattern {
    final cycleDay = prediction.cycleDay;
    if (cycleDay == null) return null;
    final cluster = patterns
        .where(
          (pattern) => switch (pattern.evidence.cycleDayRange) {
            final range? =>
              pattern.kind == PatternKind.cycleDayCluster &&
                  cycleDay >= range.start &&
                  cycleDay <= range.end,
            null => false,
          },
        )
        .firstOrNull;
    if (cluster != null) return cluster;
    final phase = _estimatedPhase;
    return phase == null
        ? null
        : patterns
              .where(
                (pattern) =>
                    pattern.kind == PatternKind.phaseAssociation &&
                    pattern.evidence.phase == phase,
              )
              .firstOrNull;
  }

  /// The tiles below the hero. [locale] formats the dates in them.
  List<DailyInsight> insights([String? locale]) {
    final timingAction = goal == 'ttc'
        ? InsightAction.ttc
        : InsightAction.cycle;
    final window = prediction.fertileWindow;
    final DailyInsight fertility;
    if (window != null) {
      final before = date.compareTo(window.start) < 0;
      final inside = !before && date.compareTo(window.end) <= 0;
      fertility = (
        eyebrow: 'Fertility timing',
        value: inside
            ? 'Inside estimate'
            : before
            ? 'Starts in ${daysBetween(date, window.start)}d'
            : 'Outside estimate',
        detail:
            '${formatShort(window.start, locale)}–${formatShort(window.end, locale)} calendar estimate · not contraception',
        tone: InsightTone.rose,
        action: timingAction,
      );
    } else {
      fertility = (
        eyebrow: 'Fertility timing',
        value: 'Not available',
        detail:
            context.reasons.any(
              (reason) => reason.code == 'hormonal-contraception',
            )
            ? 'Hidden in a hormonal-contraception context · not contraception guidance'
            : 'More eligible cycle history is needed · not contraception',
        tone: InsightTone.rose,
        action: timingAction,
      );
    }
    final pattern = _expectedPattern;
    final cycleDay = prediction.cycleDay;
    return [
      fertility,
      pattern != null
          ? (
              eyebrow: 'Symptoms to expect?',
              value: pattern.signal,
              detail:
                  '${pattern.evidence.occurrences} complete check-ins · ${pattern.evidence.cyclesObserved} cycles · association only',
              tone: InsightTone.teal,
              action: InsightAction.cycle,
            )
          : (
              eyebrow: 'Symptoms to expect?',
              value: 'No pattern yet',
              detail: 'Complete check-ins across at least 2 cycles to build personal evidence',
              tone: InsightTone.teal,
              action: InsightAction.symptoms,
            ),
      (
        eyebrow: cycleDay != null && cycleDay <= 5
            ? 'Period position'
            : 'Cycle position',
        value: cycleDay != null ? 'Day $cycleDay' : 'Needs dates',
        detail: cycleDay != null
            ? 'Counted from your most recent logged period start'
            : 'Log a period start to calculate this',
        tone: InsightTone.blue,
        action: InsightAction.cycle,
      ),
    ];
  }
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
