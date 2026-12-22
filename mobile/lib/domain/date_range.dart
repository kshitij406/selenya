// Report date-range selection. Port of app/src/lib/dateRange.ts.
import 'package:collection/collection.dart';

import 'engine/cycle.dart';

class RangePreset {
  const RangePreset(this.id, this.label, [this.days]);

  /// last-30-days | last-3-months | last-6-months | last-12-months | all |
  /// custom
  final String id;
  final String label;

  /// Days back from today, inclusive. Null for `all` and `custom`.
  final int? days;

  Map<String, Object?> toJson() => {'id': id, 'label': label, 'days': days};
}

const List<RangePreset> rangePresets = [
  RangePreset('last-30-days', '30 days', 30),
  RangePreset('last-3-months', '3 months', 90),
  RangePreset('last-6-months', '6 months', 182),
  RangePreset('last-12-months', '12 months', 365),
  RangePreset('all', 'All time'),
  RangePreset('custom', 'Custom'),
];

const String defaultRangePreset = 'last-6-months';

final RegExp _isoPattern = RegExp(r'^\d{4}-\d{2}-\d{2}$');

bool isISODate(Object? value) => value is String && _isoPattern.hasMatch(value);

/// Orders the bounds and never lets a range end in the future.
DateWindow normalizeRange(ISODate start, ISODate end, ISODate today) {
  final ordered = toEpochDay(start) <= toEpochDay(end);
  final low = ordered ? start : end;
  final high = ordered ? end : start;
  final cappedEnd = toEpochDay(high) > toEpochDay(today) ? today : high;
  return DateWindow(
    start: toEpochDay(low) > toEpochDay(cappedEnd) ? cappedEnd : low,
    end: cappedEnd,
  );
}

/// Resolves a preset to concrete bounds. `all` spans from the earliest entry
/// and collapses to today when there is none.
DateWindow resolveRange({
  required String preset,
  required ISODate today,
  String? customStart,
  String? customEnd,
  ISODate? earliestEntry,
}) {
  if (preset == 'custom') {
    return normalizeRange(
      isISODate(customStart) ? customStart! : addDays(today, -29),
      isISODate(customEnd) ? customEnd! : today,
      today,
    );
  }
  if (preset == 'all') {
    return normalizeRange(
      isISODate(earliestEntry) ? earliestEntry! : today,
      today,
      today,
    );
  }
  final days =
      rangePresets.firstWhereOrNull((item) => item.id == preset)?.days ?? 182;
  return normalizeRange(addDays(today, -(days - 1)), today, today);
}

/// Inclusive day count. A single-day range is 1, never 0.
int rangeLengthDays(DateWindow range) =>
    daysBetween(range.start, range.end) + 1;

bool isWithinRange(ISODate date, DateWindow range) {
  final epoch = toEpochDay(date);
  return epoch >= toEpochDay(range.start) && epoch <= toEpochDay(range.end);
}

List<ISODate> filterDatesByRange(List<ISODate> dates, DateWindow range) => [
  for (final date in dates)
    if (isWithinRange(date, range)) date,
];

const List<String> _months = [
  'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
  'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
];

/// Human-readable span for the report header, always in English because it
/// lands in a doctor-facing document.
String describeRange(DateWindow range) {
  String format(ISODate iso, {required bool withYear}) {
    final [year, month, day] = iso.split('-').map(int.parse).toList();
    return '${_months[month - 1]} $day${withYear ? ', $year' : ''}';
  }

  final sameYear = range.start.substring(0, 4) == range.end.substring(0, 4);
  if (range.start == range.end) {
    return '${format(range.start, withYear: true)} (1 day)';
  }
  return '${format(range.start, withYear: !sameYear)} – '
      '${format(range.end, withYear: true)} (${rangeLengthDays(range)} days)';
}
