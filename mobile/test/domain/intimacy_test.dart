import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/perimenopause.dart';
import 'package:selenya/domain/engine/ttc.dart';

/// Approved change from the original: sex days come from the full intimacy
/// list. The old app reads only `sex`, which can hold a drive level.
void main() {
  const prediction = Prediction(
    nextPeriodStart: '2026-03-29',
    ovulationDate: '2026-03-15',
    fertileWindow: DateWindow(start: '2026-03-10', end: '2026-03-15'),
    uncertaintyDays: 2,
    cycleDay: 14,
    averageCycleLength: 28,
    source: PredictionSource.basic,
  );
  DailyLog log(String date, {String? sex, List<String>? events}) =>
      DailyLog({'date': date, 'sex': ?sex, 'intimacyEvents': ?events});
  int sexDays(List<DailyLog> logs) =>
      buildTtcOverview('2026-03-15', prediction, logs).fertileWindowSexDays;
  int entryDays(List<DailyLog> logs) =>
      periWindowSummary(logs, '2026-03-15').loggedDays;

  test('drive level picked before sex counts the day', () {
    expect(
      sexDays([
        log(
          '2026-03-12',
          sex: 'high-drive',
          events: ['high-drive', 'protected'],
        ),
      ]),
      1,
    );
  });

  test('sex picked before a drive level counts the day', () {
    expect(
      sexDays([
        log(
          '2026-03-12',
          sex: 'unprotected',
          events: ['unprotected', 'low-drive'],
        ),
      ]),
      1,
    );
  });

  test('several events on one day count once', () {
    expect(
      sexDays([
        log(
          '2026-03-12',
          sex: 'protected',
          events: ['protected', 'unprotected', 'oral', 'orgasm', 'high-drive'],
        ),
        log('2026-03-13', events: ['oral', 'masturbation', 'low-drive']),
      ]),
      1,
    );
  });

  test('old logs with only the sex field still count', () {
    final logs = [
      log('2026-03-11', sex: 'protected'),
      log('2026-03-12', sex: 'unprotected'),
      log('2026-03-13', sex: 'high-drive'),
      log('2026-03-09', sex: 'protected'),
    ];
    expect(sexDays(logs), 2);
    expect(entryDays(logs), 4);
  });

  test('an explicitly empty list overrides a leftover sex value', () {
    final logs = [log('2026-03-12', sex: 'protected', events: [])];
    expect(intimacyEventsOf(logs.single), isEmpty);
    expect(sexDays(logs), 0);
    expect(entryDays(logs), 0);
  });

  test('perimenopause counts a day logged only through the new list', () {
    expect(
      entryDays([
        log('2026-03-12', events: ['oral']),
      ]),
      1,
    );
  });
}
