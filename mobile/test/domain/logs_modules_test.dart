import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/patterns.dart';
import 'package:selenya/domain/engine/perimenopause.dart';
import 'package:selenya/domain/engine/pregnancy.dart';
import 'package:selenya/domain/engine/stats.dart';
import 'package:selenya/domain/engine/ttc.dart';

/// Ports of stats.test.ts, patterns.test.ts, perimenopause.test.ts,
/// ttc.test.ts and pregnancyDating.test.ts.
void main() {
  DailyLog log(String date, [Map<String, Object?> fields = const {}]) =>
      DailyLog({'date': date, ...fields});
  const complete = {'checkInComplete': true};

  group('stats', () {
    test('completedCycles pairs consecutive starts', () {
      final cycles = completedCycles([
        '2026-01-01',
        '2026-01-29',
        '2026-02-27',
      ]);
      expect(cycles.map((c) => c.length), [28, 29]);
      expect(cycles.map((c) => c.start), ['2026-01-01', '2026-01-29']);
    });
    test('periodEpisodes groups consecutive flow days', () {
      final episodes = periodEpisodes([
        '2026-01-01',
        '2026-01-02',
        '2026-01-03',
        '2026-01-29',
        '2026-01-30',
      ]);
      expect(episodes.map((e) => (e.start, e.days)), [
        ('2026-01-01', 3),
        ('2026-01-29', 2),
      ]);
    });
    test('symptomFrequency counts and sorts', () {
      final top = symptomFrequency([
        log('2026-01-01', {
          'symptoms': ['Cramps', 'Headache'],
        }),
        log('2026-01-02', {
          'symptoms': ['Cramps'],
          'moods': ['Anxious'],
        }),
        log('2026-01-03', {
          'symptoms': ['Cramps'],
        }),
      ]).first;
      expect((top.name, top.count), ('Cramps', 3));
    });
    test('irregularity classifies by recent range', () {
      String classify(List<String> starts) =>
          irregularity(starts).classification;
      expect(classify(['2026-01-01', '2026-01-29']), 'insufficient-data');
      expect(
        classify([
          '2025-10-01',
          '2025-10-29',
          '2025-11-26',
          '2025-12-24',
          '2026-01-21',
        ]),
        'regular',
      );
      expect(
        classify([
          '2025-10-01',
          '2025-10-24',
          '2025-11-28',
          '2025-12-24',
          '2026-01-30',
        ]),
        'irregular',
      );
    });
    test('periSeverityScore is the share of symptom days', () {
      final logs = [
        log('2026-01-01', {
          'symptoms': ['Hot flashes'],
        }),
        log('2026-01-02', {
          'symptoms': ['Cramps'],
        }),
        log('2026-01-03'),
        log('2026-01-04', {
          'moods': ['Mood swings'],
        }),
      ];
      expect(
        periSeverityScore(logs, ['Hot flashes', 'Night sweats', 'Mood swings']),
        5,
      );
      expect(periSeverityScore([], ['Hot flashes']), 0);
    });
    test('builds explainable cycle windows', () {
      final six = cycleWindowStatistics([
        '2025-11-01',
        '2025-11-29',
        '2025-12-28',
        '2026-01-28',
        '2026-02-28',
        '2026-04-01',
        '2026-05-04',
      ], 6);
      expect(six.sampleSize, 6);
      expect(six.averageDays, 30.7);
      expect(six.medianDays, 31);
      expect(six.trendDirection, TrendDirection.longer);
      expect(six.methodology, contains('not a forecast'));
    });
    test(
      'joins flow across a missing date and counts only what was logged',
      () {
        final trend = bleedingTrend([
          log('2026-01-01', {'flow': 'light'}),
          log('2026-01-02', {'flow': 'heavy'}),
          log('2026-01-04', {'flow': 'light'}),
          log('2026-01-29', {'flow': 'medium'}),
          log('2026-01-30', {'flow': 'clots'}),
        ]);
        expect(trend.episodes.map((e) => (e.start, e.days, e.heaviestFlow)), [
          ('2026-01-01', 4, 'heavy'),
          ('2026-01-29', 2, 'clots'),
        ]);
        expect(trend.episodes.map((e) => e.knownFlowDays), [3, 2]);
        expect(trend.methodology, contains('at most two days without one'));
      },
    );
    test('separates saved-entry coverage from complete check-ins', () {
      final c = trackingCompleteness(
        [
          log('2026-03-28', complete),
          log('2026-03-29'),
          log('2026-03-30', complete),
        ],
        '2026-03-30',
        10,
      );
      expect((c.daysWithAnyEntry, c.completeCheckInDays), (3, 2));
      expect((c.entryCoveragePercent, c.completeCoveragePercent), (30, 20));
    });
    test('plots BBT and OPK as observations', () {
      final points = fertilitySignalSeries(
        [
          log('2026-01-12', {'bbt': 3654}),
          log('2026-01-13', {'opk': 'positive'}),
        ],
        ['2026-01-01'],
      );
      expect(
        points.map((p) => (p.cycleStart, p.cycleDay, p.bbtCelsius, p.opk)),
        [('2026-01-01', 12, 36.54, null), ('2026-01-01', 13, null, 'positive')],
      );
    });
  });

  group('gestation', () {
    test('computes week, trimester and due date from LMP', () {
      final g = gestation('2026-01-01', '2026-04-09')!;
      expect((g.week, g.dayOfWeek, g.trimester), (14, 0, 2));
      expect((g.dueDate, g.daysRemaining), ('2026-10-08', 182));
    });
    test('rejects impossible LMPs', () {
      expect(gestation('2026-05-01', '2026-04-09'), isNull);
      expect(gestation('2024-01-01', '2026-04-09'), isNull);
    });
    test('uses standard trimester boundaries', () {
      expect(gestation('2026-01-01', '2026-04-02')?.trimester, 1);
      expect(gestation('2026-01-01', '2026-04-09')?.trimester, 2);
      expect(gestation('2026-01-01', '2026-07-16')?.trimester, 3);
    });
  });

  group('patterns', () {
    const periods = ['2026-01-01', '2026-01-29', '2026-02-26', '2026-03-26'];
    const calm = {
      ...complete,
      'moods': ['Calm'],
    };
    const cramps = {
      ...complete,
      'symptoms': ['Cramps', 'Headache'],
    };
    final few = [
      log('2026-01-10', calm),
      log('2026-01-25', cramps),
      log('2026-02-07', calm),
      log('2026-02-22', cramps),
      log('2026-03-08', calm),
      log('2026-03-22', cramps),
    ];
    // Six days can be chance (FIX_LOG.md, 10), so there are more to compare.
    final logs = [
      ...few,
      for (final start in periods.take(3))
        for (final day in [5, 6, 7, 8, 11, 12]) log(addDays(start, day), calm),
    ];
    PatternInsight find(PatternKind kind) => analyzePatterns(
      logs,
      periods,
    ).firstWhere((i) => i.kind == kind && i.signal == 'Cramps');

    test('context uses only bounded completed cycles', () {
      final first = cycleContext(periods, '2026-01-01')!;
      expect(
        (first.key, first.day, first.phase),
        ('2026-01-01', 1, CyclePhase.menstrual),
      );
      final late = cycleContext(periods, '2026-01-25')!;
      expect((late.day, late.phase), (25, CyclePhase.luteal));
      expect(cycleContext(periods, '2026-04-01'), isNull);
    });
    test('finds explainable phase and day-cluster patterns', () {
      final phase = find(PatternKind.phaseAssociation);
      expect(phase.confidence, PatternConfidence.early);
      expect(phase.evidence.occurrences, 3);
      expect(phase.evidence.cyclesObserved, 3);
      expect(phase.evidence.phase, CyclePhase.luteal);
      expect(find(PatternKind.cycleDayCluster).evidence.cycleDayRange, (
        start: 25,
        end: 25,
      ));
    });
    test('three entries among six days are too few', () {
      expect(analyzePatterns(few, periods), isEmpty);
    });
    test('finds same-day associations without claiming causation', () {
      final pair = find(PatternKind.coOccurrence);
      expect(pair.evidence.pairedSignal, 'Headache');
      expect(pair.explanation, contains('not evidence'));
    });
    test('ignores single-cycle, partial and missing check-ins', () {
      const partial = {
        'symptoms': ['Cramps'],
      };
      for (final dates in [
        ['2026-01-25', '2026-01-26', '2026-01-27'],
        ['2026-01-25', '2026-02-22', '2026-03-22'],
      ]) {
        expect(
          analyzePatterns([
            for (final date in dates) log(date, partial),
          ], periods),
          isEmpty,
        );
      }
    });
    test('report never fills in missing days', () {
      final report = buildCycleReport(
        [
          log('2026-01-01', {
            ...complete,
            'flow': 'medium',
            'symptoms': ['Cramps'],
          }),
          log('2026-01-02', {...complete, 'flow': 'light'}),
          for (final date in periods.skip(1))
            log(date, {...complete, 'flow': 'medium'}),
        ],
        periods,
        '2026-03-30',
      );
      expect(report.completedCycleCount, 3);
      expect(report.averageCycleDays, 28);
      expect(report.shortestCycleDays, 28);
      expect(report.trackingCoverageLast90, 6);
      expect(report.completeness.completeCheckInDays, 5);
      expect(report.sixCycles.sampleSize, 3);
      expect(report.bleedingTrend.sampleSize, 4);
      final summary = report.symptomPhaseSummaries.first;
      expect(
        (summary.signal, summary.phase, summary.completedCheckInsInPhase),
        ('Cramps', CyclePhase.menstrual, 4),
      );
      expect(report.methodology, contains('do not establish'));
    });
  });

  group('perimenopause', () {
    test('scores logged days and reports coverage separately', () {
      final result = periWindowSummary([
        log('2026-04-24', {
          'symptoms': ['Hot flashes', 'Insomnia'],
        }),
        log('2026-04-25', {
          'moods': ['Calm'],
        }),
        log('2026-04-26', {
          'symptoms': ['Brain fog'],
        }),
        log('2026-04-27', {
          'symptoms': ['Night sweats'],
          'moods': ['Irritable'],
        }),
      ], '2026-04-30');
      expect((result.loggedDays, result.trackingCoverage), (4, 14));
      expect(result.score, greaterThan(0));
      expect(result.domains.first.activeDays, 2);
    });
    test('missing days are not symptom-free observations', () {
      final sparse = periWindowSummary([
        log('2026-04-30', {
          'symptoms': ['Hot flashes'],
        }),
      ], '2026-04-30');
      expect((sparse.score, sparse.trackingCoverage), (33, 4));
    });
    test('compares equal windows only with adequate tracking', () {
      final result = buildPerimenopauseSummary(
        [
          for (var day = 1; day <= 6; day++) ...[
            log('2026-03-${day + 19}', {
              'moods': ['Calm'],
            }),
            log('2026-04-${day + 20}', {
              'symptoms': ['Hot flashes', 'Insomnia'],
            }),
          ],
        ],
        [],
        '2026-04-30',
      );
      expect(result.trend, PeriTrend.increasing);
      expect(result.trendPoints, greaterThan(0));
    });
    test('surfaces cycle observations without staging menopause', () {
      const periods = [
        '2025-10-01',
        '2025-10-24',
        '2025-11-28',
        '2025-12-24',
        '2026-01-30',
      ];
      final result = buildPerimenopauseSummary(
        [
          for (final date in periods) log(date, {'flow': 'medium'}),
          for (var day = 2; day <= 9; day++)
            log('2025-10-0$day', {'flow': 'medium'}),
        ],
        periods,
        '2026-04-30',
      );
      expect(
        result.observations.map((o) => o.id),
        containsAll(['cycle-variation', 'long-bleeding']),
      );
      expect(result.methodology, contains('not a hormone measure'));
    });
    test('builds deterministic 28-day windows', () {
      expect(
        periMonthlyTimeline([], '2026-04-30', 3).map((window) => window.end),
        ['2026-03-05', '2026-04-02', '2026-04-30'],
      );
    });
  });

  group('ttc', () {
    const prediction = Prediction(
      nextPeriodStart: '2026-03-29',
      ovulationDate: '2026-03-15',
      fertileWindow: DateWindow(start: '2026-03-10', end: '2026-03-15'),
      uncertaintyDays: 2,
      cycleDay: 14,
      averageCycleLength: 28,
      source: PredictionSource.basic,
    );
    const temperatures = [
      3630, 3640, 3625, 3635, 3630, 3640, 3665, 3670, 3680, //
    ];
    final bbtLogs = [
      for (final (i, bbt) in temperatures.indexed)
        log(addDays('2026-03-08', i), {'bbt': bbt}),
    ];

    test('day guide uses qualitative bands', () {
      final near = fertilityDayGuide('2026-03-13', prediction);
      expect((near.band, near.relativeDay), (FertilityBand.higher, -2));
      expect(
        fertilityDayGuide('2026-03-10', prediction).band,
        FertilityBand.possible,
      );
      final after = fertilityDayGuide('2026-03-20', prediction);
      expect((after.band, after.relativeDay), (FertilityBand.lowerEstimate, 5));
    });
    test('test plan uses the expected-period marker', () {
      PregnancyTestPlan plan(String today) =>
          pregnancyTestPlan(today, '2026-03-15', '2026-03-29');
      expect(plan('2026-03-24').suggestedDate, '2026-03-29');
      expect(plan('2026-03-27').status, 'wait');
      expect(plan('2026-03-29').status, 'test-window');
    });
    test('BBT shifts are retrospective evidence', () {
      final result = summarizeBbt(bbtLogs, '2026-03-20');
      expect(result.status, 'shift-found');
      expect(result.latestShiftEstimate, '2026-03-13');
      expect(result.explanation, contains('retrospect'));
    });
    test('OPKs do not confirm ovulation', () {
      final result = summarizeOpk([
        log('2026-03-12', {'opk': 'negative'}),
        log('2026-03-14', {'opk': 'positive'}),
      ], '2026-03-01');
      expect(result.likelyWindow!.toJson(), {
        'start': '2026-03-14',
        'end': '2026-03-16',
      });
      expect(result.explanation, contains('does not confirm'));
    });
    test('builds one local overview', () {
      final overview = buildTtcOverview('2026-03-15', prediction, [
        ...bbtLogs,
        log('2026-03-12', {
          'sex': 'unprotected',
          'events': ['Prenatal vitamin'],
        }),
        log('2026-03-14', {
          'opk': 'positive',
          'events': ['Prenatal vitamin'],
        }),
      ]);
      expect(overview.day.band, FertilityBand.higher);
      expect(overview.fertileWindowSexDays, 1);
      expect(overview.prenatalVitaminDaysLast14, 2);
    });
  });

  group('pregnancy dating', () {
    PregnancyDatingResult resolve(String method, String date) =>
        resolvePregnancyDating(
          PregnancyDatingInput(method: method, date: date),
        );
    test('a clinician-assigned due date is authoritative', () {
      final result = resolve('clinician-edd', '2026-11-20');
      expect(result.estimatedDueDate, '2026-11-20');
      expect(result.authority, 'clinician-assigned');
      expect(result.provisional, isFalse);
      expect(result.gestationalStart, '2026-02-13');
    });
    test('calculated dates stay provisional', () {
      final lmp = resolve('lmp', '2026-02-13');
      expect(lmp.estimatedDueDate, '2026-11-20');
      expect((lmp.authority, lmp.provisional), ('user-estimated', true));
      for (final (method, date) in [
        ('conception', '2026-02-27'),
        ('ivf-day-3', '2026-03-02'),
        ('ivf-day-5', '2026-03-04'),
      ]) {
        expect(resolve(method, date).estimatedDueDate, '2026-11-20');
      }
    });
    test('clinical dating wins over calculated alternatives', () {
      final result = selectPregnancyDating(const [
        PregnancyDatingInput(method: 'lmp', date: '2026-02-10'),
        PregnancyDatingInput(method: 'conception', date: '2026-02-27'),
        PregnancyDatingInput(method: 'clinician-edd', date: '2026-11-18'),
      ])!;
      expect(
        (result.method, result.estimatedDueDate),
        ('clinician-edd', '2026-11-18'),
      );
      expect(selectPregnancyDating([]), isNull);
    });
    test('timeline is consistent and bounded', () {
      final dating = resolve('clinician-edd', '2026-11-20');
      final t = pregnancyTimeline(dating, '2026-07-26')!;
      expect(
        (t.week, t.dayOfWeek, t.trimester, t.daysRemaining),
        (23, 2, 2, 117),
      );
      expect(pregnancyTimeline(dating, '2025-01-01'), isNull);
    });
  });
}
