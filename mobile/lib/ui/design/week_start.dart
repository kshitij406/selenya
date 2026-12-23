// Weeks start on the day of the phone's region, also in the date pickers. The
// app's own locale cannot tell, because it is always a kind of English.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/week.dart';

int weekStart(BuildContext context) =>
    firstWeekday(View.of(context).platformDispatcher.locale.countryCode);

class WeekStartLocalizations
    extends LocalizationsDelegate<MaterialLocalizations> {
  const WeekStartLocalizations(this.first);

  /// As in [DateTime.weekday].
  final int first;

  @override
  bool isSupported(Locale locale) => locale.languageCode == 'en';

  @override
  Future<MaterialLocalizations> load(Locale locale) {
    // Loads the names of days and months that the formats below need. It does
    // so at once, and so must this, or the first frame would stay empty.
    unawaited(GlobalMaterialLocalizations.delegate.load(locale));
    return SynchronousFuture(
      _English(first, Intl.canonicalizedLocale('$locale')),
    );
  }

  @override
  bool shouldReload(WeekStartLocalizations old) => old.first != first;
}

class _English extends MaterialLocalizationEn {
  _English(this.first, String name)
    : super(
        localeName: name,
        fullYearFormat: DateFormat.y(name),
        compactDateFormat: DateFormat.yMd(name),
        shortDateFormat: DateFormat.yMMMd(name),
        mediumDateFormat: DateFormat.MMMEd(name),
        longDateFormat: DateFormat.yMMMMEEEEd(name),
        yearMonthFormat: DateFormat.yMMMM(name),
        shortMonthDayFormat: DateFormat.MMMd(name),
        decimalFormat: NumberFormat.decimalPattern(name),
        twoDigitZeroPaddedFormat: NumberFormat('00', name),
      );
  final int first;

  /// Sunday is 0 here.
  @override
  int get firstDayOfWeekIndex => first % 7;
}
