import 'package:collection/collection.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/patterns.dart';
import 'package:selenya/domain/engine/perimenopause.dart';
import 'package:selenya/domain/engine/prediction_context.dart';
import 'package:selenya/domain/engine/stats.dart';
import 'package:selenya/domain/engine/ttc.dart';
import 'package:selenya/domain/assistant_context.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/taxonomy.dart';

import 'fixture_logs.dart';
import 'fixture_support.dart';

/// Replays every fixture that runs over the shared histories in logs.json.
void main() {
  final scenarios = loadLogScenarios();
  final stats = loadFixtureCases('stats');
  final patterns = loadFixtureCases('patterns');
  final peri = loadFixtureCases('perimenopause');
  final ttc = loadFixtureCases('ttc');
  final schema = loadFixtureCases('schema').single;
  final context = loadFixtureCases('predictionContext').single;
  final assistant = loadFixtureCases('assistantContext').single;

  // Approved differences from the original: the sex-day fix (PROGRESS.md), and
  // days missed inside a period and gaps that are no cycle (FIX_LOG.md, 5, 6).
  final corrected = {
    for (final name in ['intimacyDifferences', 'cycleStatDifferences'])
      for (final item in loadFixtureCases(name))
        (item['index'] as int, item['field'] as String): item,
  };

  /// [approved] changes the answer further, for a rule that is easier to state
  /// than to list.
  void expectCorrected(
    int index,
    String field,
    Object? actual,
    Object? old, {
    Object? Function(Object? old)? approved,
  }) {
    final difference = corrected[(index, field)];
    if (difference != null) {
      expect(difference['original'], old, reason: 'stale difference: $field');
    }
    final wanted = difference == null ? old : difference['corrected'];
    expectJsonMatches(
      actual,
      approved == null ? wanted : approved(wanted),
      path: field,
    );
  }

  // Approved difference (FIX_LOG.md, 14): a positive ovulation test of the last
  // two days decides the headline.
  Map withPositiveTest(LogScenario s, Map old) => {
    ...old,
    if (s.logs.any(
      (log) =>
          log.opk == 'positive' &&
          log.date.compareTo(s.today) <= 0 &&
          daysBetween(log.date, s.today) <= 2,
    ))
      'day': {
        ...old['day'] as Map,
        'band': 'higher',
        'label': 'Positive test: higher-fertility estimate',
        'rationale': 'You logged a positive ovulation test in the last two days. It suggests that ovulation may be near, whatever the calendar says. It does not confirm that ovulation happens.',
      },
  };
  void expectEach(int index, String name, Map actual, Map old) {
    expect(actual.keys.toSet(), old.keys.toSet());
    for (final key in old.keys) {
      var recorded = old[key];
      if (recorded case {'methodology': _, 'episodes': _}) {
        // Its explanation now tells how missed days are joined.
        recorded = {...recorded, 'methodology': bleedingTrend([]).methodology};
      }
      expectCorrected(index, '$name.$key', actual[key], recorded);
    }
  }

  Set<String> group(String id) =>
      trackerGroups.firstWhere((item) => item.id == id).items.toSet();
  final contraception = group('contraception');
  final care = {...group('sleep'), ...group('care')}
    ..removeAll(['Medical appointment', 'Prenatal vitamin']);
  List<String> eventsOf(DailyLog log, Set<String> allowed) => [
    ...?log.events?.where(allowed.contains),
  ];

  test('fixtures cover the same histories', () {
    for (final cases in [
      stats,
      patterns,
      peri,
      ttc,
      schema['perScenario'],
      context['cases'],
      assistant['cases'],
    ]) {
      expect(cases, hasLength(scenarios.length));
    }
    expect(corrected, isNotEmpty);
  });

  for (final (index, s) in scenarios.indexed) {
    List<Map<String, Object?>> all(Iterable<dynamic> items) => [
      for (final item in items) item.toJson() as Map<String, Object?>,
    ];

    test('stats ${s.name}', () {
      expectEach(index, 'stats', {
        'completedCycles': all(completedCycles(s.periodStarts)),
        'periodEpisodes': all(
          periodEpisodes([
            for (final log in s.logs)
              if (log.flow != null) log.date,
          ]),
        ),
        'window6': cycleWindowStatistics(s.periodStarts, 6).toJson(),
        'window12': cycleWindowStatistics(s.periodStarts, 12).toJson(),
        'periodEpisodeDetails': all(periodEpisodeDetails(s.logs)),
        'bleedingTrend': bleedingTrend(s.logs).toJson(),
        'bleedingTrend12': bleedingTrend(s.logs, 12).toJson(),
        'completeness': trackingCompleteness(s.logs, s.today).toJson(),
        'completeness30': trackingCompleteness(s.logs, s.today, 30).toJson(),
        'fertilitySignals': all(fertilitySignalSeries(s.logs, s.periodStarts)),
        'symptomFrequency': all(symptomFrequency(s.logs)),
        'irregularity': irregularity(s.periodStarts).toJson(),
        'irregularity3': irregularity(s.periodStarts, 3).toJson(),
        'periSeverity': periSeverityScore(s.logs, periSymptoms),
      }, stats[index]);
    });

    test('patterns ${s.name}', () {
      final want = patterns[index];
      for (final item in want['cycleContext'] as List) {
        expectJsonMatches(
          cycleContext(s.periodStarts, item['date'] as String)?.toJson(),
          item['out'],
          path: 'cycleContext ${item['date']}',
        );
      }
      // Without the chance rule (FIX_LOG.md, 10) all is as it was.
      List<Map<String, Object?>> asBefore(List<PatternInsight> found) => [
        for (final item in all(found))
          {
            ...item,
            'explanation': '${item['explanation']}'.replaceFirst(
              ' $chanceText',
              '',
            ),
          },
      ];
      const off = double.infinity;
      expectJsonMatches(
        asBefore(analyzePatterns(s.logs, s.periodStarts, chance: off)),
        want['patterns'],
        path: 'patterns',
      );
      // With it cards only go away.
      final every = {
        for (final item in all(
          analyzePatterns(
            s.logs,
            s.periodStarts,
            maxInsights: 100000,
            chance: off,
          ),
        ))
          item['id']: item,
      };
      final kept = all(analyzePatterns(s.logs, s.periodStarts));
      for (final item in kept) {
        expectJsonMatches(item, every[item['id']], path: 'kept');
      }
      expectJsonMatches(
        asBefore(
          analyzePatterns(
            s.logs,
            s.periodStarts,
            minOccurrences: 2,
            minCycles: 1,
            maxInsights: 40,
            chance: off,
          ),
        ),
        want['loosePatterns'],
        path: 'loosePatterns',
      );
      expectJsonMatches(
        all(symptomPhaseSummaries(s.logs, s.periodStarts, 40)),
        want['phaseSummaries'],
        path: 'phaseSummaries',
      );
      final report = buildCycleReport(s.logs, s.periodStarts, s.today).toJson();
      expectJsonMatches(report.remove('patterns'), kept);
      expectJsonMatches(
        report.remove('fertilitySignals'),
        stats[index]['fertilitySignals'],
      );
      expectEach(index, 'report', report, want['report'] as Map);
    });

    test('perimenopause ${s.name}', () {
      final want = peri[index];
      expectCorrected(
        index,
        'peri.window90',
        periWindowSummary(s.logs, s.today, 90).toJson(),
        want['window90'],
      );
      expectCorrected(
        index,
        'peri.summary',
        buildPerimenopauseSummary(s.logs, s.periodStarts, s.today).toJson(),
        want['summary'],
      );
      expectCorrected(
        index,
        'peri.timeline',
        all(periMonthlyTimeline(s.logs, s.today, 4)),
        want['timeline'],
      );
    });

    test('ttc ${s.name}', () {
      final want = ttc[index];
      final prediction = predictionFromJson(want['prediction']);
      final raw = predictionFromJson(want['raw']);
      for (final item in want['guide'] as List) {
        expectJsonMatches(
          fertilityDayGuide(item['date'] as String, prediction).toJson(),
          item['out'],
          path: 'guide ${item['date']}',
        );
      }
      for (final item in want['testPlans'] as List) {
        expectJsonMatches(
          pregnancyTestPlan(
            s.today,
            item['ov'] as String?,
            item['next'] as String?,
          ).toJson(),
          item['out'],
          path: 'testPlan ${item['ov']} ${item['next']}',
        );
      }
      expectJsonMatches(summarizeBbt(s.logs, s.today).toJson(), want['bbt']);
      expectJsonMatches(
        summarizeBbt(s.logs, addDays(s.today, -40)).toJson(),
        want['bbtEarlier'],
      );
      expectJsonMatches(
        summarizeOpk(s.logs, s.periodStarts.lastOrNull).toJson(),
        want['opk'],
      );
      expectJsonMatches(summarizeOpk(s.logs, null).toJson(), want['opkAll']);
      expectCorrected(
        index,
        'ttc.overview',
        buildTtcOverview(s.today, prediction, s.logs).toJson(),
        want['overview'],
        approved: (old) => withPositiveTest(s, old as Map),
      );
      expectCorrected(
        index,
        'ttc.overviewRaw',
        buildTtcOverview(s.today, raw, s.logs).toJson(),
        want['overviewRaw'],
        approved: (old) => withPositiveTest(s, old as Map),
      );
    });

    test('log helpers ${s.name}', () {
      final want = schema['perScenario'][index] as Map;
      expectCorrected(
        index,
        'periodStarts',
        periodStartsFromLogs(s.logs),
        want['periodStarts'],
      );
      expect(ovulationsFromLogs(s.logs), want['ovulations']);
      expect(s.logs.map(dailyLogHasEntry), want['hasEntry']);
      expect(
        s.logs.map((log) => normalizeDailyLog(log).intimacyEvents),
        want['normalized'],
      );
    });

    test('prediction context ${s.name}', () {
      final want = context['cases'][index] as Map;
      final evidence = want['evidence'] as Map;
      expectJsonMatches(
        applyPredictionContext(
          predictionFromJson((want['raw'] as Map).cast()),
          HealthProfile((want['profile'] as Map).cast()),
          completedCycles: evidence['completedCycles'] as int?,
          bbtShiftEstimateCount: evidence['bbtShiftEstimateCount'] as int?,
          positiveOpkThisCycle: evidence['positiveOpkThisCycle'] as bool?,
        ).toJson(),
        want['out'],
      );
      for (final item in want['timings'] as List) {
        expectJsonMatches(
          periodTimingStatus(
            item['today'] as String,
            item['anchor'] as String?,
            item['band'] as num,
          ).toJson(),
          item['out'],
        );
      }
    });

    test('assistant context ${s.name}', () {
      final want = assistant['cases'][index] as Map;
      final consent = AssistantConsent.fromJson(want['consent'] as Map);
      final out = {...want['out'] as Map};
      // Approved difference (FIX_LOG.md, 16): symptoms take only sleep and care
      // along, and a day with nothing else is left out.
      if (out.containsKey('symptoms')) {
        final days = [
          for (final log in s.logs)
            if ((log.symptoms?.isNotEmpty ?? false) ||
                (log.moods?.isNotEmpty ?? false) ||
                eventsOf(log, care).isNotEmpty)
              log,
        ];
        mergeSort(days, compare: (a, b) => a.date.compareTo(b.date));
        out['symptoms'] = [
          for (final log in days.skip(days.length > 30 ? days.length - 30 : 0))
            {
              'date': log.date,
              'symptoms': ?log.symptoms,
              'moods': ?log.moods,
              if (eventsOf(log, care) case final events when events.isNotEmpty)
                'events': events,
            },
        ];
      }
      // Approved difference: only sex counts as intimacy, from the full list.
      // The original sent `sex`, which can hold a drive level.
      if (out['fertilityAndPregnancy'] case final Map old) {
        List<String> sex(DailyLog log) => [
          for (final event in log.intimacyEvents ?? [?log.sex])
            if (event == 'protected' || event == 'unprotected') event,
        ];
        final days = [
          for (final log in s.logs)
            if (log.bbt != null ||
                log.opk != null ||
                log.discharge != null ||
                sex(log).isNotEmpty ||
                eventsOf(log, contraception).isNotEmpty)
              log,
        ];
        // Approved difference (FIX_LOG.md, 16): contraception goes here.
        Map<String, Object?> observation(DailyLog log) => {
          'date': log.date,
          if (log.bbt case final bbt?) 'bbtCelsius': bbt / 100,
          'ovulationTest': ?log.opk,
          'discharge': ?log.discharge,
          if (eventsOf(log, contraception) case final events
              when events.isNotEmpty)
            'contraception': events,
        };
        // Everything else about a day is as the original sent it.
        final shared = {for (final log in days) log.date};
        for (final item in old['recentObservations'] as List) {
          if (!shared.contains((item as Map)['date'])) continue;
          expect(
            days.map(observation),
            contains(
              allOf([
                for (final MapEntry(:key, :value) in item.entries)
                  if (key != 'intimacy') containsPair(key, value),
              ]),
            ),
          );
        }
        final recent = [...days];
        mergeSort(recent, compare: (a, b) => a.date.compareTo(b.date));
        out['fertilityAndPregnancy'] = {
          ...old,
          'recentObservations': [
            for (final log in recent.skip(
              recent.length > 30 ? recent.length - 30 : 0,
            ))
              {
                ...observation(log),
                if (sex(log).isNotEmpty) 'intimacy': sex(log),
              },
          ],
        };
      }
      expectJsonMatches(
        buildApprovedAssistantContext(
          AssistantContextSource(
            logs: s.logs,
            periodStarts: s.periodStarts,
            goal: want['goal'] as String,
            today: s.today,
            pregnancyLMP: '2026-06-10',
            // The app passes its own forecast. The recorded answers hold the
            // original's.
            prediction: predict(
              s.input,
              EngineOptions(baselineCycleLength: s.baselineCycleLength),
            ),
          ),
          consent,
        ),
        out,
      );
    });
  }
}
