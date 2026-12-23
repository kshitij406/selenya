import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/widget_snapshot.dart';
import 'package:selenya/ui/design/summary_model.dart';

import 'support.dart';

CycleWidgetSnapshot _widget(String today, List<DailyLog> logs) =>
    cycleWidgetSnapshot(
      SummaryModel(
        today: today,
        logs: logs,
        profile: profileWith(),
      ).model.forecast,
      logs,
      DateTime.utc(2026, 7, 15, 10),
    );

void main() {
  test('25. "Period" only while bleeding is logged', () {
    final short = periods(['2026-07-01'], days: 2);
    expect(_widget('2026-07-02', short).headline, 'Period · Day 2');
    // Today may not be logged yet.
    expect(_widget('2026-07-03', short).headline, 'Period · Day 3');
    expect(_widget('2026-07-04', short).headline, 'Cycle day 4');
    final long = periods(['2026-07-01'], days: 7);
    expect(_widget('2026-07-07', long).headline, 'Period · Day 7');
  });

  test('the days ahead are written too, so the text does not go stale', () {
    final days =
        _widget(
              '2026-07-02',
              periods(['2026-07-01'], days: 2),
            ).toJson()['days']!
            as Map;
    expect(days.keys.first, '2026-07-02');
    expect(days, hasLength(14));
    expect((days['2026-07-05'] as List).first, 'Cycle day 5');
    expect((days['2026-07-15'] as List).first, 'Cycle day 15');
  });
}
