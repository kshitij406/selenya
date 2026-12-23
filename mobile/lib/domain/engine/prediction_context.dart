// Decides whether a raw cycle estimate is appropriate to show, and how wide.
// Port of app/src/engine/predictionContext.ts.
import 'dart:math' as math;

import '../health_profile.dart';
import '../js_math.dart';
import 'cycle.dart';

enum PredictionEvidenceMode {
  suppressed('suppressed'),
  insufficient('insufficient'),
  baselineCalendar('baseline-calendar'),
  cycleHistory('cycle-history'),
  cycleHistoryPlusSignals('cycle-history-plus-signals');

  const PredictionEvidenceMode(this.id);
  final String id;
}

class PredictionReason {
  const PredictionReason(this.code, this.effect, this.message);
  final String code;

  /// suppresses | widens | limits | supports
  final String effect;
  final String message;

  Map<String, Object?> toJson() => {
    'code': code,
    'effect': effect,
    'message': message,
  };
}

class PersonalizedPrediction {
  const PersonalizedPrediction({
    required this.prediction,
    required this.periodForecast,
    required this.ovulationForecast,
    required this.evidenceMode,
    required this.calendarEvidence,
    required this.bbtRetrospective,
    required this.opkSuggestive,
    required this.reasons,
  });
  final Prediction prediction;
  final bool periodForecast;

  /// Also governs the fertile window and the pregnancy-chance estimate.
  final bool ovulationForecast;
  final PredictionEvidenceMode evidenceMode;
  final bool calendarEvidence;
  final bool bbtRetrospective;
  final bool opkSuggestive;
  final List<PredictionReason> reasons;

  Map<String, Object?> toJson() => {
    'prediction': prediction.toJson(),
    'eligibility': {
      'periodForecast': periodForecast,
      'ovulationForecast': ovulationForecast,
      'fertileWindow': ovulationForecast,
      'pregnancyChanceEstimate': ovulationForecast,
    },
    'evidenceMode': evidenceMode.id,
    'evidence': {
      'calendar': calendarEvidence,
      'bbtRetrospective': bbtRetrospective,
      'opkSuggestive': opkSuggestive,
    },
    'reasons': [for (final reason in reasons) reason.toJson()],
  };
}

const Set<String> _hormonalContraception = {
  'combined-pill-patch-ring',
  'progestin-only-pill',
  'injection',
  'implant',
  'hormonal-iud',
};

bool isHormonalContraception(String method) =>
    _hormonalContraception.contains(method);

/// Applies durable profile context to a raw cycle-engine result. Onboarding
/// answers adjust caution and uncertainty; they never become a diagnosis.
/// [hormonal] replaces the undated answer from setup. [pause] stops every
/// estimate, as a pregnancy does. [hidesFertile] stops only the fertile days.
PersonalizedPrediction applyPredictionContext(
  Prediction raw,
  HealthProfile profile, {
  int? completedCycles,
  int? bbtShiftEstimateCount,
  bool? positiveOpkThisCycle,
  bool? hormonal,
  PredictionReason? hidesFertile,
  PredictionReason? pause,
}) {
  final reasons = <PredictionReason>[];
  bool flagged(String flag) =>
      profile.cycle.abnormalities.any((value) => value.toLowerCase() == flag);

  // The active mode, not a historic dating record, pauses cycle forecasts.
  final pregnancy = profile.primaryGoal == 'pregnancy';
  hormonal ??= isHormonalContraception(profile.reproductive.contraception);
  if (pregnancy) {
    reasons.add(
      const PredictionReason(
        'pregnancy',
        'suppresses',
        'Cycle, ovulation, and fertile-window forecasts are paused during a pregnancy context.',
      ),
    );
  } else if (pause != null) {
    reasons.add(pause);
  } else if (hormonal) {
    reasons.add(
      const PredictionReason(
        'hormonal-contraception',
        'suppresses',
        'Ovulation and fertile-window forecasts are hidden because this hormonal method can change or suppress ovulation.',
      ),
    );
  } else if (hidesFertile != null) {
    reasons.add(hidesFertile);
  }

  var adjustment = 0;
  if (profile.cycle.regularity == 'irregular' ||
      flagged('unpredictable-cycles') ||
      flagged('missed-periods')) {
    adjustment = 4;
    reasons.add(
      const PredictionReason(
        'irregular-cycles',
        'widens',
        'The estimate is wider because cycle timing was described as irregular.',
      ),
    );
  }
  if (profile.conditions.contains('pcos')) {
    adjustment = 5;
    reasons.add(
      const PredictionReason(
        'pcos',
        'widens',
        'The estimate is wider because PCOS can make calendar-only ovulation timing less reliable.',
      ),
    );
  }
  if (profile.primaryGoal == 'peri' ||
      profile.conditions.contains('perimenopause')) {
    adjustment = 6;
    reasons.add(
      const PredictionReason(
        'perimenopause',
        'widens',
        'The estimate is wider because cycle timing can vary substantially during perimenopause.',
      ),
    );
  }

  final limitedHistory =
      raw.source == PredictionSource.insufficientData ||
      raw.source == PredictionSource.baseline ||
      (completedCycles != null && completedCycles < 3);
  reasons.add(
    limitedHistory
        ? const PredictionReason(
            'limited-history',
            'limits',
            'There are not yet three completed tracked cycles behind this estimate.',
          )
        : const PredictionReason(
            'calendar-estimate',
            'limits',
            'Calendar timing is an estimate, not confirmation of ovulation or a safe day.',
          ),
  );

  final bbt = (bbtShiftEstimateCount ?? 0) > 0;
  final opk = positiveOpkThisCycle == true;
  if (bbt) {
    reasons.add(
      const PredictionReason(
        'bbt-retrospective',
        'supports',
        'A sustained BBT shift adds retrospective support, but does not confirm an exact ovulation day.',
      ),
    );
  }
  if (opk) {
    reasons.add(
      const PredictionReason(
        'opk-suggestive',
        'supports',
        'A positive OPK suggests an LH surge; it does not confirm that ovulation occurred.',
      ),
    );
  }

  final period = !pregnancy && pause == null;
  final ovulation = period && !hormonal && hidesFertile == null;
  return PersonalizedPrediction(
    prediction: Prediction(
      nextPeriodStart: period ? raw.nextPeriodStart : null,
      ovulationDate: ovulation ? raw.ovulationDate : null,
      fertileWindow: ovulation ? raw.fertileWindow : null,
      uncertaintyDays: math.min(14, raw.uncertaintyDays + adjustment),
      cycleDay: period ? raw.cycleDay : null,
      averageCycleLength: raw.averageCycleLength,
      source: raw.source,
    ),
    periodForecast: period,
    ovulationForecast: ovulation,
    evidenceMode: !ovulation
        ? PredictionEvidenceMode.suppressed
        : raw.source == PredictionSource.insufficientData
        ? PredictionEvidenceMode.insufficient
        : raw.source == PredictionSource.baseline
        ? PredictionEvidenceMode.baselineCalendar
        : bbt || opk
        ? PredictionEvidenceMode.cycleHistoryPlusSignals
        : PredictionEvidenceMode.cycleHistory,
    calendarEvidence: raw.source != PredictionSource.insufficientData,
    bbtRetrospective: bbt,
    opkSuggestive: opk,
    reasons: reasons,
  );
}

enum PeriodTimingState {
  unknown('unknown'),
  beforeWindow('before-estimated-window'),
  withinWindow('within-estimated-window'),
  beyondWindow('beyond-estimated-window');

  const PeriodTimingState(this.id);
  final String id;
}

class PeriodTimingStatus {
  const PeriodTimingStatus({
    required this.state,
    this.lowerBound,
    this.upperBound,
    this.daysBeyondWindow = 0,
  });
  final PeriodTimingState state;
  final ISODate? lowerBound;
  final ISODate? upperBound;
  final int daysBeyondWindow;

  Map<String, Object?> toJson() => {
    'state': state.id,
    'lowerBound': lowerBound,
    'upperBound': upperBound,
    'daysBeyondWindow': daysBeyondWindow,
  };
}

/// Treats the period estimate as a range. "Beyond" begins only after the upper
/// uncertainty bound, so one day past the point estimate is not "late".
PeriodTimingStatus periodTimingStatus(
  ISODate today,
  ISODate? nextPeriodStart,
  num uncertaintyDays,
) {
  if (nextPeriodStart == null) {
    return const PeriodTimingStatus(state: PeriodTimingState.unknown);
  }
  final band = math.max(0, jsTrunc(uncertaintyDays));
  final lower = addDays(nextPeriodStart, -band);
  final upper = addDays(nextPeriodStart, band);
  final epoch = toEpochDay(today);
  final beyond = epoch > toEpochDay(upper);
  return PeriodTimingStatus(
    state: epoch < toEpochDay(lower)
        ? PeriodTimingState.beforeWindow
        : beyond
        ? PeriodTimingState.beyondWindow
        : PeriodTimingState.withinWindow,
    lowerBound: lower,
    upperBound: upper,
    daysBeyondWindow: beyond ? daysBetween(upper, today) : 0,
  );
}
