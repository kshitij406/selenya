// What the home screen widget may show. Port of CycleWidgetSnapshot in
// app/src/native/widgets.ts and of the code in Today.tsx that fills it.
import 'engine/cycle.dart';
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

  Map<String, Object?> toJson() => {
    'generatedAt': generatedAt,
    'headline': headline,
    'detail': ?detail,
    'cycleDay': ?cycleDay,
    'phase': ?phase,
    'nextPeriodDate': ?nextPeriodDate,
    'fertileToday': ?fertileToday,
    'accent': ?accent,
  };
}

String pregnancyDatingStatus(PregnancyDatingResult dating) =>
    dating.provisional ? 'provisional estimate' : 'clinician assigned';

CycleWidgetSnapshot pregnancyWidgetSnapshot(
  PregnancyTimeline? pregnancy,
  DateTime now,
) => CycleWidgetSnapshot(
  generatedAt: jsIsoString(now),
  headline: pregnancy == null
      ? 'Open Selenya'
      : '${pregnancy.week} weeks, ${pregnancy.dayOfWeek} days',
  detail: pregnancy == null
      ? 'Review your pregnancy timeline.'
      : '${pregnancy.daysRemaining} days to '
            '${pregnancy.dating.provisional ? 'your estimated due date' : 'your due date'}'
            ' · ${pregnancyDatingStatus(pregnancy.dating)}',
  phase: 'pregnancy',
  accent: 'apricot',
);

CycleWidgetSnapshot cycleWidgetSnapshot(
  Prediction prediction,
  ISODate today,
  DateTime now,
) {
  final cycleDay = prediction.cycleDay;
  final inPeriod = cycleDay != null && cycleDay <= 5;
  final ovulationToday = prediction.ovulationDate == today;
  final window = prediction.fertileWindow;
  final fertile =
      window != null &&
      today.compareTo(window.start) >= 0 &&
      today.compareTo(window.end) <= 0;
  return CycleWidgetSnapshot(
    generatedAt: jsIsoString(now),
    headline: inPeriod
        ? 'Period · Day $cycleDay'
        : ovulationToday
        ? 'Ovulation may be today'
        : cycleDay != null
        ? 'Cycle day $cycleDay'
        : 'Open Selenya',
    detail: ovulationToday
        ? 'Calendar estimate · about ±${prediction.uncertaintyDays} days'
        : prediction.nextPeriodStart != null
        ? 'Next period estimate · ${prediction.nextPeriodStart}'
        : 'Log a period date to update your private summary.',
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
  );
}
