// Perimenopause self-tracking summary. Port of app/src/engine/perimenopause.ts.
import 'dart:math' as math;

import 'package:collection/collection.dart';

import '../daily_log.dart';
import '../js_math.dart';
import '../taxonomy.dart';
import 'cycle.dart';
import 'stats.dart';

class PeriDomainScore {
  const PeriDomainScore({
    required this.id,
    required this.label,
    required this.activeDays,
    required this.score,
    required this.signals,
  });

  /// temperature | sleep | thinking | mood | body
  final String id;
  final String label;
  final int activeDays;
  final int score;
  final List<String> signals;

  Map<String, Object?> toJson() => {
    'id': id,
    'label': label,
    'activeDays': activeDays,
    'score': score,
    'signals': signals,
  };
}

class PeriWindowSummary {
  const PeriWindowSummary({
    required this.start,
    required this.end,
    required this.score,
    required this.loggedDays,
    required this.trackingCoverage,
    required this.domains,
  });
  final ISODate start;
  final ISODate end;
  final int score;
  final int loggedDays;
  final int trackingCoverage;
  final List<PeriDomainScore> domains;

  Map<String, Object?> toJson() => {
    'start': start,
    'end': end,
    'score': score,
    'loggedDays': loggedDays,
    'trackingCoverage': trackingCoverage,
    'domains': [for (final domain in domains) domain.toJson()],
  };
}

class PeriObservation {
  const PeriObservation({
    required this.id,
    required this.title,
    required this.detail,
    this.worthDiscussing = false,
  });
  final String id;
  final String title;
  final String detail;
  final bool worthDiscussing;

  Map<String, Object?> toJson() => {
    'id': id,
    'title': title,
    'detail': detail,
    'level': worthDiscussing ? 'worth-discussing' : 'note',
  };
}

enum PeriTrend {
  notEnoughData('not-enough-data'),
  easing('easing'),
  steady('steady'),
  increasing('increasing');

  const PeriTrend(this.id);
  final String id;
}

class PerimenopauseSummary {
  const PerimenopauseSummary({
    required this.current,
    required this.trend,
    required this.trendPoints,
    required this.observations,
  });
  final PeriWindowSummary current;
  final PeriTrend trend;
  final int? trendPoints;
  final List<PeriObservation> observations;

  String get methodology =>
      'The score summarizes symptom-domain burden among days containing an entry. It is not a hormone measure, perimenopause stage, diagnosis, or comparison with other people.';

  Map<String, Object?> toJson() => {
    ...current.toJson(),
    'trend': trend.id,
    'trendPoints': trendPoints,
    'observations': [for (final item in observations) item.toJson()],
    'methodology': methodology,
  };
}

const _domainRules = <({String id, String label, List<String> signals})>[
  (
    id: 'temperature',
    label: 'Hot flashes & sweats',
    signals: ['Hot flashes', 'Night sweats'],
  ),
  (
    id: 'sleep',
    label: 'Sleep',
    signals: [
      'Insomnia',
      'Interrupted sleep',
      'Trouble falling asleep',
      'Woke too early',
      'Light sleep',
    ],
  ),
  (
    id: 'thinking',
    label: 'Focus & memory',
    signals: ['Brain fog', 'Low energy', 'Fatigue'],
  ),
  (
    id: 'mood',
    label: 'Mood',
    signals: [
      'Mood swings',
      'Irritable',
      'Anxious',
      'Sad',
      'Sensitive',
      'Restless',
    ],
  ),
  (
    id: 'body',
    label: 'Body discomfort',
    signals: ['Joint pain', 'Muscle aches', 'Headache', 'Migraine', 'Dry skin'],
  ),
];

List<String> _logSignals(DailyLog log) => [
  ...?log.symptoms,
  ...?log.moods,
  ...?log.events,
];

/// Narrower than [dailyLogHasEntry] on purpose: the original scores only these
/// fields. Intimacy is read through the shared helper (approved change).
bool _hasAnyEntry(DailyLog log) {
  bool filled(String? value) => value != null && value.isNotEmpty;
  return filled(log.flow) ||
      _logSignals(log).isNotEmpty ||
      filled(log.discharge) ||
      intimacyEventsOf(log).isNotEmpty ||
      log.bbt != null ||
      filled(log.opk) ||
      log.weightKg != null ||
      log.waterMl != null ||
      log.sleepMinutes != null ||
      log.steps != null ||
      filled(log.notes);
}

bool _inRange(ISODate date, ISODate start, ISODate end) {
  final epoch = toEpochDay(date);
  return epoch >= toEpochDay(start) && epoch <= toEpochDay(end);
}

/// A self-tracking burden score, not a menopause likelihood score. Each logged
/// day contributes up to three active symptom domains. Unlogged days are
/// excluded from the score and appear only in the coverage figure.
PeriWindowSummary periWindowSummary(
  List<DailyLog> logs,
  ISODate end, [
  int days = 28,
]) {
  final start = addDays(end, -(days - 1));
  final windowLogs = [
    for (final log in logs)
      if (_hasAnyEntry(log) && _inRange(log.date, start, end)) log,
  ];
  final byDate = groupBy(windowLogs, (DailyLog log) => log.date);
  final activeDays = {for (final rule in _domainRules) rule.id: 0};
  var burden = 0.0;
  for (final dateLogs in byDate.values) {
    final signals = dateLogs.expand(_logSignals).toSet();
    final active = _domainRules.where(
      (rule) => rule.signals.any(signals.contains),
    );
    for (final rule in active) {
      activeDays[rule.id] = activeDays[rule.id]! + 1;
    }
    burden += math.min(active.length, 3) / 3;
  }

  final loggedDays = byDate.length;
  return PeriWindowSummary(
    start: start,
    end: end,
    score: loggedDays == 0 ? 0 : jsRound((burden / loggedDays) * 100),
    loggedDays: loggedDays,
    trackingCoverage: jsRound((loggedDays / days) * 100),
    domains: [
      for (final rule in _domainRules)
        PeriDomainScore(
          id: rule.id,
          label: rule.label,
          activeDays: activeDays[rule.id]!,
          score: loggedDays == 0
              ? 0
              : jsRound((activeDays[rule.id]! / loggedDays) * 100),
          signals: windowLogs
              .expand(_logSignals)
              .where(rule.signals.contains)
              .toSet()
              .toList(),
        ),
    ],
  );
}

List<PeriObservation> _periodObservations(
  List<DailyLog> logs,
  List<ISODate> periodStarts,
  ISODate today,
) {
  final observations = <PeriObservation>[];
  final starts = periodStarts.toSet().toList()..sort();
  final lengths = takeLast(
    comparableCycles(starts),
    6,
  ).map((cycle) => cycle.length).toList();
  final episodes = takeLast(
    periodEpisodes([
      for (final log in logs)
        if (log.flow?.isNotEmpty ?? false) log.date,
    ]),
    6,
  );

  if (lengths.length >= 3) {
    final range = lengths.max - lengths.min;
    if (range >= 7) {
      observations.add(
        PeriObservation(
          id: 'cycle-variation',
          title: 'Cycle timing has shifted',
          detail:
              'Your last ${lengths.length} completed cycles span '
              '${lengths.min}–${lengths.max} days, a $range-day range.',
          worthDiscussing: true,
        ),
      );
    }
  }

  final outlying = lengths.where((length) => length < 21 || length > 35).length;
  if (outlying > 0) {
    observations.add(
      PeriObservation(
        id: 'cycle-lengths',
        title: 'Some recent cycles sit outside 21–35 days',
        detail:
            '$outlying of your last ${lengths.length} completed cycles were '
            'shorter than 21 or longer than 35 days.',
      ),
    );
  }

  // Also a gap too long to count as a cycle: that is what this one is about.
  if (takeLast(completedCycles(starts), 6).any((gap) => gap.length >= 60)) {
    observations.add(
      const PeriObservation(
        id: 'long-gap',
        title: 'A 60-day gap appears in your history',
        detail: 'Long gaps can have many causes. Save the dates for a conversation with a healthcare professional.',
        worthDiscussing: true,
      ),
    );
  }

  if (episodes.any((episode) => episode.days > 7)) {
    observations.add(
      const PeriObservation(
        id: 'long-bleeding',
        title: 'Bleeding longer than seven days was logged',
        detail: 'A clinician can help review the amount, timing, medicines, contraception, and other possible causes.',
        worthDiscussing: true,
      ),
    );
  }

  if (starts.isNotEmpty && daysBetween(starts.last, today) >= 90) {
    observations.add(
      const PeriObservation(
        id: 'no-recent-period',
        title: 'No period start is logged in at least 90 days',
        detail: 'Pregnancy, medications, health conditions, and the menopausal transition are among many possible explanations. This tracker cannot tell which applies.',
        worthDiscussing: true,
      ),
    );
  }

  final windowStart = addDays(today, -27);
  final signals = logs
      .where((log) => _inRange(log.date, windowStart, today))
      .expand(_logSignals)
      .where(periSymptoms.contains)
      .toSet()
      .length;
  if (signals > 0) {
    observations.add(
      PeriObservation(
        id: 'symptom-log',
        title: 'Midlife-associated symptoms are in your recent log',
        detail:
            '$signals tracked symptom '
            '${signals == 1 ? 'type appears' : 'types appear'} in the current '
            '28-day view.',
      ),
    );
  }
  return observations;
}

PerimenopauseSummary buildPerimenopauseSummary(
  List<DailyLog> logs,
  List<ISODate> periodStarts,
  ISODate today,
) {
  final current = periWindowSummary(logs, today);
  final previous = periWindowSummary(logs, addDays(current.start, -1));
  final points = current.loggedDays >= 5 && previous.loggedDays >= 5
      ? current.score - previous.score
      : null;
  return PerimenopauseSummary(
    current: current,
    trend: points == null
        ? PeriTrend.notEnoughData
        : points >= 10
        ? PeriTrend.increasing
        : points <= -10
        ? PeriTrend.easing
        : PeriTrend.steady,
    trendPoints: points,
    observations: _periodObservations(logs, periodStarts, today),
  );
}

List<PeriWindowSummary> periMonthlyTimeline(
  List<DailyLog> logs,
  ISODate today, [
  int windows = 6,
]) => [
  for (var index = windows - 1; index >= 0; index--)
    periWindowSummary(logs, addDays(today, -(index * 28))),
];
