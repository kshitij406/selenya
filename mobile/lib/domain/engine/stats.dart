// Descriptive cycle statistics. Port of app/src/engine/stats.ts.
import 'dart:math' as math;

import 'package:collection/collection.dart';

import '../daily_log.dart';
import '../js_math.dart';
import 'cycle.dart';

class CompletedCycle {
  const CompletedCycle({required this.start, required this.length});
  final ISODate start;

  /// Days from this start to the next one.
  final int length;

  Map<String, Object?> toJson() => {'start': start, 'length': length};
}

List<CompletedCycle> completedCycles(List<ISODate> periodStarts) => [
  for (var i = 0; i < periodStarts.length - 1; i++)
    CompletedCycle(
      start: periodStarts[i],
      length: daysBetween(periodStarts[i], periodStarts[i + 1]),
    ),
];

/// Fewer days than this between two starts is one bleeding logged as two.
const _shortestComparable = 15;

/// The completed cycles that can be compared. A gap longer than
/// [maxPlausibleCycleDay] is a pregnancy, a break or a missing entry.
List<CompletedCycle> comparableCycles(List<ISODate> periodStarts) => [
  for (final cycle in completedCycles(periodStarts))
    if (cycle.length >= _shortestComparable &&
        cycle.length <= maxPlausibleCycleDay)
      cycle,
];

/// How to say that [gaps] are missing from the figures. A long one can matter
/// to a clinician, so its length is there.
String leftOutNote(List<int> gaps) =>
    '${gaps.length} ${gaps.length == 1 ? 'gap was' : 'gaps were'} left out, '
    'the longest ${gaps.max} days. Period starts under $_shortestComparable or '
    'over $maxPlausibleCycleDay days apart are not counted as one cycle.';

/// The gaps that [comparableCycles] leaves out, in days.
List<int> leftOutGaps(List<ISODate> periodStarts) => [
  for (final cycle in completedCycles(periodStarts))
    if (cycle.length < _shortestComparable ||
        cycle.length > maxPlausibleCycleDay)
      cycle.length,
];

class PeriodEpisode {
  PeriodEpisode({required this.start, required this.days});
  final ISODate start;
  int days;

  Map<String, Object?> toJson() => {'start': start, 'days': days};
}

/// Whether [date] continues bleeding that began on [start] and has lasted
/// [days] so far.
bool _continues(ISODate start, int days, ISODate date) =>
    daysBetween(start, date) - days <= joinedGapDays;

/// Bleedings with their length from the first to the last day. A short gap
/// without entries does not split one.
List<PeriodEpisode> periodEpisodes(List<ISODate> flowDates) {
  final out = <PeriodEpisode>[];
  for (final date in [...flowDates]..sort()) {
    final last = out.lastOrNull;
    if (last != null && _continues(last.start, last.days, date)) {
      last.days = daysBetween(last.start, date) + 1;
    } else {
      out.add(PeriodEpisode(start: date, days: 1));
    }
  }
  return out;
}

enum TrendDirection {
  shorter('shorter'),
  stable('stable'),
  longer('longer'),
  insufficientData('insufficient-data');

  const TrendDirection(this.id);
  final String id;
}

double _rounded1(num value) => jsRound(value * 10) / 10;

num? _median(List<num> values) {
  if (values.isEmpty) return null;
  final sorted = [...values]..sort();
  final middle = sorted.length ~/ 2;
  return sorted.length.isOdd
      ? sorted[middle]
      : _rounded1((sorted[middle - 1] + sorted[middle]) / 2);
}

double? _linearSlope(List<int> values) {
  if (values.length < 3) return null;
  final xMean = (values.length - 1) / 2;
  final yMean = values.sum / values.length;
  var numerator = 0.0;
  var denominator = 0.0;
  for (final (index, value) in values.indexed) {
    numerator += (index - xMean) * (value - yMean);
    denominator += (index - xMean) * (index - xMean);
  }
  return denominator != 0 ? numerator / denominator : 0;
}

/// Requires a 0.75-day-per-cycle slope so tiny changes are not presented as a
/// meaningful direction.
TrendDirection _directionFor(double? slope) => slope == null
    ? TrendDirection.insufficientData
    : slope <= -0.75
    ? TrendDirection.shorter
    : slope >= 0.75
    ? TrendDirection.longer
    : TrendDirection.stable;

class CycleWindowStatistics {
  const CycleWindowStatistics({
    required this.windowCycles,
    required this.sampleSize,
    required this.averageDays,
    required this.medianDays,
    required this.shortestDays,
    required this.longestDays,
    required this.rangeDays,
    required this.trendDaysPerCycle,
    required this.trendDirection,
    required this.methodology,
  });

  /// Requested lookback: 6 or 12.
  final int windowCycles;
  final int sampleSize;
  final num? averageDays;
  final num? medianDays;
  final int? shortestDays;
  final int? longestDays;
  final int? rangeDays;

  /// Least-squares direction in days per completed cycle. Descriptive only.
  final num? trendDaysPerCycle;
  final TrendDirection trendDirection;
  final String methodology;

  Map<String, Object?> toJson() => {
    'windowCycles': windowCycles,
    'sampleSize': sampleSize,
    'averageDays': averageDays,
    'medianDays': medianDays,
    'shortestDays': shortestDays,
    'longestDays': longestDays,
    'rangeDays': rangeDays,
    'trendDaysPerCycle': trendDaysPerCycle,
    'trendDirection': trendDirection.id,
    'methodology': methodology,
  };
}

/// Describes the latest six or twelve completed cycles.
CycleWindowStatistics cycleWindowStatistics(
  List<ISODate> periodStarts,
  int windowCycles,
) {
  final starts = periodStarts.toSet().toList()..sort();
  return cycleLengthStatistics([
    for (final cycle in comparableCycles(starts)) cycle.length,
  ], windowCycles);
}

/// The same for [allLengths], the oldest first.
CycleWindowStatistics cycleLengthStatistics(
  List<int> allLengths,
  int windowCycles,
) {
  final lengths = takeLast(allLengths, windowCycles);
  final slope = _linearSlope(lengths);
  final empty = lengths.isEmpty;
  return CycleWindowStatistics(
    windowCycles: windowCycles,
    sampleSize: lengths.length,
    averageDays: empty ? null : _rounded1(lengths.sum / lengths.length),
    medianDays: _median(lengths),
    shortestDays: empty ? null : lengths.min,
    longestDays: empty ? null : lengths.max,
    rangeDays: empty ? null : lengths.max - lengths.min,
    trendDaysPerCycle: slope == null ? null : _rounded1(slope),
    trendDirection: _directionFor(slope),
    methodology:
        'Uses the latest ${math.min(lengths.length, windowCycles)} completed '
        'cycle${lengths.length == 1 ? '' : 's'}. Direction is a descriptive '
        'straight-line slope, not a forecast or diagnosis.',
  );
}

/// Ranks flow levels; unknown stored values rank lowest.
const Map<String, int> flowWeight = {
  'light': 1,
  'medium': 2,
  'heavy': 3,
  'clots': 4,
};

class PeriodEpisodeDetail {
  PeriodEpisodeDetail({
    required this.start,
    required this.days,
    required this.knownFlowDays,
    required this.heaviestFlow,
    required this.heavyOrClotDays,
  });
  final ISODate start;
  int days;
  int knownFlowDays;
  String heaviestFlow;
  int heavyOrClotDays;

  Map<String, Object?> toJson() => {
    'start': start,
    'days': days,
    'knownFlowDays': knownFlowDays,
    'heaviestFlow': heaviestFlow,
    'heavyOrClotDays': heavyOrClotDays,
  };
}

class BleedingTrendSummary {
  const BleedingTrendSummary({
    required this.episodes,
    required this.averageDays,
    required this.averageKnownFlowDays,
    required this.latestDays,
    required this.lengthTrendDaysPerEpisode,
    required this.direction,
  });
  final List<PeriodEpisodeDetail> episodes;
  final num? averageDays;
  final num? averageKnownFlowDays;
  final int? latestDays;
  final num? lengthTrendDaysPerEpisode;
  final TrendDirection direction;

  int get sampleSize => episodes.length;
  String get methodology =>
      'Dates with a selected flow level are treated as one episode when at most two days without one lie between them. Those days count in its length. Light bleeding between periods is left out.';

  Map<String, Object?> toJson() => {
    'episodes': [for (final episode in episodes) episode.toJson()],
    'sampleSize': sampleSize,
    'averageDays': averageDays,
    'averageKnownFlowDays': averageKnownFlowDays,
    'latestDays': latestDays,
    'lengthTrendDaysPerEpisode': lengthTrendDaysPerEpisode,
    'direction': direction.id,
    'methodology': methodology,
  };
}

/// Each period with its length and amount. Light bleeding between periods is
/// not one.
List<PeriodEpisodeDetail> periodEpisodeDetails(List<DailyLog> logs) {
  final flowLogs = logs.where((log) => log.flow?.isNotEmpty ?? false).toList();
  mergeSort(flowLogs, compare: (a, b) => a.date.compareTo(b.date));
  final starts = periodStartsFromLogs(flowLogs).toSet();
  final episodes = <PeriodEpisodeDetail>[];
  for (final log in flowLogs) {
    final flow = log.flow!;
    final heavy = flow == 'heavy' || flow == 'clots' ? 1 : 0;
    final latest = episodes.lastOrNull;
    if (!starts.contains(log.date)) {
      if (latest == null || !_continues(latest.start, latest.days, log.date)) {
        continue;
      }
      latest
        ..days = daysBetween(latest.start, log.date) + 1
        ..knownFlowDays += 1
        ..heavyOrClotDays += heavy;
      if ((flowWeight[flow] ?? 0) > (flowWeight[latest.heaviestFlow] ?? 0)) {
        latest.heaviestFlow = flow;
      }
      continue;
    }
    episodes.add(
      PeriodEpisodeDetail(
        start: log.date,
        days: 1,
        knownFlowDays: 1,
        heaviestFlow: flow,
        heavyOrClotDays: heavy,
      ),
    );
  }
  return episodes;
}

BleedingTrendSummary bleedingTrend(
  List<DailyLog> logs, [
  int windowEpisodes = 6,
]) {
  final episodes = takeLast(periodEpisodeDetails(logs), windowEpisodes);
  final lengths = [for (final episode in episodes) episode.days];
  final slope = _linearSlope(lengths);
  return BleedingTrendSummary(
    episodes: episodes,
    averageDays: lengths.isEmpty
        ? null
        : _rounded1(lengths.sum / lengths.length),
    averageKnownFlowDays: episodes.isEmpty
        ? null
        : _rounded1(
            episodes.map((episode) => episode.knownFlowDays).sum /
                episodes.length,
          ),
    latestDays: lengths.lastOrNull,
    lengthTrendDaysPerEpisode: slope == null ? null : _rounded1(slope),
    direction: _directionFor(slope),
  );
}

class TrackingCompleteness {
  const TrackingCompleteness({
    required this.windowDays,
    required this.daysWithAnyEntry,
    required this.completeCheckInDays,
  });
  final int windowDays;
  final int daysWithAnyEntry;
  final int completeCheckInDays;

  int get entryCoveragePercent =>
      jsRound((daysWithAnyEntry / windowDays) * 100);
  int get completeCoveragePercent =>
      jsRound((completeCheckInDays / windowDays) * 100);
  bool get phaseComparisonReady => completeCheckInDays >= 14;
  String get methodology =>
      'Entry coverage counts any saved day. Complete coverage counts only days explicitly marked complete; an unlogged or partial day is never treated as symptom-free.';

  Map<String, Object?> toJson() => {
    'windowDays': windowDays,
    'daysWithAnyEntry': daysWithAnyEntry,
    'completeCheckInDays': completeCheckInDays,
    'entryCoveragePercent': entryCoveragePercent,
    'completeCoveragePercent': completeCoveragePercent,
    'phaseComparisonReady': phaseComparisonReady,
    'methodology': methodology,
  };
}

/// Distinguishes an explicit complete check-in from a partially logged day.
TrackingCompleteness trackingCompleteness(
  List<DailyLog> logs,
  ISODate today, [
  int windowDays = 90,
]) {
  final end = toEpochDay(today);
  final start = end - (windowDays - 1);
  final inWindow = logs.where((log) {
    final epoch = toEpochDay(log.date);
    return epoch >= start && epoch <= end;
  });
  return TrackingCompleteness(
    windowDays: windowDays,
    daysWithAnyEntry: inWindow.map((log) => log.date).toSet().length,
    completeCheckInDays: inWindow
        .where((log) => log.checkInComplete == true)
        .map((log) => log.date)
        .toSet()
        .length,
  );
}

class FertilitySignalPoint {
  const FertilitySignalPoint({
    required this.date,
    required this.cycleStart,
    required this.cycleDay,
    this.bbtCelsius,
    this.opk,
  });
  final ISODate date;
  final ISODate? cycleStart;
  final int? cycleDay;
  final num? bbtCelsius;
  final String? opk;

  Map<String, Object?> toJson() => {
    'date': date,
    'cycleStart': cycleStart,
    'cycleDay': cycleDay,
    'bbtCelsius': bbtCelsius,
    'opk': opk,
  };
}

/// A plotting series only. It does not confirm ovulation or infer pregnancy.
List<FertilitySignalPoint> fertilitySignalSeries(
  List<DailyLog> logs,
  List<ISODate> periodStarts,
) {
  final starts = periodStarts.toSet().toList()..sort();
  final signals = logs
      .where((log) => log.bbt != null || log.opk != null)
      .toList();
  mergeSort(signals, compare: (a, b) => a.date.compareTo(b.date));
  return [
    for (final log in signals)
      () {
        final cycleStart = starts.lastWhereOrNull(
          (start) => start.compareTo(log.date) <= 0,
        );
        return FertilitySignalPoint(
          date: log.date,
          cycleStart: cycleStart,
          cycleDay: cycleStart == null
              ? null
              : daysBetween(cycleStart, log.date) + 1,
          bbtCelsius: log.bbt == null ? null : log.bbt! / 100,
          opk: log.opk,
        );
      }(),
  ];
}

class SignalCount {
  const SignalCount({required this.name, required this.count});
  final String name;
  final int count;

  Map<String, Object?> toJson() => {'name': name, 'count': count};
}

List<SignalCount> symptomFrequency(List<DailyLog> logs) {
  final counts = <String, int>{};
  for (final log in logs) {
    for (final signal in [...?log.symptoms, ...?log.moods, ...?log.events]) {
      counts[signal] = (counts[signal] ?? 0) + 1;
    }
  }
  final out = [
    for (final entry in counts.entries)
      SignalCount(name: entry.key, count: entry.value),
  ];
  mergeSort(out, compare: (a, b) => b.count - a.count);
  return out;
}

class IrregularityReport {
  const IrregularityReport({
    required this.rangeDays,
    required this.classification,
  });

  /// Range (max−min) of recent cycle lengths.
  final int rangeDays;

  /// regular | somewhat-irregular | irregular | insufficient-data
  final String classification;

  Map<String, Object?> toJson() => {
    'rangeDays': rangeDays,
    'classification': classification,
  };
}

/// Irregularity signal following the common clinical framing: persistent
/// variation of seven days or more. Informational only, never diagnostic.
IrregularityReport irregularity(List<ISODate> periodStarts, [int window = 6]) {
  final lengths = takeLast(
    comparableCycles(periodStarts),
    window,
  ).map((cycle) => cycle.length).toList();
  if (lengths.length < 3) {
    return const IrregularityReport(
      rangeDays: 0,
      classification: 'insufficient-data',
    );
  }
  final range = lengths.max - lengths.min;
  return IrregularityReport(
    rangeDays: range,
    classification: range < 4
        ? 'regular'
        : range < 7
        ? 'somewhat-irregular'
        : 'irregular',
  );
}

/// Share of days with any perimenopause-associated symptom, scaled 0–10.
int periSeverityScore(List<DailyLog> logs, List<String> periSymptoms) {
  if (logs.isEmpty) return 0;
  final days = logs
      .where(
        (log) => [...?log.symptoms, ...?log.moods].any(periSymptoms.contains),
      )
      .length;
  return jsRound((days / logs.length) * 10);
}
