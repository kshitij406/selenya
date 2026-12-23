// Cycle prediction engine. Port of app/src/engine/cycle.ts.
//
// Core logic originally ported (in TS) from Mensinator (MIT,
// github.com/EmmaTellblom/Mensinator). Kotlin quirks are preserved on purpose
// (Long truncation of averages, Int division flooring the luteal mean).
// Blocks marked EXTENSION go beyond that port (see docs/HEALTH_SOURCES.md).
import 'dart:math' as math;

import '../js_math.dart';

/// 'YYYY-MM-DD'.
typedef ISODate = String;

class EngineInput {
  const EngineInput({
    required this.periodStarts,
    required this.ovulations,
    required this.today,
  });

  /// First day of each period, ascending, deduped.
  final List<ISODate> periodStarts;

  /// Ovulation-day estimates supported by retrospective signals such as BBT.
  final List<ISODate> ovulations;
  final ISODate today;
}

class EngineOptions {
  const EngineOptions({
    this.periodHistory,
    this.ovulationHistory,
    this.useLutealCalculation,
    this.defaultLutealDays,
    this.baselineCycleLength,
  });

  final int? periodHistory;
  final int? ovulationHistory;
  final bool? useLutealCalculation;
  final int? defaultLutealDays;

  /// User-entered baseline used only until two real period starts exist.
  /// `num` because the TS accepts any number and truncates/clamps it.
  final num? baselineCycleLength;

  EngineOptions copyWith({bool? useLutealCalculation}) => EngineOptions(
    periodHistory: periodHistory,
    ovulationHistory: ovulationHistory,
    useLutealCalculation: useLutealCalculation ?? this.useLutealCalculation,
    defaultLutealDays: defaultLutealDays,
    baselineCycleLength: baselineCycleLength,
  );
}

class DateWindow {
  const DateWindow({required this.start, required this.end});
  final ISODate start;
  final ISODate end;

  Map<String, Object?> toJson() => {'start': start, 'end': end};
}

enum PredictionSource {
  baseline('baseline'),
  basic('basic'),
  luteal('luteal'),
  insufficientData('insufficient-data');

  const PredictionSource(this.id);
  final String id;
}

class Prediction {
  const Prediction({
    required this.nextPeriodStart,
    required this.ovulationDate,
    required this.fertileWindow,
    required this.uncertaintyDays,
    required this.cycleDay,
    required this.averageCycleLength,
    required this.source,
  });

  final ISODate? nextPeriodStart;
  final ISODate? ovulationDate;
  final DateWindow? fertileWindow;

  /// ± days around nextPeriodStart.
  final int uncertaintyDays;
  final int? cycleDay;
  final num averageCycleLength;
  final PredictionSource source;

  Map<String, Object?> toJson() => {
    'nextPeriodStart': nextPeriodStart,
    'ovulationDate': ovulationDate,
    'fertileWindow': fertileWindow?.toJson(),
    'uncertaintyDays': uncertaintyDays,
    'cycleDay': cycleDay,
    'averageCycleLength': averageCycleLength,
    'source': source.id,
  };
}

class TemperatureReading {
  const TemperatureReading({required this.date, required this.bbt});
  final ISODate date;

  /// Basal body temperature in °C ×100.
  final num bbt;
}

const int _msPerDay = 86400000;

/// Longest interval that may still be presented as "your current cycle".
const int maxPlausibleCycleDay = 90;

/// A period start older than this makes every derived "current" figure
/// untrustworthy; the app shows a "resume tracking" state instead.
const int staleHistoryDays = 90;

/// How long a period estimate stays meaningful after its upper uncertainty
/// bound passes.
const int lateForecastGraceDays = 21;

final _datePattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

/// Whether [text] is a day that exists, so not 2026-02-31.
bool isCalendarDate(String text) =>
    _datePattern.hasMatch(text) && fromEpochDay(toEpochDay(text)) == text;

int toEpochDay(ISODate d) {
  final parts = d.split('-').map(int.parse).toList();
  return DateTime.utc(parts[0], parts[1], parts[2]).millisecondsSinceEpoch ~/
      _msPerDay;
}

ISODate fromEpochDay(int n) {
  final dt = DateTime.fromMillisecondsSinceEpoch(n * _msPerDay, isUtc: true);
  return '${dt.year.toString().padLeft(4, '0')}-'
      '${dt.month.toString().padLeft(2, '0')}-'
      '${dt.day.toString().padLeft(2, '0')}';
}

ISODate addDays(ISODate d, int n) => fromEpochDay(toEpochDay(d) + n);

int daysBetween(ISODate a, ISODate b) => toEpochDay(b) - toEpochDay(a);

/// Conservative biphasic BBT shift: three consecutive readings at least
/// 0.2 °C above the mean of the preceding 4–6 readings. Returns the day before
/// the first high reading. Isolated spikes are ignored.
List<ISODate> detectBbtShiftEstimates(List<TemperatureReading> readings) {
  final sorted = [...readings]..sort((a, b) => a.date.compareTo(b.date));
  final shifts = <ISODate>[];
  num lastShiftEpoch = double.negativeInfinity;

  for (var i = 4; i <= sorted.length - 3; i++) {
    final baseline = sorted.sublist(math.max(0, i - 6), i);
    final high = sorted.sublist(i, i + 3);
    bool contiguous(List<TemperatureReading> xs) {
      for (var j = 1; j < xs.length; j++) {
        if (daysBetween(xs[j - 1].date, xs[j].date) > 2) return false;
      }
      return true;
    }

    if (!contiguous(baseline) || !contiguous(high)) continue;

    final baselineMean =
        baseline.fold<num>(0, (s, r) => s + r.bbt) / baseline.length;
    if (!high.every((r) => r.bbt >= baselineMean + 20)) continue;

    final ovulation = addDays(high[0].date, -1);
    final epoch = toEpochDay(ovulation);
    if (epoch - lastShiftEpoch >= 14) {
      shifts.add(ovulation);
      lastShiftEpoch = epoch;
    }
  }
  return shifts;
}

/// Mirrors getLatestXPeriodStart(x): the last x+1 start dates.
List<ISODate> _latestPeriodStarts(List<ISODate> periodStarts, int x) {
  final n = x + 1;
  return n >= periodStarts.length
      ? [...periodStarts]
      : periodStarts.sublist(periodStarts.length - n);
}

double _average(List<num> xs) => xs.fold<num>(0, (a, b) => a + b) / xs.length;

List<int> _consecutiveDiffs(List<ISODate> dates) => [
  for (var i = 0; i < dates.length - 1; i++)
    daysBetween(dates[i], dates[i + 1]),
];

List<T> _takeLast<T>(List<T> xs, int n) {
  // JS `slice(-n)`; note slice(-0) returns the whole array.
  if (n <= 0 || n >= xs.length) return [...xs];
  return xs.sublist(xs.length - n);
}

num averageCycleLength(List<ISODate> periodStarts, [int periodHistory = 5]) {
  final dates = _latestPeriodStarts(periodStarts, periodHistory);
  if (dates.length < 2) return 0;
  return _average(_consecutiveDiffs(dates));
}

/// Days from the previous period start to each ovulation, averaged (2 dp).
num averageFollicularGrowthInDays(
  List<ISODate> periodStarts,
  List<ISODate> ovulations, [
  int ovulationHistory = 5,
]) {
  final dates = _takeLast(ovulations, ovulationHistory);
  if (dates.isEmpty) return 0;
  final growth = <int>[];
  for (final d in dates) {
    final prevStart = firstPreviousPeriodDate(periodStarts, d);
    if (prevStart != null) growth.add(daysBetween(prevStart, d));
  }
  if (growth.isEmpty) return 0;
  return jsRound2(_average(growth));
}

/// Last period start on or before `date`.
ISODate? firstPreviousPeriodDate(List<ISODate> periodStarts, ISODate date) {
  ISODate? found;
  final target = toEpochDay(date);
  for (final p in periodStarts) {
    if (toEpochDay(p) <= target) {
      found = p;
    } else {
      break;
    }
  }
  return found;
}

/// First period start strictly after `date`.
ISODate? firstNextPeriodDate(List<ISODate> periodStarts, ISODate date) {
  final target = toEpochDay(date);
  for (final p in periodStarts) {
    if (toEpochDay(p) > target) return p;
  }
  return null;
}

List<ISODate> _ovulationsWithPeriod(
  List<ISODate> periodStarts,
  List<ISODate> ovulations,
  int x,
) => _takeLast(
  ovulations
      .where((o) => firstNextPeriodDate(periodStarts, o) != null)
      .toList(),
  x,
);

int? _clampBaseline(num? baselineCycleLength) {
  if (baselineCycleLength == null || !baselineCycleLength.isFinite) return null;
  return math.min(60, math.max(15, jsTrunc(baselineCycleLength)));
}

ISODate? _basicNextPeriod(
  List<ISODate> periodStarts,
  int periodHistory,
  num? baselineCycleLength,
) {
  final dates = _latestPeriodStarts(periodStarts, periodHistory);
  if (dates.length < 2) {
    final baseline = _clampBaseline(baselineCycleLength);
    // TS: `baseline ? ... : null` — 0 is impossible after the clamp.
    return dates.length == 1 && baseline != null
        ? addDays(dates[0], baseline)
        : null;
  }
  final avg = _average(_consecutiveDiffs(dates));
  // Kotlin: averageLength.toLong() — truncates toward zero.
  return addDays(dates.last, jsTrunc(avg));
}

ISODate? _lutealNextPeriod(
  List<ISODate> periodStarts,
  List<ISODate> ovulations,
  int ovulationHistory,
) {
  final ovsWithPeriod = _ovulationsWithPeriod(
    periodStarts,
    ovulations,
    ovulationHistory,
  );
  if (ovsWithPeriod.isEmpty) return null;

  var lutealSum = 0;
  for (final o in ovsWithPeriod) {
    final next = firstNextPeriodDate(periodStarts, o);
    lutealSum += next == null ? 0 : daysBetween(o, next);
  }
  // Kotlin: Int / Int — floors.
  final avgLuteal = (lutealSum / ovsWithPeriod.length).floor();

  if (ovulations.isEmpty) return null;
  final lastOvulation = ovulations.last;

  final lastPeriodStart = periodStarts.isEmpty ? null : periodStarts.last;
  if (lastPeriodStart != null &&
      toEpochDay(lastPeriodStart) > toEpochDay(lastOvulation)) {
    final growth = averageFollicularGrowthInDays(
      periodStarts,
      ovulations,
      ovulationHistory,
    );
    final expectedOvulation = addDays(lastPeriodStart, jsTrunc(growth));
    return addDays(expectedOvulation, avgLuteal);
  }
  return addDays(lastOvulation, avgLuteal);
}

ISODate? predictNextPeriod(
  EngineInput input, [
  EngineOptions opts = const EngineOptions(),
]) {
  final periodHistory = opts.periodHistory ?? 5;
  final ovulationHistory = opts.ovulationHistory ?? 5;
  final useLuteal = opts.useLutealCalculation ?? false;
  if (hasStaleHistory(input.periodStarts, input.today)) return null;

  final candidate = useLuteal && input.periodStarts.length >= 2
      ? _lutealNextPeriod(
          input.periodStarts,
          input.ovulations,
          ovulationHistory,
        )
      : _basicNextPeriod(
          input.periodStarts,
          periodHistory,
          opts.baselineCycleLength,
        );

  if (candidate == null) return null;
  final band = uncertaintyDays(input.periodStarts, periodHistory);
  return isForecastAnchorLive(candidate, input.today, band) ? candidate : null;
}

ISODate? predictOvulation(
  EngineInput input, [
  EngineOptions opts = const EngineOptions(),
]) {
  final ovulationHistory = opts.ovulationHistory ?? 5;
  final defaultLutealDays = opts.defaultLutealDays ?? 14;
  final periodStarts = input.periodStarts;
  final ovulations = input.ovulations;
  final predictedPeriod = predictNextPeriod(input, opts);

  if (ovulations.length >= 2 && periodStarts.length >= 2) {
    final lastOvulation = ovulations.last;
    final lastPeriodStart = periodStarts.last;
    final growth = jsTrunc(
      averageFollicularGrowthInDays(periodStarts, ovulations, ovulationHistory),
    );
    if (growth > 0) {
      if (toEpochDay(lastOvulation) < toEpochDay(lastPeriodStart)) {
        return addDays(lastPeriodStart, growth);
      }
      if (predictedPeriod != null) return addDays(predictedPeriod, growth);
    }
    return null;
  }

  // EXTENSION: calendar fallback used until real ovulation data exists.
  if (predictedPeriod != null) {
    return addDays(predictedPeriod, -defaultLutealDays);
  }
  return null;
}

/// 1-based cycle day, never for future dates, bounded by
/// [maxPlausibleCycleDay].
int? getCycleDay(List<ISODate> periodStarts, ISODate date, ISODate today) {
  if (toEpochDay(date) > toEpochDay(today)) return null;
  final lastStart = firstPreviousPeriodDate(periodStarts, date);
  if (lastStart == null) return null;
  final day = daysBetween(lastStart, date) + 1;
  if (day < 1 || day > maxPlausibleCycleDay) return null;
  return day;
}

int? daysSinceLastPeriodStart(List<ISODate> periodStarts, ISODate today) {
  final sorted = [...periodStarts]..sort();
  final lastStart = firstPreviousPeriodDate(sorted, today);
  return lastStart == null ? null : daysBetween(lastStart, today);
}

bool hasStaleHistory(List<ISODate> periodStarts, ISODate today) {
  final elapsed = daysSinceLastPeriodStart(periodStarts, today);
  return elapsed != null && elapsed > staleHistoryDays;
}

bool isForecastAnchorLive(ISODate anchor, ISODate today, num band) {
  final expiry =
      toEpochDay(anchor) + math.max(0, jsTrunc(band)) + lateForecastGraceDays;
  return toEpochDay(today) <= expiry;
}

/* ------------------------------ EXTENSIONS ------------------------------ */

/// Six-day fertile window: ovulation −5 … ovulation.
DateWindow fertileWindow(ISODate ovulation) =>
    DateWindow(start: addDays(ovulation, -5), end: ovulation);

/// ± band on the period prediction: 5 until ≥3 completed cycles, then the
/// sample stddev of recent cycle lengths, clamped to 2–9.
int uncertaintyDays(List<ISODate> periodStarts, [int periodHistory = 5]) {
  final diffs = _consecutiveDiffs(
    _latestPeriodStarts(periodStarts, periodHistory),
  );
  if (diffs.length < 3) return 5;
  final mean = _average(diffs);
  final variance =
      _average(diffs.map((d) => math.pow(d - mean, 2)).toList()) *
      (diffs.length / (diffs.length - 1));
  return math.min(9, math.max(2, jsRound(math.sqrt(variance))));
}

/// Only shift the stored cycle length after 3 consecutive cycles deviating by
/// more than `tolerance` days.
num recalibrateBaseline(
  num baseline,
  List<num> recentCycleLengths, [
  num tolerance = 2,
]) {
  final last3 = _takeLast(recentCycleLengths, 3);
  if (last3.length < 3) return baseline;
  if (last3.every((len) => (len - baseline).abs() > tolerance)) {
    return jsRound(_average(last3));
  }
  return baseline;
}

/// One-call summary for the UI.
Prediction predict(
  EngineInput input, [
  EngineOptions opts = const EngineOptions(),
]) {
  final useLuteal = opts.useLutealCalculation ?? input.ovulations.length >= 2;
  final merged = opts.copyWith(useLutealCalculation: useLuteal);
  final baselineCycleLength = _clampBaseline(merged.baselineCycleLength) ?? 0;
  final periodHistory = merged.periodHistory ?? 5;

  final nextPeriodStart = predictNextPeriod(input, merged);
  final ovulationDate = predictOvulation(input, merged);
  final avg = averageCycleLength(input.periodStarts, periodHistory);
  return Prediction(
    nextPeriodStart: nextPeriodStart,
    ovulationDate: ovulationDate,
    fertileWindow: ovulationDate != null ? fertileWindow(ovulationDate) : null,
    uncertaintyDays: uncertaintyDays(input.periodStarts, periodHistory),
    cycleDay: getCycleDay(input.periodStarts, input.today, input.today),
    // TS: `avg || baseline` — 0 (and NaN) fall through.
    averageCycleLength: (avg == 0 || avg.isNaN) ? baselineCycleLength : avg,
    source: nextPeriodStart == null
        ? PredictionSource.insufficientData
        : input.periodStarts.length < 2
        ? PredictionSource.baseline
        : useLuteal
        ? PredictionSource.luteal
        : PredictionSource.basic,
  );
}
