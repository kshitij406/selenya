import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/ui/design/summary_model.dart';

import '../support/app.dart';
import 'support.dart';

const _ectopicSigns = {
  'flow': 'medium',
  'safetyCheckIn': {
    'pregnancyVaginalBleeding': true,
    'pregnancyShoulderPain': true,
  },
};

SafetyTriageResult _on(String today, List<DailyLog> logs, [String? goal]) =>
    SummaryModel(
      today: today,
      logs: logs,
      profile: goal == null ? profileWith() : profileFor(goal),
    ).model.safety;

void main() {
  group('7. a positive test is remembered', () {
    for (final result in ['positive', 'faint']) {
      test('$result, two days and ten weeks later', () {
        for (final later in ['2026-07-03', '2026-09-09']) {
          final safety = _on(later, [
            day('2026-07-01', {'pregnancyTest': result}),
            day(later, _ectopicSigns),
          ]);
          expect(safety.urgency, SafetyUrgency.emergency, reason: later);
        }
      });
    }

    test('until a later negative test', () {
      final safety = _on('2026-07-20', [
        day('2026-07-01', {'pregnancyTest': 'positive'}),
        day('2026-07-15', {'pregnancyTest': 'negative'}),
        day('2026-07-20', _ectopicSigns),
      ]);
      expect(safety.urgency, SafetyUrgency.none);
    });

    test(
      '"did not take a test" changes nothing, and bleeding does not either',
      () {
        final safety = _on('2026-07-20', [
          day('2026-07-01', {'pregnancyTest': 'positive'}),
          day('2026-07-02', {'pregnancyTest': 'not-taken'}),
          ...periods(['2026-07-10']),
          day('2026-07-20', _ectopicSigns),
        ]);
        expect(safety.urgency, SafetyUrgency.emergency);
      },
    );

    test('for no longer than a pregnancy can last', () {
      final safety = _on('2026-07-20', [
        day('2025-07-01', {'pregnancyTest': 'positive'}),
        day('2026-07-20', _ectopicSigns),
      ]);
      expect(safety.urgency, SafetyUrgency.none);
    });

    testApp('Log asks the pregnancy questions on the days after it', (
      app,
    ) async {
      await app.seed(
        settings: onboarded,
        logs: [
          {'date': '2026-07-10', 'pregnancyTest': 'positive'},
        ],
      );
      await app.start();
      await app.openLog();
      await app.tap(find.text('Feeling unwell or unsafe?').last);
      await app.tester.drag(
        find.byType(Scrollable).last,
        const Offset(0, -200),
      );
      await app.settle();
      expect(find.text('Shoulder pain'), findsOneWidget);
    });
  });
}
