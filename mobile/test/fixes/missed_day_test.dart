import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/stats.dart';
import 'package:selenya/ui/design/summary_model.dart';

import 'support.dart';

final _starts = every('2026-03-11', 28, 5);

List<int> _lengths(List<DailyLog> logs) => [
  for (final cycle in completedCycles(periodStartsFromLogs(logs))) cycle.length,
];

void main() {
  test('5. one or two days without an entry stay inside the period', () {
    for (final skip in [
      {2},
      {2, 3},
    ]) {
      final logs = periods(_starts, skip: skip);
      expect(periodStartsFromLogs(logs), _starts);
      final trend = bleedingTrend(logs);
      expect(trend.averageDays, 5);
      expect(trend.averageKnownFlowDays, 5 - skip.length);
    }
    // Three missing days are as likely to be two bleedings.
    expect(
      periodStartsFromLogs(periods(['2026-07-01'], days: 6, skip: {1, 2, 3})),
      ['2026-07-01', '2026-07-05'],
    );
  });

  test('light bleeding soon after a period does not restart the cycle', () {
    final spotting = [
      ...periods(_starts),
      for (final start in _starts) day(addDays(start, 13), {'flow': 'light'}),
    ];
    expect(_lengths(spotting), [28, 28, 28, 28]);
    final summary = SummaryModel(
      today: addDays(_starts.last, 15),
      logs: spotting,
      profile: profileWith(),
    );
    expect(summary.model.prediction.cycleDay, 16);
    expect(summary.lastPeriod!.start, _starts.last);
    expect(bleedingTrend(spotting).averageDays, 5);
  });

  test('heavier bleeding, a mark from Apple Health or a later day does', () {
    List<ISODate> starts(int after, JsonMap values) => periodStartsFromLogs([
      ...periods(['2026-07-01']),
      day(addDays('2026-07-01', after), values),
    ]);
    expect(starts(13, {'flow': 'medium'}), hasLength(2));
    expect(starts(13, {'flow': 'light', 'periodStart': true}), hasLength(2));
    expect(starts(15, {'flow': 'light'}), hasLength(2));
    expect(starts(14, {'flow': 'light'}), hasLength(1));
  });
}
