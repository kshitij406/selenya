// Descriptive, local-only pattern detection. Port of app/src/engine/patterns.ts.
import 'dart:math' as math;

import 'package:collection/collection.dart';

import '../daily_log.dart';
import '../js_math.dart';
import '../js_text.dart';
import 'cycle.dart';
import 'stats.dart';

enum CyclePhase {
  menstrual('during bleeding days'),
  follicular('in the follicular phase'),
  ovulatory('around the estimated ovulation window'),
  luteal('in the late-cycle phase');

  const CyclePhase(this.label);
  final String label;
}

/// How much data a pattern rests on, not how sure it is.
enum PatternConfidence { early, developing, established }

enum PatternKind {
  phaseAssociation('phase-association'),
  cycleDayCluster('cycle-day-cluster'),
  coOccurrence('co-occurrence');

  const PatternKind(this.id);
  final String id;
}

class PatternEvidence {
  const PatternEvidence({
    required this.occurrences,
    required this.cyclesObserved,
    required this.loggedDaysCompared,
    this.phase,
    this.phaseRate,
    this.baselineRate,
    this.cycleDayRange,
    this.pairedSignal,
  });
  final int occurrences;
  final int cyclesObserved;
  final int loggedDaysCompared;
  final CyclePhase? phase;
  final double? phaseRate;
  final double? baselineRate;
  final ({int start, int end})? cycleDayRange;
  final String? pairedSignal;

  Map<String, Object?> toJson() => {
    'occurrences': occurrences,
    'cyclesObserved': cyclesObserved,
    'loggedDaysCompared': loggedDaysCompared,
    'phase': phase?.name,
    'phaseRate': phaseRate,
    'baselineRate': baselineRate,
    'cycleDayRange': cycleDayRange == null
        ? null
        : {'start': cycleDayRange!.start, 'end': cycleDayRange!.end},
    'pairedSignal': pairedSignal,
  };
}

class PatternInsight {
  const PatternInsight({
    required this.id,
    required this.kind,
    required this.signal,
    required this.title,
    required this.summary,
    required this.confidence,
    required this.evidence,
    required this.explanation,
  });
  final String id;
  final PatternKind kind;
  final String signal;
  final String title;
  final String summary;
  final PatternConfidence confidence;
  final PatternEvidence evidence;

  /// Plain-language account of the exact rule that produced the card.
  final String explanation;

  Map<String, Object?> toJson() => {
    'id': id,
    'kind': kind.id,
    'signal': signal,
    'title': title,
    'summary': summary,
    'confidence': confidence.name,
    'evidence': evidence.toJson(),
    'explanation': explanation,
  };
}

class SymptomPhaseSummary {
  const SymptomPhaseSummary({
    required this.signal,
    required this.phase,
    required this.occurrences,
    required this.completedCheckInsInPhase,
    required this.cyclesObserved,
  });
  final String signal;
  final CyclePhase phase;
  final int occurrences;
  final int completedCheckInsInPhase;
  final int cyclesObserved;

  double get rate => occurrences / math.max(completedCheckInsInPhase, 1);
  String get summary =>
      '$signal was selected on $occurrences of $completedCheckInsInPhase '
      'complete ${phase.name} check-ins (${jsRound(rate * 100)}%).';
  String get methodology =>
      'Only check-ins explicitly marked complete are included. This is a description of your entries, not evidence that the cycle phase caused the symptom.';

  Map<String, Object?> toJson() => {
    'signal': signal,
    'phase': phase.name,
    'occurrences': occurrences,
    'completedCheckInsInPhase': completedCheckInsInPhase,
    'rate': rate,
    'cyclesObserved': cyclesObserved,
    'summary': summary,
    'methodology': methodology,
  };
}

class CycleReport {
  const CycleReport({
    required this.generatedOn,
    required this.completedCycleCount,
    required this.averageCycleDays,
    required this.shortestCycleDays,
    required this.longestCycleDays,
    required this.leftOutGaps,
    required this.averageBleedingDays,
    required this.loggedDaysLast90,
    required this.topSignals,
    required this.sixCycles,
    required this.twelveCycles,
    required this.bleedingTrend,
    required this.completeness,
    required this.symptomPhaseSummaries,
    required this.fertilitySignals,
    required this.patterns,
  });
  final ISODate generatedOn;
  final int completedCycleCount;
  final int? averageCycleDays;
  final int? shortestCycleDays;
  final int? longestCycleDays;

  /// Gaps between period starts that are not counted as a cycle, in days.
  final List<int> leftOutGaps;
  final num? averageBleedingDays;
  final int loggedDaysLast90;
  final List<SignalCount> topSignals;
  final CycleWindowStatistics sixCycles;
  final CycleWindowStatistics twelveCycles;
  final BleedingTrendSummary bleedingTrend;
  final TrackingCompleteness completeness;
  final List<SymptomPhaseSummary> symptomPhaseSummaries;
  final List<FertilitySignalPoint> fertilitySignals;
  final List<PatternInsight> patterns;

  int get trackingCoverageLast90 => jsRound((loggedDaysLast90 / 90) * 100);
  String get methodology =>
      'Cycle statistics use completed cycles. Symptom-phase comparisons use only check-ins explicitly marked complete. Missing days are never filled in or treated as symptom-free. Associations describe your logs; they do not establish a cause or diagnose a condition.';

  Map<String, Object?> toJson() => {
    'generatedOn': generatedOn,
    'completedCycleCount': completedCycleCount,
    'averageCycleDays': averageCycleDays,
    'shortestCycleDays': shortestCycleDays,
    'longestCycleDays': longestCycleDays,
    'averageBleedingDays': averageBleedingDays,
    'loggedDaysLast90': loggedDaysLast90,
    'trackingCoverageLast90': trackingCoverageLast90,
    'topSignals': [for (final item in topSignals) item.toJson()],
    'cycleWindows': {
      'six': sixCycles.toJson(),
      'twelve': twelveCycles.toJson(),
    },
    'bleedingTrend': bleedingTrend.toJson(),
    'completeness': completeness.toJson(),
    'symptomPhaseSummaries': [
      for (final item in symptomPhaseSummaries) item.toJson(),
    ],
    'fertilitySignals': [for (final item in fertilitySignals) item.toJson()],
    'patterns': [for (final item in patterns) item.toJson()],
    'methodology': methodology,
  };
}

/// Where a date falls in a completed cycle.
class CycleContext {
  const CycleContext({
    required this.key,
    required this.day,
    required this.length,
    required this.phase,
  });

  /// Start date of the cycle.
  final ISODate key;
  final int day;
  final int length;
  final CyclePhase phase;

  Map<String, Object?> toJson() => {
    'key': key,
    'day': day,
    'length': length,
    'phase': phase.name,
  };
}

typedef _LoggedDay = ({DailyLog log, CycleContext context});

List<ISODate> _uniqueSorted(List<ISODate> dates) =>
    dates.toSet().toList()..sort();

List<String> _signalsFor(DailyLog log) =>
    {...?log.symptoms, ...?log.moods, ...?log.events}.toList();

/// Assigns a date to a phase only when both bounds of that historical cycle
/// are known. The ovulatory window is an estimate (cycle length −14, ±2 days).
CycleContext? cycleContext(List<ISODate> periodStarts, ISODate date) {
  final starts = _uniqueSorted(periodStarts);
  final epoch = toEpochDay(date);
  for (var index = 0; index < starts.length - 1; index++) {
    final start = starts[index];
    final next = starts[index + 1];
    if (epoch < toEpochDay(start) || epoch >= toEpochDay(next)) continue;
    final length = daysBetween(start, next);
    final day = daysBetween(start, date) + 1;
    final ovulationDay = math.max(6, length - 14);
    final phase = day <= 5
        ? CyclePhase.menstrual
        : day < ovulationDay - 2
        ? CyclePhase.follicular
        : day <= ovulationDay + 1
        ? CyclePhase.ovulatory
        : CyclePhase.luteal;
    return CycleContext(key: start, day: day, length: length, phase: phase);
  }
  return null;
}

PatternConfidence _confidenceFor(int occurrences, int cycles) =>
    occurrences >= 10 && cycles >= 4
    ? PatternConfidence.established
    : occurrences >= 6 && cycles >= 3
    ? PatternConfidence.developing
    : PatternConfidence.early;

/// How likely chance alone gives at least [both], when [first] and [second] of
/// [days] days are drawn without any link. The hypergeometric upper tail.
double chanceOfOverlap({
  required int days,
  required int first,
  required int second,
  required int both,
}) {
  final factorials = List.filled(days + 1, 0.0);
  for (var i = 1; i <= days; i++) {
    factorials[i] = factorials[i - 1] + math.log(i);
  }
  double choose(int n, int k) =>
      factorials[n] - factorials[k] - factorials[n - k];
  var sum = 0.0;
  final least = math.max(both, math.max(0, first + second - days));
  for (var k = least; k <= math.min(first, second); k++) {
    sum += math.exp(
      choose(first, k) +
          choose(days - first, second - k) -
          choose(days, second),
    );
  }
  return math.min(sum, 1);
}

const chanceText =
    'Selenya shows it only when chance alone would rarely give a link this '
    'strong, and asks for more the more you log.';

int _percentile(List<int> values, double p) {
  if (values.isEmpty) return 0;
  final sorted = [...values]..sort();
  return sorted[((sorted.length - 1) * p).floor()];
}

String _safeId(String value) => value
    .toLowerCase()
    .replaceAll(RegExp('[^a-z0-9]+'), '-')
    .replaceAll(RegExp(r'(^-|-$)'), '');

List<_LoggedDay> _completedDays(
  List<DailyLog> logs,
  List<ISODate> periodStarts,
) {
  final out = <_LoggedDay>[];
  for (final log in logs) {
    if (log.checkInComplete != true) continue;
    final context = cycleContext(periodStarts, log.date);
    if (context != null) out.add((log: log, context: context));
  }
  return out;
}

class _Pair {
  _Pair(this.left, this.right);
  final String left;
  final String right;
  int count = 0;
  final Set<ISODate> cycles = {};
}

/// Finds descriptive patterns. It never infers a condition and never treats an
/// unlogged day as a symptom-free day: every comparison is among days on which
/// the user completed a check-in.
///
/// [chance] is how often someone whose entries have no link at all may still see
/// a card. The three kinds share it, and so do all the comparisons in a kind.
List<PatternInsight> analyzePatterns(
  List<DailyLog> logs,
  List<ISODate> periodStarts, {
  int minOccurrences = 3,
  int minCycles = 2,
  int maxInsights = 12,
  double chance = 0.05,
}) {
  final chancePerKind = chance / 3;
  final eligibleDays = _completedDays(logs, periodStarts);
  final bySignal = <String, List<CycleContext>>{};
  final phaseDayCounts = <CyclePhase, int>{};
  for (final (:log, :context) in eligibleDays) {
    for (final signal in _signalsFor(log)) {
      (bySignal[signal] ??= []).add(context);
    }
    phaseDayCounts[context.phase] = (phaseDayCounts[context.phase] ?? 0) + 1;
  }

  final insights = <PatternInsight>[];
  final total = eligibleDays.length;
  final phaseLimit =
      chancePerKind / math.max(bySignal.length * CyclePhase.values.length, 1);
  final loggedCycleDays = [for (final day in eligibleDays) day.context.day];
  final clusterLimit =
      chancePerKind /
      math.max(bySignal.length * loggedCycleDays.toSet().length, 1);
  for (final MapEntry(key: signal, value: observations) in bySignal.entries) {
    final cycles = observations.map((item) => item.key).toSet().length;
    final occurrences = observations.length;
    if (occurrences < minOccurrences || cycles < minCycles) continue;

    final phaseRates = [
      for (final phase in CyclePhase.values)
        () {
          final count = observations.where((o) => o.phase == phase).length;
          final days = phaseDayCounts[phase] ?? 0;
          return (
            phase: phase,
            count: count,
            days: days,
            rate: count / math.max(days, 1),
          );
        }(),
    ];
    mergeSort(
      phaseRates,
      compare: (a, b) {
        final byRate = b.rate.compareTo(a.rate);
        return byRate != 0 ? byRate : b.count - a.count;
      },
    );
    final peak = phaseRates.first;
    final baselineRate = occurrences / math.max(eligibleDays.length, 1);

    if (peak.count >= 2 &&
        peak.days >= 3 &&
        peak.rate >= baselineRate * 1.35 &&
        peak.rate - baselineRate >= 0.08 &&
        chanceOfOverlap(
              days: total,
              first: occurrences,
              second: peak.days,
              both: peak.count,
            ) <=
            phaseLimit) {
      insights.add(
        PatternInsight(
          id: 'phase-${_safeId(signal)}-${peak.phase.name}',
          kind: PatternKind.phaseAssociation,
          signal: signal,
          title: '$signal shows up ${peak.phase.label}',
          summary:
              'It appeared on ${jsRound(peak.rate * 100)}% of your logged '
              '${peak.phase.name} days, compared with '
              '${jsRound(baselineRate * 100)}% of logged days overall.',
          confidence: _confidenceFor(occurrences, cycles),
          evidence: PatternEvidence(
            occurrences: occurrences,
            cyclesObserved: cycles,
            loggedDaysCompared: eligibleDays.length,
            phase: peak.phase,
            phaseRate: peak.rate,
            baselineRate: baselineRate,
          ),
          explanation:
              'Selenya compared $occurrences ${signal.toLowerCase()} entries '
              'across $cycles completed cycles, using only check-ins you marked '
              'complete. The card appears because the complete-check-in rate in '
              'one phase was at least 35% higher than its overall rate. '
              '$chanceText',
        ),
      );
    }

    final days = [for (final observation in observations) observation.day];
    final q1 = _percentile(days, 0.25);
    final q3 = _percentile(days, 0.75);
    bool inRange(int day) => day >= q1 && day <= q3;
    if (cycles >= math.max(3, minCycles) &&
        q3 - q1 <= 4 &&
        chanceOfOverlap(
              days: total,
              first: occurrences,
              second: loggedCycleDays.where(inRange).length,
              both: days.where(inRange).length,
            ) <=
            clusterLimit) {
      insights.add(
        PatternInsight(
          id: 'cluster-${_safeId(signal)}',
          kind: PatternKind.cycleDayCluster,
          signal: signal,
          title: '$signal tends to cluster around cycle days $q1–$q3',
          summary:
              'The middle half of your ${signal.toLowerCase()} entries fell in '
              'this ${q3 - q1 + 1}-day window.',
          confidence: _confidenceFor(occurrences, cycles),
          evidence: PatternEvidence(
            occurrences: occurrences,
            cyclesObserved: cycles,
            loggedDaysCompared: eligibleDays.length,
            cycleDayRange: (start: q1, end: q3),
          ),
          explanation:
              'This uses the interquartile range, which ignores the earliest '
              'and latest quarter of entries so one unusual day does not move '
              'the pattern much. $chanceText',
        ),
      );
    }
  }

  final pairs = <(String, String), _Pair>{};
  for (final (:log, :context) in eligibleDays) {
    final signals = _signalsFor(log)..sort();
    for (var left = 0; left < signals.length; left++) {
      for (var right = left + 1; right < signals.length; right++) {
        final pair = pairs.putIfAbsent((
          signals[left],
          signals[right],
        ), () => _Pair(signals[left], signals[right]));
        pair
          ..count += 1
          ..cycles.add(context.key);
      }
    }
  }
  final signalCount = bySignal.length;
  final pairLimit =
      chancePerKind / math.max(signalCount * (signalCount - 1) ~/ 2, 1);
  for (final pair in pairs.values) {
    final rarer = math.min(
      bySignal[pair.left]?.length ?? 0,
      bySignal[pair.right]?.length ?? 0,
    );
    final support = pair.count / math.max(rarer, 1);
    if (pair.count < minOccurrences ||
        pair.cycles.length < minCycles ||
        support < 0.5 ||
        chanceOfOverlap(
              days: total,
              first: bySignal[pair.left]!.length,
              second: bySignal[pair.right]!.length,
              both: pair.count,
            ) >
            pairLimit) {
      continue;
    }
    insights.add(
      PatternInsight(
        id: 'pair-${_safeId(pair.left)}-${_safeId(pair.right)}',
        kind: PatternKind.coOccurrence,
        signal: pair.left,
        title: '${pair.left} and ${pair.right} often share a day',
        summary:
            'They were logged together ${pair.count} times across '
            '${pair.cycles.length} cycles.',
        confidence: _confidenceFor(pair.count, pair.cycles.length),
        evidence: PatternEvidence(
          occurrences: pair.count,
          cyclesObserved: pair.cycles.length,
          loggedDaysCompared: eligibleDays.length,
          pairedSignal: pair.right,
        ),
        explanation:
            'The pair appeared together on at least half of the logged days '
            'containing the less-frequent signal. $chanceText This is an '
            'association in your entries, not evidence that one causes the '
            'other.',
      ),
    );
  }

  mergeSort(
    insights,
    compare: (a, b) {
      final byConfidence = b.confidence.index - a.confidence.index;
      if (byConfidence != 0) return byConfidence;
      final byCount = b.evidence.occurrences - a.evidence.occurrences;
      return byCount != 0 ? byCount : jsLocaleCompare(a.title, b.title);
    },
  );
  return insights.take(maxInsights).toList();
}

/// Symptom-by-phase rates from explicit complete check-ins. Unlike a pattern
/// card this can show a low-sample summary, so it exposes its denominator.
List<SymptomPhaseSummary> symptomPhaseSummaries(
  List<DailyLog> logs,
  List<ISODate> periodStarts, [
  int maxSignals = 8,
]) {
  final completed = _completedDays(logs, periodStarts);
  final denominators = <CyclePhase, int>{};
  final bySignal =
      <String, Map<CyclePhase, ({List<int> count, Set<ISODate> cycles})>>{};
  for (final (:log, :context) in completed) {
    denominators[context.phase] = (denominators[context.phase] ?? 0) + 1;
    for (final signal in {...?log.symptoms}) {
      final phase = (bySignal[signal] ??= {}).putIfAbsent(
        context.phase,
        () => (count: [0], cycles: {}),
      );
      phase.count[0] += 1;
      phase.cycles.add(context.key);
    }
  }

  final summaries = <SymptomPhaseSummary>[];
  for (final MapEntry(key: signal, value: phases) in bySignal.entries) {
    SymptomPhaseSummary? best;
    for (final MapEntry(key: phase, value: evidence) in phases.entries) {
      final candidate = SymptomPhaseSummary(
        signal: signal,
        phase: phase,
        occurrences: evidence.count[0],
        completedCheckInsInPhase: denominators[phase] ?? 0,
        cyclesObserved: evidence.cycles.length,
      );
      if (best == null ||
          candidate.rate > best.rate ||
          (candidate.rate == best.rate &&
              candidate.occurrences > best.occurrences)) {
        best = candidate;
      }
    }
    if (best != null) summaries.add(best);
  }
  mergeSort(
    summaries,
    compare: (a, b) {
      final byCount = b.occurrences - a.occurrences;
      if (byCount != 0) return byCount;
      final byCycles = b.cyclesObserved - a.cyclesObserved;
      return byCycles != 0 ? byCycles : jsLocaleCompare(a.signal, b.signal);
    },
  );
  return summaries.take(maxSignals).toList();
}

CycleReport buildCycleReport(
  List<DailyLog> logs,
  List<ISODate> periodStarts,
  ISODate today,
) {
  final starts = _uniqueSorted(periodStarts);
  final lengths = [for (final cycle in comparableCycles(starts)) cycle.length];
  final latest = takeLast(lengths, 5);
  final episodes = periodEpisodeDetails(logs);
  final entered = logs.where(dailyLogHasEntry).toList();
  final completeness = trackingCompleteness(entered, today);

  return CycleReport(
    generatedOn: today,
    completedCycleCount: lengths.length,
    averageCycleDays: lengths.isEmpty
        ? null
        : jsRound(latest.sum / latest.length),
    leftOutGaps: leftOutGaps(starts),
    shortestCycleDays: lengths.minOrNull,
    longestCycleDays: lengths.maxOrNull,
    averageBleedingDays: episodes.isEmpty
        ? null
        : jsRound(
                (episodes.map((episode) => episode.days).sum /
                        episodes.length) *
                    10,
              ) /
              10,
    loggedDaysLast90: completeness.daysWithAnyEntry,
    topSignals: symptomFrequency(logs).take(8).toList(),
    sixCycles: cycleWindowStatistics(periodStarts, 6),
    twelveCycles: cycleWindowStatistics(periodStarts, 12),
    bleedingTrend: bleedingTrend(logs, 12),
    completeness: completeness,
    symptomPhaseSummaries: symptomPhaseSummaries(logs, periodStarts),
    fertilitySignals: fertilitySignalSeries(logs, periodStarts),
    patterns: analyzePatterns(logs, periodStarts),
  );
}
