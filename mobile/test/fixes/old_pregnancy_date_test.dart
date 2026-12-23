import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/day_safety.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/ui/design/summary_model.dart';
import 'package:selenya/ui/screens/settings_actions.dart';

import '../support/app.dart';
import 'support.dart';

const _dating = {
  'pregnancyDating': {
    'method': 'clinician-edd',
    'inputDate': '2026-09-01',
    'authority': 'clinician-assigned',
  },
};

void main() {
  test('a pregnancy date counts only while pregnancy is the goal', () {
    for (final (goal, counts) in [
      ('pregnancy', true),
      ('cycle', false),
      ('ttc', false),
      ('peri', false),
    ]) {
      final profile = profileFor(goal, {
        'reproductive': {'contraception': 'none', ..._dating},
      });
      final status = pregnancyStatusOn('2026-07-15', profile, const []);
      expect(status, counts ? 'confirmed' : 'none', reason: goal);
      final model = SummaryModel(
        today: '2026-07-15',
        logs: const [],
        profile: profile,
      ).model;
      expect(model.pregnancy != null, counts, reason: goal);
    }
  });

  test('a positive test still counts after the goal changed', () {
    final profile = profileFor('cycle', {'reproductive': _dating});
    final logs = [
      day('2026-07-01', {'pregnancyTest': 'positive'}),
      day('2026-07-15', {
        'safetyCheckIn': {'pregnancyFainting': true},
      }),
    ];
    expect(pregnancyStatusOn('2026-07-15', profile, logs), 'possible');
    expect(
      safetyOn('2026-07-15', profile, logs).urgency,
      SafetyUrgency.emergency,
    );
  });

  testApp('the date stays stored and comes back with the goal', (app) async {
    await app.seed(settings: onboarded);
    final kept = await app.tester.runAsync(() async {
      await app.store.putHealthProfile({
        'goals': ['pregnancy'],
        'primaryGoal': 'pregnancy',
        'reproductive': _dating,
      });
      await setGoal(
        app.store,
        await app.store.healthProfile(),
        'cycle',
        hasPregnancyDate: true,
      );
      return (await app.store.healthProfile()).reproductive.pregnancyDating;
    });
    expect(kept!['inputDate'], '2026-09-01');
    await app.start();
    expect(find.text('Cycle'), findsWidgets);
  });
}
