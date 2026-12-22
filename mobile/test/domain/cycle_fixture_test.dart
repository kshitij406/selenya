import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/cycle.dart';

/// Replays app/scripts/fixtures/cycle.export.ts output against the Dart port.
void main() {
  final root =
      (jsonDecode(
            File('test/fixtures/cycle.json').readAsStringSync(),
          ) as Map)['cases'].first
          as Map<String, dynamic>;

  EngineOptions opts(Map o) => EngineOptions(
    periodHistory: o['periodHistory'] as int?,
    ovulationHistory: o['ovulationHistory'] as int?,
    useLutealCalculation: o['useLutealCalculation'] as bool?,
    defaultLutealDays: o['defaultLutealDays'] as int?,
    baselineCycleLength: o['baselineCycleLength'] as num?,
  );

  void expectNum(Object? actual, Object? expected, String reason) {
    if (expected is num && actual is num) {
      expect(actual, closeTo(expected, 1e-9), reason: reason);
    } else {
      expect(actual, expected, reason: reason);
    }
  }

  final scenarios = (root['scenarios'] as List).cast<Map<String, dynamic>>();
  for (final s in scenarios) {
    test('${s['name']} seed=${s['seed']}', () {
      final i = s['input'] as Map<String, dynamic>;
      final starts = (i['periodStarts'] as List).cast<String>();
      final ovs = (i['ovulations'] as List).cast<String>();
      final today = i['today'] as String;
      final input = EngineInput(
        periodStarts: starts,
        ovulations: ovs,
        today: today,
      );
      final baseline = i['baselineCycleLength'] as num?;
      EngineOptions withBaseline(Map o) =>
          opts({...o, 'baselineCycleLength': baseline});

      for (final p in s['predict'] as List) {
        final got = predict(input, withBaseline(p['opts'] as Map)).toJson();
        final want = p['out'] as Map<String, dynamic>;
        for (final k in want.keys) {
          final w = want[k];
          final g = got[k];
          if (w is Map) {
            expect(g, w, reason: '${p['label']} $k');
          } else {
            expectNum(g, w, '${p['label']} $k');
          }
        }
      }
      for (final p in s['predictNextPeriod'] as List) {
        expect(
          predictNextPeriod(input, withBaseline(_labelOpts(p['label']))),
          p['out'],
          reason: 'predictNextPeriod ${p['label']}',
        );
      }
      for (final p in s['predictOvulation'] as List) {
        expect(
          predictOvulation(input, withBaseline(_labelOpts(p['label']))),
          p['out'],
          reason: 'predictOvulation ${p['label']}',
        );
      }
      for (final a in s['averageCycleLength'] as List) {
        expectNum(averageCycleLength(starts, a['h'] as int), a['out'], 'avg');
      }
      for (final a in s['averageFollicularGrowthInDays'] as List) {
        expectNum(
          averageFollicularGrowthInDays(starts, ovs, a['h'] as int),
          a['out'],
          'follicular',
        );
      }
      for (final a in s['uncertaintyDays'] as List) {
        expect(uncertaintyDays(starts, a['h'] as int), a['out']);
      }
      for (final a in s['cycleDay'] as List) {
        expect(
          getCycleDay(starts, a['date'] as String, today),
          a['out'],
          reason: 'cycleDay ${a['date']}',
        );
      }
      expect(
        daysSinceLastPeriodStart(starts, today),
        s['daysSinceLastPeriodStart'],
      );
      expect(hasStaleHistory(starts, today), s['hasStaleHistory']);
      final readings = [
        for (final r in i['readings'] as List)
          TemperatureReading(date: r['date'] as String, bbt: r['bbt'] as num),
      ];
      expect(detectBbtShiftEstimates(readings), s['bbtShifts']);
      for (final r in s['recalibrate'] as List) {
        expectNum(
          recalibrateBaseline(
            r['baseline'] as num,
            (r['lengths'] as List).cast<num>(),
          ),
          r['out'],
          'recalibrate',
        );
      }
    });
  }

  test('date arithmetic', () {
    for (final d in root['dateMath'] as List) {
      expect(addDays(d['base'] as String, d['n'] as int), d['addDays']);
      expect(toEpochDay(d['base'] as String), d['epoch']);
    }
  });

  test('forecast anchor liveness', () {
    for (final a in root['anchors'] as List) {
      expect(
        isForecastAnchorLive(
          a['anchor'] as String,
          a['today'] as String,
          a['band'] as int,
        ),
        a['out'],
      );
    }
  });
}

Map<String, Object?> _labelOpts(Object? label) => switch (label) {
  'luteal' => {'useLutealCalculation': true},
  'basic' => {'useLutealCalculation': false},
  'history3' => {'periodHistory': 3, 'ovulationHistory': 3},
  'luteal12' => {'useLutealCalculation': true, 'defaultLutealDays': 12},
  _ => <String, Object?>{},
};
