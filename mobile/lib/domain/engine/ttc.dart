// Trying-to-conceive guides. Port of app/src/engine/ttc.ts.
import 'package:collection/collection.dart';

import '../daily_log.dart';
import '../js_math.dart';
import 'cycle.dart';
import 'prediction_context.dart';

enum FertilityBand {
  unknown('unknown'),
  lowerEstimate('lower-estimate'),
  possible('possible'),
  higher('higher');

  const FertilityBand(this.id);
  final String id;
}

class FertilityDayGuide {
  const FertilityDayGuide({
    required this.band,
    required this.label,
    required this.relativeDay,
    required this.rationale,
  });
  final FertilityBand band;
  final String label;
  final int? relativeDay;
  final String rationale;

  Map<String, Object?> toJson() => {
    'band': band.id,
    'label': label,
    'relativeDay': relativeDay,
    'rationale': rationale,
  };
}

class PregnancyTestPlan {
  const PregnancyTestPlan({
    required this.expectedPeriodDate,
    required this.suggestedDate,
    required this.status,
    required this.message,
  });
  final ISODate? expectedPeriodDate;
  final ISODate? suggestedDate;

  /// unknown | wait | test-window
  final String status;
  final String message;

  Map<String, Object?> toJson() => {
    'expectedPeriodDate': expectedPeriodDate,
    'suggestedDate': suggestedDate,
    'status': status,
    'message': message,
  };
}

class BbtSummary {
  const BbtSummary({
    required this.readingsLast30Days,
    required this.shiftEstimateDates,
    required this.status,
    required this.explanation,
  });
  final int readingsLast30Days;
  final List<ISODate> shiftEstimateDates;

  /// not-started | building-baseline | no-sustained-shift | shift-found
  final String status;
  final String explanation;

  int get trackingCoverage => jsRound((readingsLast30Days / 30) * 100);
  ISODate? get latestShiftEstimate => shiftEstimateDates.lastOrNull;

  Map<String, Object?> toJson() => {
    'readingsLast30Days': readingsLast30Days,
    'trackingCoverage': trackingCoverage,
    'shiftEstimateDates': shiftEstimateDates,
    'latestShiftEstimate': latestShiftEstimate,
    'status': status,
    'explanation': explanation,
  };
}

class OpkSummary {
  const OpkSummary({
    required this.testsThisCycle,
    required this.latestPositiveDate,
    required this.likelyWindow,
    required this.explanation,
  });
  final int testsThisCycle;
  final ISODate? latestPositiveDate;
  final DateWindow? likelyWindow;
  final String explanation;

  Map<String, Object?> toJson() => {
    'testsThisCycle': testsThisCycle,
    'latestPositiveDate': latestPositiveDate,
    'likelyWindow': likelyWindow?.toJson(),
    'explanation': explanation,
  };
}

class TtcOverview {
  const TtcOverview({
    required this.day,
    required this.testPlan,
    required this.bbt,
    required this.opk,
    required this.fertileWindowSexDays,
    required this.prenatalVitaminDaysLast14,
  });
  final FertilityDayGuide day;
  final PregnancyTestPlan testPlan;
  final BbtSummary bbt;
  final OpkSummary opk;
  final int fertileWindowSexDays;
  final int prenatalVitaminDaysLast14;

  List<String> get notes => const [
    'Fertility dates are estimates, even with regular cycles.',
    'BBT can support an ovulation estimate after the shift; OPKs can suggest an approaching surge.',
    'This view is educational and cannot confirm ovulation, pregnancy, or infertility.',
  ];

  Map<String, Object?> toJson() => {
    'day': day.toJson(),
    'testPlan': testPlan.toJson(),
    'bbt': bbt.toJson(),
    'opk': opk.toJson(),
    'fertileWindowSexDays': fertileWindowSexDays,
    'prenatalVitaminDaysLast14': prenatalVitaminDaysLast14,
    'notes': notes,
  };
}

bool _within(ISODate date, ISODate start, ISODate end) {
  final epoch = toEpochDay(date);
  return epoch >= toEpochDay(start) && epoch <= toEpochDay(end);
}

/// A qualitative calendar guide. It never gives a numeric chance of
/// conception, because a calendar cannot know whether ovulation occurred.
FertilityDayGuide fertilityDayGuide(ISODate date, Prediction prediction) {
  final ovulation = prediction.ovulationDate;
  final window = prediction.fertileWindow;
  if (ovulation == null || window == null) {
    return const FertilityDayGuide(
      band: FertilityBand.unknown,
      label: 'More data needed',
      relativeDay: null,
      rationale:
          'Selenya needs enough cycle history to estimate an ovulation window.',
    );
  }

  final relativeDay = daysBetween(ovulation, date);
  if (!_within(date, window.start, window.end)) {
    return FertilityDayGuide(
      band: FertilityBand.lowerEstimate,
      label: 'Outside the estimated window',
      relativeDay: relativeDay,
      rationale: 'This date sits outside the six-day calendar estimate. Ovulation can move, so this does not mean pregnancy is impossible.',
    );
  }
  if (relativeDay >= -3 && relativeDay <= 0) {
    return FertilityDayGuide(
      band: FertilityBand.higher,
      label: 'Higher-fertility estimate',
      relativeDay: relativeDay,
      rationale: 'This date is close to estimated ovulation. The estimate becomes more useful when paired with OPK or sustained BBT data.',
    );
  }
  return FertilityDayGuide(
    band: FertilityBand.possible,
    label: 'Within the estimated window',
    relativeDay: relativeDay,
    rationale: 'This date is inside the calendar window, but the exact timing of ovulation can vary from cycle to cycle.',
  );
}

/// What the calendar alone would get wrong: a recent positive test, and a day
/// close to the six drawn ones.
FertilityDayGuide? _signalGuide(
  ISODate today,
  Prediction prediction,
  List<DailyLog> logs,
  DateWindow? range,
) {
  final ovulation = prediction.ovulationDate;
  final relativeDay = ovulation == null ? null : daysBetween(ovulation, today);
  if (logs.any(
    (log) =>
        log.opk == 'positive' && _within(log.date, addDays(today, -2), today),
  )) {
    return FertilityDayGuide(
      band: FertilityBand.higher,
      label: 'Positive test: higher-fertility estimate',
      relativeDay: relativeDay,
      rationale: 'You logged a positive ovulation test in the last two days. It suggests that ovulation may be near, whatever the calendar says. It does not confirm that ovulation happens.',
    );
  }
  final window = prediction.fertileWindow;
  if (range != null &&
      window != null &&
      _within(today, range.start, range.end) &&
      !_within(today, window.start, window.end)) {
    return FertilityDayGuide(
      band: FertilityBand.possible,
      label: 'Within the wider estimate',
      relativeDay: relativeDay,
      rationale: 'This date is not one of the six most likely days, but ovulation can move, so it may be fertile too.',
    );
  }
  return null;
}

/// Plans dates without interpreting a test result. "Suggested" means on or
/// after the expected period (or 14 days after an ovulation estimate when no
/// period estimate exists).
PregnancyTestPlan pregnancyTestPlan(
  ISODate today,
  ISODate? ovulationDate,
  ISODate? nextPeriodStart,
) {
  final candidate =
      nextPeriodStart ??
      (ovulationDate == null ? null : addDays(ovulationDate, 14));
  if (candidate == null) {
    return const PregnancyTestPlan(
      expectedPeriodDate: null,
      suggestedDate: null,
      status: 'unknown',
      message: 'There is not enough cycle information to place a test on the calendar yet.',
    );
  }
  // A marker derived from a stale estimate would announce a test window from
  // months-old evidence, so it is withheld.
  if (!isForecastAnchorLive(candidate, today, 0)) {
    return const PregnancyTestPlan(
      expectedPeriodDate: null,
      suggestedDate: null,
      status: 'unknown',
      message: 'The last cycle estimate is too old to place a test on the calendar. Log a recent period to refresh it.',
    );
  }
  final early = toEpochDay(today) < toEpochDay(candidate);
  return PregnancyTestPlan(
    expectedPeriodDate: nextPeriodStart,
    suggestedDate: candidate,
    status: early ? 'wait' : 'test-window',
    message: early
        ? 'Testing now may be too early for this estimate. The expected-period '
              'marker is $candidate. Follow your test\'s instructions if they '
              'differ.'
        : 'You are at or beyond the expected-period marker. Follow the test instructions and contact a clinician about concerning symptoms or repeated uncertainty.',
  );
}

BbtSummary summarizeBbt(List<DailyLog> logs, ISODate today) {
  final windowStart = addDays(today, -29);
  final readings = [
    for (final log in logs)
      if (log.bbt != null && _within(log.date, windowStart, today))
        TemperatureReading(date: log.date, bbt: log.bbt!),
  ];
  final shifts = detectBbtShiftEstimates(readings);
  final (status, explanation) = readings.isEmpty
      ? ('not-started', 'No temperatures are logged in the past 30 days.')
      : readings.length < 7
      ? (
          'building-baseline',
          'A few more readings are needed before Selenya can look for a sustained rise against your own baseline.',
        )
      : shifts.isNotEmpty
      ? (
          'shift-found',
          'Three higher readings followed your recent baseline; BBT supports ovulation only in retrospect.',
        )
      : (
          'no-sustained-shift',
          'No conservative three-reading temperature shift was found in this window. Missing or irregular readings can hide a shift.',
        );
  return BbtSummary(
    readingsLast30Days: readings.length,
    shiftEstimateDates: shifts,
    status: status,
    explanation: explanation,
  );
}

OpkSummary summarizeOpk(List<DailyLog> logs, ISODate? currentCycleStart) {
  final tests = logs
      .where(
        (log) =>
            (log.opk?.isNotEmpty ?? false) &&
            (currentCycleStart == null ||
                toEpochDay(log.date) >= toEpochDay(currentCycleStart)),
      )
      .toList();
  mergeSort(tests, compare: (a, b) => a.date.compareTo(b.date));
  final latest = tests.where((log) => log.opk == 'positive').lastOrNull?.date;
  return OpkSummary(
    testsThisCycle: tests.length,
    latestPositiveDate: latest,
    likelyWindow: latest == null
        ? null
        : DateWindow(start: latest, end: addDays(latest, 2)),
    explanation: latest != null
        ? 'A positive OPK detects an LH rise and can suggest ovulation may follow soon; it does not confirm that ovulation happened.'
        : tests.isNotEmpty
        ? 'No positive OPK is logged in this cycle. A missed surge or an anovulatory cycle cannot be distinguished here.'
        : 'No OPKs are logged in this cycle.',
  );
}

TtcOverview buildTtcOverview(
  ISODate today,
  Prediction prediction,
  List<DailyLog> logs, {
  PredictionReason? pause,
  DateWindow? range,
}) {
  final currentCycleStart = periodStartsFromLogs(logs, today: today).lastOrNull;
  final window = prediction.fertileWindow;
  final sexDays = window == null
      ? 0
      : logs
            .where(
              (log) =>
                  hasLoggedSex(log) &&
                  _within(log.date, window.start, window.end),
            )
            .map((log) => log.date)
            .toSet()
            .length;
  final prenatalStart = addDays(today, -13);
  final prenatalDays = logs
      .where(
        (log) =>
            (log.events?.contains('Prenatal vitamin') ?? false) &&
            _within(log.date, prenatalStart, today),
      )
      .map((log) => log.date)
      .toSet()
      .length;
  return TtcOverview(
    day: pause == null
        ? _signalGuide(today, prediction, logs, range) ??
              fertilityDayGuide(today, prediction)
        : FertilityDayGuide(
            band: FertilityBand.unknown,
            label:
                const {
                  'hormonal-contraception',
                  'sterilization',
                  'method-unanswered',
                  'method-private',
                }.contains(pause.code)
                ? 'Estimates are hidden'
                : 'Estimates are paused',
            relativeDay: null,
            rationale: pause.message,
          ),
    testPlan: pregnancyTestPlan(
      today,
      prediction.ovulationDate,
      prediction.nextPeriodStart,
    ),
    bbt: summarizeBbt(logs, today),
    opk: summarizeOpk(logs, currentCycleStart),
    fertileWindowSexDays: sexDays,
    prenatalVitaminDaysLast14: prenatalDays,
  );
}
