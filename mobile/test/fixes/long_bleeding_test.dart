import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/ui/design/summary_model.dart';

import 'support.dart';

SafetyTriageResult _on(String today, List<DailyLog> logs, [String? goal]) =>
    SummaryModel(
      today: today,
      logs: logs,
      profile: goal == null ? profileWith() : profileFor(goal),
    ).model.safety;

void main() {
  group('12. long bleeding', () {
    List<DailyLog> bleeding(int days, {Set<int> skip = const {}}) =>
        periods(['2026-07-01'], days: days, skip: skip);
    const longBleeding = 'bleeding-longer-than-seven-days';

    test('more than seven days is mentioned, without any answer ticked', () {
      for (final (days, expected) in [
        (7, SafetyUrgency.none),
        (8, SafetyUrgency.routine),
        (20, SafetyUrgency.routine),
      ]) {
        final safety = _on(addDays('2026-07-01', days - 1), bleeding(days));
        expect(safety.urgency, expected, reason: '$days days');
        expect(
          safety.reasons.map((reason) => reason.id),
          expected == SafetyUrgency.none ? isEmpty : [longBleeding],
        );
      }
    });

    test('a day that was not logged does not hide it', () {
      final safety = _on('2026-07-10', bleeding(10, skip: {4}));
      expect(safety.reasons.single.id, longBleeding);
    });

    test('in a possible pregnancy it cannot wait for an appointment', () {
      final logs = [
        day('2026-06-20', {'pregnancyTest': 'positive'}),
        ...bleeding(8),
      ];
      expect(_on('2026-07-08', logs).urgency, SafetyUrgency.sameDay);
    });

    test('it is one line in the history, on its last day', () {
      final model = SummaryModel(
        today: '2026-07-25',
        logs: bleeding(12),
        profile: profileWith(),
      );
      expect(model.flagged.single.$1, '2026-07-12');
    });

    test('it stops when the bleeding does', () {
      expect(_on('2026-07-20', bleeding(10)).urgency, SafetyUrgency.none);
    });
  });
}
