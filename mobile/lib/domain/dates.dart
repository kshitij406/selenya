// Display formatting for calendar dates. Port of app/src/lib/dates.ts.
import 'package:intl/intl.dart';

import 'engine/cycle.dart';

/// The device's calendar date, not the UTC date.
ISODate isoDateOf(DateTime local) =>
    '${local.year.toString().padLeft(4, '0')}-'
    '${local.month.toString().padLeft(2, '0')}-'
    '${local.day.toString().padLeft(2, '0')}';

ISODate localToday() => isoDateOf(DateTime.now());

DateTime dateOf(ISODate iso) {
  final [year, month, day] = iso.split('-').map(int.parse).toList();
  return DateTime(year, month, day);
}

/// "Jul 26"
String formatShort(ISODate iso, [String? locale]) =>
    DateFormat.MMMd(locale).format(dateOf(iso));

/// "Sunday, July 26"
String formatLong(ISODate iso, [String? locale]) =>
    DateFormat.MMMMEEEEd(locale).format(dateOf(iso));

/// "July 2026"; [month] is 1–12.
String monthLabel(int year, int month, [String? locale]) =>
    DateFormat.yMMMM(locale).format(DateTime(year, month));

/// "S" for Sunday.
String weekdayNarrow(ISODate iso, [String? locale]) =>
    DateFormat('EEEEE', locale).format(dateOf(iso));
