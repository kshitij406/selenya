import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';

import '../support/app.dart';
import '../support/phone.dart';

void main() {
  for (final (time, moved) in [('22:30', true), ('21:30', false)]) {
    testApp('18. a reminder at $time says when it arrives', (app) async {
      app.notifications = FakePhone();
      await app.seed(
        settings: {
          ...onboarded,
          reminderSettingsKey: serializeReminderPreferences(
            updateReminderPlan(
              defaultReminderPreferences(
                timeZone: 'UTC',
                startDate: '2026-07-01',
                permission: 'granted',
              ),
              'contraception',
              enabled: true,
              localTime: time,
            ),
          ),
        },
      );
      await app.start();
      await app.open('/settings/reminders');
      expect(
        find.textContaining('Quiet hours move this to 7:00'),
        moved ? findsOneWidget : findsNothing,
      );
    });
  }
}
