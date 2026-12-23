// What the home screen widget may show. Port of CycleWidgetSnapshot in
// app/src/native/widgets.ts and of the code in Today.tsx that fills it.
import 'daily_log.dart';
import 'engine/cycle.dart';
import 'engine/day_safety.dart';
import 'engine/forecast.dart';
import 'engine/pregnancy.dart';
import 'js_text.dart';

String _clip(String text, int length) {
  final trimmed = text.trim();
  return trimmed.length > length ? trimmed.substring(0, length) : trimmed;
}

/// Holds only the redacted summary, never a day's log.
class CycleWidgetSnapshot {
  CycleWidgetSnapshot({
    required this.generatedAt,
    required String headline,
    String? detail,
    int? cycleDay,
    this.phase,
    this.nextPeriodDate,
    this.fertileToday,
    this.accent,
    this.days = const {},
  }) : headline = _clip(headline, 80),
       detail = detail == null ? null : _clip(detail, 140),
       cycleDay = cycleDay?.clamp(1, 999);

  final String generatedAt;
  final String headline;
  final String? detail;
  final int? cycleDay;

  /// period | follicular | fertile | ovulation | luteal | pregnancy
  final String? phase;
  final ISODate? nextPeriodDate;
  final bool? fertileToday;
  final String? accent;

  /// The headline and detail of each day from today on. The widget is drawn
  /// without the app, and shows the text of the day it is.
  final Map<ISODate, (String, String)> days;

  Map<String, Object?> toJson() => {
    'generatedAt': generatedAt,
    'headline': headline,
    'detail': ?detail,
    'cycleDay': ?cycleDay,
    'phase': ?phase,
    'nextPeriodDate': ?nextPeriodDate,
    'fertileToday': ?fertileToday,
    'accent': ?accent,
    'days': {
      for (final MapEntry(:key, :value) in days.entries)
        key: [value.$1, value.$2],
    },
  };
}

String pregnancyDatingStatus(PregnancyDatingResult dating) =>
    dating.provisional ? 'provisional estimate' : 'clinician assigned';

/// How many days of text the widget gets. After them it asks to open the app.
const widgetDaysAhead = 14;

CycleWidgetSnapshot pregnancyWidgetSnapshot(
  PregnancyTimeline? pregnancy,
  ISODate today,
  DateTime now,
) {
  final days = {
    if (pregnancy != null)
      for (var ahead = 0; ahead < widgetDaysAhead; ahead++)
        addDays(today, ahead): _pregnancyText(pregnancy, ahead),
  };
  final (headline, detail) =
      days[today] ?? ('Open Selenya', 'Review your pregnancy timeline.');
  return CycleWidgetSnapshot(
    generatedAt: jsIsoString(now),
    headline: headline,
    detail: detail,
    phase: 'pregnancy',
    accent: 'apricot',
    days: days,
  );
}

/// After a pregnancy has ended: nothing about it, a cycle or a date.
CycleWidgetSnapshot quietWidgetSnapshot(ISODate today, DateTime now) {
  const text = ('Selenya', 'Tap to open.');
  return CycleWidgetSnapshot(
    generatedAt: jsIsoString(now),
    headline: text.$1,
    detail: text.$2,
    accent: 'teal',
    days: {
      for (var ahead = 0; ahead < widgetDaysAhead; ahead++)
        addDays(today, ahead): text,
    },
  );
}

/// [left] and [past] count to and from the due date. One of them is 0 or less.
String dueDistance(int left, int past, String due) => switch (left) {
  > 1 => '$left days to $due',
  1 => '1 day to $due',
  _ when past <= 0 => 'Today is $due',
  _ => '$past ${past == 1 ? 'day' : 'days'} past $due',
};

(String, String) _pregnancyText(PregnancyTimeline pregnancy, int ahead) {
  final day = pregnancy.week * 7 + pregnancy.dayOfWeek + ahead;
  final due = pregnancy.dating.provisional
      ? 'your estimated due date'
      : 'your due date';
  return (
    '${day ~/ 7} weeks, ${day % 7} days',
    '${dueDistance(pregnancy.daysRemaining - ahead, day - gestationDays, due)}'
        ' · ${pregnancyDatingStatus(pregnancy.dating)}',
  );
}

CycleWidgetSnapshot cycleWidgetSnapshot(
  Forecast forecast,
  List<DailyLog> logs,
  DateTime now,
) {
  final prediction = forecast.prediction;
  final today = forecast.today;
  final cycleDay = prediction.cycleDay;
  final bleeding = bleedingLengthOn(today, logs);
  // Bleeding that has gone on since the cycle began. The last day may not be
  // logged yet.
  final inPeriod =
      cycleDay != null && bleeding != null && bleeding >= cycleDay - 1;
  final window = prediction.fertileWindow;
  final fertile =
      window != null &&
      today.compareTo(window.start) >= 0 &&
      today.compareTo(window.end) <= 0;
  final ovulationToday = prediction.ovulationDate == today;
  (String, String) text(int ahead) {
    final day = cycleDay == null ? null : cycleDay + ahead;
    final ovulation = prediction.ovulationDate == addDays(today, ahead);
    return (
      ahead == 0 && inPeriod
          ? 'Period · Day $cycleDay'
          : ovulation
          ? 'Ovulation may be today'
          : day != null && day <= maxPlausibleCycleDay
          ? 'Cycle day $day'
          : 'Open Selenya',
      ovulation
          ? 'Calendar estimate · about ±${prediction.uncertaintyDays} days'
          : prediction.nextPeriodStart != null
          ? 'Next period estimate · ${prediction.nextPeriodStart}'
          : !forecast.context.periodForecast
          ? 'Estimates are paused.'
          : 'Log a period date to update your private summary.',
    );
  }

  final (headline, detail) = text(0);
  return CycleWidgetSnapshot(
    generatedAt: jsIsoString(now),
    headline: headline,
    detail: detail,
    cycleDay: cycleDay,
    phase: inPeriod
        ? 'period'
        : ovulationToday
        ? 'ovulation'
        : fertile
        ? 'fertile'
        : 'follicular',
    nextPeriodDate: prediction.nextPeriodStart,
    fertileToday: fertile,
    accent: inPeriod ? 'rose' : 'teal',
    days: {
      for (var ahead = 0; ahead < widgetDaysAhead; ahead++)
        addDays(today, ahead): text(ahead),
    },
  );
}
