import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/cycle_forecast.dart';

/// Port of app/src/engine/cycleForecast.test.ts.
void main() {
  CycleForecast build(
    List<String> starts,
    String today, {
    List<String> ovulations = const [],
    CycleForecastOptions options = const CycleForecastOptions(),
  }) => buildCycleForecast(
    EngineInput(periodStarts: starts, ovulations: ovulations, today: today),
    options,
  );

  test('uses a median so one long cycle does not dominate', () {
    final f = build([
      '2026-01-01',
      '2026-01-29',
      '2026-02-26',
      '2026-04-02',
      '2026-04-30',
    ], '2026-05-10');
    expect(f.diagnostics.includedCycleLengths, [28, 28, 35, 28]);
    expect(f.diagnostics.robustCycleLengthDays, 28);
    expect(f.prediction.nextPeriodStart, '2026-05-28');
    expect(f.prediction.uncertaintyDays, greaterThanOrEqualTo(4));
  });

  test('keeps the first-cycle baseline separate from history', () {
    final f = build(
      ['2026-04-01'],
      '2026-04-20',
      options: const CycleForecastOptions(baselineCycleLength: 31),
    );
    expect(f.prediction.source, PredictionSource.baseline);
    expect(f.prediction.nextPeriodStart, '2026-05-02');
    expect(f.prediction.uncertaintyDays, 7);
    expect(f.diagnostics.completedCycleCount, 0);
  });

  test('does not invent a forecast without history or baseline', () {
    final f = build(['2026-04-01'], '2026-04-20');
    expect(f.prediction.nextPeriodStart, isNull);
    expect(f.prediction.source, PredictionSource.insufficientData);
    expect(f.diagnostics.periodWindow, isNull);
  });

  test('surfaces implausible intervals as exclusions', () {
    final f = build(['2026-01-01', '2026-01-05', '2026-02-02'], '2026-02-15');
    expect(f.diagnostics.excludedCycleLengths, [4]);
    expect(f.diagnostics.includedCycleLengths, [28]);
  });

  test('expresses calendar ovulation as a range', () {
    final f = build([
      '2026-01-01',
      '2026-01-29',
      '2026-02-26',
      '2026-03-26',
    ], '2026-04-01');
    expect(f.prediction.ovulationDate, '2026-04-09');
    expect(f.prediction.fertileWindow!.toJson(), {
      'start': '2026-04-04',
      'end': '2026-04-09',
    });
    expect(f.diagnostics.ovulationWindow!.toJson(), {
      'start': '2026-04-05',
      'end': '2026-04-15',
    });
    expect(f.diagnostics.fertileWindowRange!.toJson(), {
      'start': '2026-03-31',
      'end': '2026-04-15',
    });
  });

  test('keeps OPK and BBT evidence bounded to the current cycle', () {
    final evidence = build(
      ['2026-03-01', '2026-03-29'],
      '2026-04-12',
      options: const CycleForecastOptions(
        positiveOpkDates: ['2026-03-15', '2026-04-10'],
        bbtShiftDates: ['2026-03-16', '2026-04-11'],
      ),
    ).diagnostics.evidence;
    final opk = evidence.firstWhere(
      (e) => e.kind == ForecastEvidenceKind.opkSuggestive,
    );
    expect(opk.date, '2026-04-10');
    expect(opk.window!.toJson(), {'start': '2026-04-10', 'end': '2026-04-12'});
    expect(
      evidence
          .firstWhere((e) => e.kind == ForecastEvidenceKind.bbtRetrospective)
          .date,
      '2026-04-11',
    );
  });

  test('can anchor to a BBT shift when luteal history exists', () {
    const shifts = ['2026-01-15', '2026-02-12', '2026-03-12'];
    final f = build(
      ['2026-01-01', '2026-01-29', '2026-02-26'],
      '2026-03-15',
      ovulations: shifts,
      options: const CycleForecastOptions(bbtShiftDates: shifts),
    );
    expect(f.diagnostics.robustLutealLengthDays, 14);
    expect(f.diagnostics.forecastAnchor, ForecastAnchor.bbtLuteal);
    expect(f.prediction.source, PredictionSource.luteal);
    expect(f.prediction.nextPeriodStart, '2026-03-26');
    expect(f.prediction.ovulationDate, '2026-03-12');
  });
}
