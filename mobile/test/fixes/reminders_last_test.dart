import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/setting_keys.dart';

import '../support/app.dart';
import '../support/phone.dart';

String _saved(List<String> ids) {
  var preferences = defaultReminderPreferences(
    timeZone: 'Europe/London',
    startDate: '2026-07-01',
    permission: 'granted',
  );
  for (final id in ids) {
    preferences = updateReminderPlan(preferences, id, enabled: true);
  }
  return serializeReminderPreferences(preferences);
}

const _daily = [
  'cycle',
  'contraception',
  'medication',
  'bbt',
  'opk',
  'lifestyle',
];

void main() {
  for (final ids in [
    ['contraception'],
    [..._daily, 'pregnancy'],
  ]) {
    testApp('17. ${ids.length} on: still there after months unopened', (
      app,
    ) async {
      final phone = FakePhone();
      app
        ..notifications = phone
        ..now = DateTime.utc(2026, 7, 15, 9).toLocal();
      await app.seed(
        settings: {SK.onboarded: '1', reminderSettingsKey: _saved(ids)},
      );
      await app.start();
      await app.settle();
      for (final id in ids.where(_daily.contains)) {
        for (final days in [1, 15, 31, 200]) {
          final date = addDays('2026-07-15', days);
          expect(phone.rings('settings-$id', date), 1, reason: '$id $date');
        }
      }
      if (ids.contains('pregnancy')) {
        // Mondays only.
        expect(phone.rings('settings-pregnancy', '2026-12-21'), 1);
        expect(phone.rings('settings-pregnancy', '2026-12-22'), 0);
      }
      // An iPhone keeps 64 at most.
      expect(phone.scheduled!.length, lessThan(20));
    });
  }
}
