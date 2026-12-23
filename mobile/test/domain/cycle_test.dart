import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/cycle.dart';

/// Port of app/src/engine/cycle.test.ts.
void main() {
  const today = '2026-02-10';
  EngineInput input(
    List<String> starts, [
    List<String> ovulations = const [],
  ]) => EngineInput(periodStarts: starts, ovulations: ovulations, today: today);

  group('predictNextPeriod', () {
    test('returns null with fewer than 2 periods', () {
      expect(predictNextPeriod(input(['2026-01-01'])), isNull);
      expect(predictNextPeriod(input([])), isNull);
    });
    test('uses a baseline without inventing a historical period', () {
      expect(
        predictNextPeriod(
          input(['2026-01-01']),
          const EngineOptions(baselineCycleLength: 30),
        ),
        '2026-01-31',
      );
    });
    test('predicts last start plus average length for regular cycles', () {
      expect(
        predictNextPeriod(input(['2026-01-01', '2026-01-29', '2026-02-26'])),
        '2026-03-26',
      );
    });
    test('truncates fractional averages (29, 28 → 28)', () {
      expect(
        predictNextPeriod(input(['2026-01-01', '2026-01-30', '2026-02-27'])),
        '2026-03-27',
      );
    });
    test('uses only the configured history window', () {
      expect(
        predictNextPeriod(
          input([
            '2025-06-01',
            '2025-07-20',
            '2026-01-01',
            '2026-01-29',
            '2026-02-26',
          ]),
          const EngineOptions(periodHistory: 2),
        ),
        '2026-03-26',
      );
    });
  });

  group('luteal mode', () {
    const luteal = EngineOptions(useLutealCalculation: true);
    const starts = ['2026-01-01', '2026-01-29'];
    test('anchors on last ovulation plus average luteal length', () {
      expect(
        predictNextPeriod(input(starts, ['2026-01-15', '2026-02-12']), luteal),
        '2026-02-26',
      );
    });
    test('re-anchors when a period started after the last ovulation', () {
      expect(
        predictNextPeriod(input(starts, ['2026-01-15']), luteal),
        '2026-02-26',
      );
    });
    test('average helpers agree with hand math', () {
      expect(averageFollicularGrowthInDays(starts, ['2026-01-15']), 14);
      expect(averageCycleLength(starts), 28);
    });
  });

  group('predictOvulation', () {
    const starts = ['2026-01-01', '2026-01-29'];
    test('uses follicular growth with two or more ovulations', () {
      expect(
        predictOvulation(input(starts, ['2025-12-18', '2026-01-15'])),
        '2026-02-12',
      );
    });
    test('falls back to predicted period − 14', () {
      expect(predictOvulation(input(starts)), '2026-02-12');
    });
    test('returns null when nothing is predictable', () {
      expect(predictOvulation(input(['2026-01-01'])), isNull);
    });
  });

  group('getCycleDay', () {
    const starts = ['2026-01-01', '2026-01-29'];
    test('is 1-based from the last period start', () {
      expect(getCycleDay(starts, '2026-01-29', today), 1);
      expect(getCycleDay(starts, '2026-02-10', today), 13);
    });
    test('refuses future and pre-history dates', () {
      expect(getCycleDay(starts, '2026-02-11', today), isNull);
      expect(getCycleDay(starts, '2025-12-31', today), isNull);
    });
  });

  group('uncertainty band', () {
    test('stays wide with fewer than 3 completed cycles', () {
      expect(uncertaintyDays(['2026-01-01', '2026-01-29']), 5);
    });
    test('tightens for regular cycles and widens for irregular ones', () {
      final regular = uncertaintyDays([
        '2025-11-05',
        '2025-12-03',
        '2025-12-31',
        '2026-01-28',
      ]);
      expect(regular, 2);
      expect(
        uncertaintyDays([
          '2025-11-05',
          '2025-11-30',
          '2026-01-04',
          '2026-02-01',
        ]),
        greaterThan(regular),
      );
    });
  });

  test('baseline moves only after 3 consecutive deviations', () {
    expect(recalibrateBaseline(28, [28, 28, 35]), 28);
    expect(recalibrateBaseline(28, [32, 33, 31]), 32);
    expect(recalibrateBaseline(28, [35, 34]), 28);
  });

  group('predict', () {
    test('assembles the full picture for a regular tracker', () {
      final p = predict(input(['2025-12-04', '2026-01-01', '2026-01-29']));
      expect(p.nextPeriodStart, '2026-02-26');
      expect(p.ovulationDate, '2026-02-12');
      expect(p.fertileWindow!.toJson(), {
        'start': '2026-02-07',
        'end': '2026-02-12',
      });
      expect(p.cycleDay, 13);
      expect(p.averageCycleLength, 28);
      expect(p.source, PredictionSource.basic);
    });
    test('reports insufficient data honestly', () {
      final p = predict(input(['2026-01-01']));
      expect(p.nextPeriodStart, isNull);
      expect(p.averageCycleLength, 0);
      expect(p.source, PredictionSource.insufficientData);
    });
    test('labels a baseline estimate separately', () {
      final p = predict(
        input(['2026-01-15']),
        const EngineOptions(baselineCycleLength: 29),
      );
      expect(p.nextPeriodStart, '2026-02-13');
      expect(p.averageCycleLength, 29);
      expect(p.source, PredictionSource.baseline);
    });
    test('selects luteal mode once 2 ovulations exist', () {
      final p = predict(
        input(['2026-01-01', '2026-01-29'], ['2026-01-15', '2026-02-12']),
      );
      expect(p.source, PredictionSource.luteal);
      expect(p.nextPeriodStart, '2026-02-26');
    });
    test('uses the six-day fertile window', () {
      expect(fertileWindow('2026-02-12').toJson(), {
        'start': '2026-02-07',
        'end': '2026-02-12',
      });
    });
  });

  group('detectBbtShiftEstimates', () {
    List<TemperatureReading> readings(Map<String, int> values) => [
      for (final entry in values.entries)
        TemperatureReading(date: '2026-01-${entry.key}', bbt: entry.value),
    ];
    test('estimates the day before a sustained shift', () {
      expect(
        detectBbtShiftEstimates(
          readings({
            '08': 3630,
            '09': 3640,
            '10': 3625,
            '11': 3635,
            '12': 3630,
            '13': 3640,
            '14': 3665,
            '15': 3670,
            '16': 3680,
          }),
        ),
        ['2026-01-13'],
      );
    });
    test('ignores a single spike', () {
      expect(
        detectBbtShiftEstimates(
          readings({
            '08': 3630,
            '09': 3640,
            '10': 3625,
            '11': 3635,
            '12': 3680,
            '13': 3630,
            '14': 3640,
          }),
        ),
        isEmpty,
      );
    });
    test('does not infer a shift from a sparse baseline', () {
      expect(
        detectBbtShiftEstimates(const [
          TemperatureReading(date: '2025-11-01', bbt: 3630),
          TemperatureReading(date: '2025-12-01', bbt: 3640),
          TemperatureReading(date: '2026-01-01', bbt: 3625),
          TemperatureReading(date: '2026-01-12', bbt: 3635),
          TemperatureReading(date: '2026-01-14', bbt: 3665),
          TemperatureReading(date: '2026-01-15', bbt: 3670),
          TemperatureReading(date: '2026-01-16', bbt: 3680),
        ]),
        isEmpty,
      );
    });
  });
}
