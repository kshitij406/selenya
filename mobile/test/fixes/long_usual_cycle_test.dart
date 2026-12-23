import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/forecast.dart';

import 'support.dart';

void main() {
  test('24. a usual cycle over 60 days is not shortened', () {
    for (final (length, next) in [
      (28, addDays('2026-07-01', 28)),
      (60, addDays('2026-07-01', 60)),
      (75, addDays('2026-07-01', 75)),
      (90, addDays('2026-07-01', 90)),
      // The app does not count a longer gap as one cycle, so it cannot say.
      (120, null),
    ]) {
      final forecast = Forecast(
        today: '2026-07-05',
        logs: periods(['2026-07-01']),
        profile: profileWith({
          'cycle': {'typicalCycleLength': length},
        }),
        regimens: const [],
      );
      expect(forecast.prediction.nextPeriodStart, next, reason: '$length');
    }
  });
}
