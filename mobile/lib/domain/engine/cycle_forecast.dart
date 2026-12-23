// Transparent v2 cycle forecast. Port of app/src/engine/cycleForecast.ts.
import 'dart:math' as math;

import '../js_math.dart';
import 'cycle.dart';

enum ForecastEvidenceKind {
  calendar('calendar'),
  opkSuggestive('opk-suggestive'),
  bbtRetrospective('bbt-retrospective');

  const ForecastEvidenceKind(this.id);
  final String id;
}

class ForecastEvidence {
  const ForecastEvidence({
    required this.kind,
    this.date,
    this.window,
    required this.explanation,
  });
  final ForecastEvidenceKind kind;
  final ISODate? date;
  final DateWindow? window;
  final String explanation;

  Map<String, Object?> toJson() => {
    'kind': kind.id,
    if (date != null) 'date': date,
    if (window != null) 'window': window!.toJson(),
    'explanation': explanation,
  };
}

enum ForecastAnchor {
  none('none'),
  baseline('baseline'),
  cycleMedian('cycle-median'),
  bbtLuteal('bbt-luteal');

  const ForecastAnchor(this.id);
  final String id;
}

class CycleForecastDiagnostics {
  const CycleForecastDiagnostics({
    required this.completedCycleCount,
    required this.includedCycleLengths,
    required this.excludedCycleLengths,
    required this.robustCycleLengthDays,
    required this.robustLutealLengthDays,
    required this.medianAbsoluteDeviationDays,
    required this.forecastAnchor,
    required this.stale,
    required this.daysSinceLastPeriodStart,
    required this.periodWindow,
    required this.ovulationWindow,
    required this.fertileWindowRange,
    required this.evidence,
    required this.methodology,
  });

  final int completedCycleCount;
  final List<int> includedCycleLengths;
  final List<int> excludedCycleLengths;
  final num? robustCycleLengthDays;
  final num? robustLutealLengthDays;
  final num? medianAbsoluteDeviationDays;
  final ForecastAnchor forecastAnchor;

  /// True when the most recent period start is too old to extrapolate from.
  final bool stale;
  final int? daysSinceLastPeriodStart;
  final DateWindow? periodWindow;
  final DateWindow? ovulationWindow;
  final DateWindow? fertileWindowRange;
  final List<ForecastEvidence> evidence;
  final String methodology;

  Map<String, Object?> toJson() => {
    'completedCycleCount': completedCycleCount,
    'includedCycleLengths': includedCycleLengths,
    'excludedCycleLengths': excludedCycleLengths,
    'robustCycleLengthDays': robustCycleLengthDays,
    'robustLutealLengthDays': robustLutealLengthDays,
    'medianAbsoluteDeviationDays': medianAbsoluteDeviationDays,
    'forecastAnchor': forecastAnchor.id,
    'stale': stale,
    'daysSinceLastPeriodStart': daysSinceLastPeriodStart,
    'periodWindow': periodWindow?.toJson(),
    'ovulationWindow': ovulationWindow?.toJson(),
    'fertileWindowRange': fertileWindowRange?.toJson(),
    'evidence': [for (final e in evidence) e.toJson()],
    'methodology': methodology,
  };
}

class CycleForecast {
  const CycleForecast({required this.prediction, required this.diagnostics});
  final Prediction prediction;
  final CycleForecastDiagnostics diagnostics;

  Map<String, Object?> toJson() => {
    'prediction': prediction.toJson(),
    'diagnostics': diagnostics.toJson(),
  };
}

class CycleForecastOptions {
  const CycleForecastOptions({
    this.baselineCycleLength,
    this.historyLimit,
    this.positiveOpkDates,
    this.bbtShiftDates,
  });

  /// User-reported typical length, used only before a completed cycle exists.
  final num? baselineCycleLength;

  /// Number of recent completed cycles retained.
  final num? historyLimit;

  /// Positive OPK dates in the current or prior cycles.
  final List<ISODate>? positiveOpkDates;

  /// Retrospective BBT-shift estimates, never described as confirmation.
  final List<ISODate>? bbtShiftDates;
}

const int _minDataInterval = 15;
const int _maxDataInterval = 90;

const String forecastMethodology =
    'Recent completed cycle intervals are summarized with a median. The range uses median absolute deviation plus a minimum uncertainty floor; it is an estimate, not birth control, conception advice, or confirmation of ovulation.';

num _median(List<num> values) {
  if (values.isEmpty) return 0;
  final sorted = [...values]..sort();
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : (sorted[middle - 1] + sorted[middle]) / 2;
}

List<ISODate> _uniqueSorted(List<ISODate> dates) =>
    dates.toSet().toList()..sort();

List<T> _takeLast<T>(List<T> xs, int n) =>
    n >= xs.length ? [...xs] : xs.sublist(xs.length - n);

List<int> _completedIntervals(List<ISODate> periodStarts) {
  final starts = _uniqueSorted(periodStarts);
  return [
    for (var i = 0; i < starts.length - 1; i++)
      daysBetween(starts[i], starts[i + 1]),
  ];
}

List<int> _completedLutealIntervals(
  List<ISODate> periodStarts,
  List<ISODate> ovulations,
) {
  final starts = _uniqueSorted(periodStarts);
  final intervals = <int>[];
  for (final ovulation in _uniqueSorted(ovulations)) {
    final next = starts.where((s) => s.compareTo(ovulation) > 0).firstOrNull;
    if (next == null) continue;
    final interval = daysBetween(ovulation, next);
    if (interval >= 9 && interval <= 18) intervals.add(interval);
  }
  return _takeLast(intervals, 6);
}

int _uncertaintyFromHistory(List<int> lengths, num mad) {
  if (lengths.length <= 1) return 7;
  if (lengths.length == 2) {
    return math.min(
      14,
      math.max(5, ((lengths[1] - lengths[0]).abs() / 2).ceil() + 3),
    );
  }
  final center = _median(lengths);
  final residuals = lengths.map((l) => (l - center).abs()).toList()..sort();
  final coverageResidual = residuals[((residuals.length - 1) * 0.8).ceil()];
  // 1.4826 × MAD approximates standard deviation; +2 days avoids false precision.
  final robustSpread = (math.max(mad * 1.4826, coverageResidual) + 2).ceil();
  return math.min(14, math.max(2, robustSpread));
}

List<ForecastEvidence> _evidenceFor(
  ISODate today,
  ISODate? latestPeriodStart,
  CycleForecastOptions options,
) {
  final evidence = <ForecastEvidence>[
    const ForecastEvidence(
      kind: ForecastEvidenceKind.calendar,
      explanation: 'The calendar estimate uses the median of recent completed cycle lengths and displays a range.',
    ),
  ];

  bool currentCycle(ISODate date) =>
      latestPeriodStart == null ||
      (date.compareTo(latestPeriodStart) >= 0 && date.compareTo(today) <= 0);

  final lastPositiveOpk = _uniqueSorted(options.positiveOpkDates ?? const [])
      .where(currentCycle)
      .lastOrNull;
  if (lastPositiveOpk != null) {
    evidence.add(
      ForecastEvidence(
        kind: ForecastEvidenceKind.opkSuggestive,
        date: lastPositiveOpk,
        window: DateWindow(
          start: lastPositiveOpk,
          end: addDays(lastPositiveOpk, 2),
        ),
        explanation: 'A positive OPK suggests an LH surge. It can support a short ovulation window but does not confirm ovulation.',
      ),
    );
  }

  final lastBbtShift = _uniqueSorted(options.bbtShiftDates ?? const [])
      .where(currentCycle)
      .lastOrNull;
  if (lastBbtShift != null) {
    evidence.add(
      ForecastEvidence(
        kind: ForecastEvidenceKind.bbtRetrospective,
        date: lastBbtShift,
        window: DateWindow(start: lastBbtShift, end: lastBbtShift),
        explanation: 'A sustained temperature shift adds retrospective support for an estimate; it does not confirm an exact ovulation day.',
      ),
    );
  }
  return evidence;
}

/// Median-based forecast that resists one unusual interval. Intervals outside
/// 15–90 days are surfaced as exclusions rather than health conclusions.
CycleForecast buildCycleForecast(
  EngineInput input, [
  CycleForecastOptions options = const CycleForecastOptions(),
]) {
  final historyLimit = math.max(1, jsTrunc(options.historyLimit ?? 6));
  final allIntervals = _completedIntervals(input.periodStarts);
  final includedCycleLengths = _takeLast(
    allIntervals
        .where((d) => d >= _minDataInterval && d <= _maxDataInterval)
        .toList(),
    historyLimit,
  );
  final excludedCycleLengths = allIntervals
      .where((d) => d < _minDataInterval || d > _maxDataInterval)
      .toList();
  final latestPeriodStart = _uniqueSorted(input.periodStarts).lastOrNull;
  final bbtSource = options.bbtShiftDates ?? input.ovulations;
  final currentBbtShift = _uniqueSorted(bbtSource)
      .where(
        (d) =>
            d.compareTo(input.today) <= 0 &&
            (latestPeriodStart == null || d.compareTo(latestPeriodStart) >= 0),
      )
      .lastOrNull;
  final lutealIntervals = _completedLutealIntervals(
    input.periodStarts,
    bbtSource,
  );
  final num? robustLutealLength = lutealIntervals.isNotEmpty
      ? _median(lutealIntervals)
      : null;
  final baseline = options.baselineCycleLength;
  final num? robustLength = includedCycleLengths.isNotEmpty
      ? _median(includedCycleLengths)
      // A longer gap does not count as one cycle anywhere in the app.
      : (baseline != null &&
            baseline.isFinite &&
            baseline <= maxPlausibleCycleDay)
      ? math.max(15, baseline)
      : null;
  final num? mad = includedCycleLengths.isNotEmpty && robustLength != null
      ? _median(
          includedCycleLengths.map((l) => (l - robustLength).abs()).toList(),
        )
      : null;
  final uncertaintyDays = _uncertaintyFromHistory(
    includedCycleLengths,
    mad ?? 0,
  );

  final daysSinceLastPeriodStart = latestPeriodStart == null
      ? null
      : daysBetween(latestPeriodStart, input.today);
  final stale =
      daysSinceLastPeriodStart != null &&
      daysSinceLastPeriodStart > staleHistoryDays;

  final lutealAnchored = currentBbtShift != null && robustLutealLength != null;
  final ISODate? anchorCandidate = stale
      ? null
      : lutealAnchored
      ? addDays(currentBbtShift, jsRound(robustLutealLength))
      : (latestPeriodStart != null && robustLength != null)
      ? addDays(latestPeriodStart, jsRound(robustLength))
      : null;
  final nextPeriodStart =
      anchorCandidate != null &&
          isForecastAnchorLive(anchorCandidate, input.today, uncertaintyDays)
      ? anchorCandidate
      : null;
  final periodWindow = nextPeriodStart == null
      ? null
      : DateWindow(
          start: addDays(nextPeriodStart, -uncertaintyDays),
          end: addDays(nextPeriodStart, uncertaintyDays),
        );

  final ISODate? ovulationDate = stale
      ? null
      : (currentBbtShift ??
            (nextPeriodStart != null ? addDays(nextPeriodStart, -14) : null));
  final ovulationWindow = periodWindow == null
      ? null
      : DateWindow(
          start: addDays(periodWindow.start, -16),
          end: addDays(periodWindow.end, -10),
        );
  final fertileWindowRange = ovulationWindow == null
      ? null
      : DateWindow(
          start: addDays(ovulationWindow.start, -5),
          end: ovulationWindow.end,
        );

  final noForecast = stale || nextPeriodStart == null;
  final prediction = Prediction(
    nextPeriodStart: nextPeriodStart,
    ovulationDate: ovulationDate,
    fertileWindow: ovulationDate != null ? fertileWindow(ovulationDate) : null,
    uncertaintyDays: uncertaintyDays,
    cycleDay: getCycleDay(input.periodStarts, input.today, input.today),
    averageCycleLength: includedCycleLengths.isNotEmpty
        ? includedCycleLengths.fold<int>(0, (s, v) => s + v) /
              includedCycleLengths.length
        : robustLength ?? 0,
    source: noForecast
        ? PredictionSource.insufficientData
        : lutealAnchored
        ? PredictionSource.luteal
        : includedCycleLengths.isEmpty
        ? PredictionSource.baseline
        : PredictionSource.basic,
  );

  return CycleForecast(
    prediction: prediction,
    diagnostics: CycleForecastDiagnostics(
      completedCycleCount: includedCycleLengths.length,
      includedCycleLengths: includedCycleLengths,
      excludedCycleLengths: excludedCycleLengths,
      robustCycleLengthDays: robustLength,
      robustLutealLengthDays: robustLutealLength,
      medianAbsoluteDeviationDays: mad,
      forecastAnchor: noForecast
          ? ForecastAnchor.none
          : lutealAnchored
          ? ForecastAnchor.bbtLuteal
          : includedCycleLengths.isEmpty
          ? ForecastAnchor.baseline
          : ForecastAnchor.cycleMedian,
      stale: stale,
      daysSinceLastPeriodStart: daysSinceLastPeriodStart,
      periodWindow: periodWindow,
      ovulationWindow: ovulationWindow,
      fertileWindowRange: fertileWindowRange,
      evidence: _evidenceFor(input.today, latestPeriodStart, options),
      methodology: forecastMethodology,
    ),
  );
}
