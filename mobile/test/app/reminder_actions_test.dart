import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/engine/reminders.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/native_services.dart';

import '../support/app.dart';
import '../support/phone.dart';

/// The saved form of the original app, with one daily reminder on.
final _saved = serializeReminderPreferences(
  updateReminderPlan(
    defaultReminderPreferences(
      timeZone: 'Europe/London',
      startDate: '2026-07-01',
      permission: 'granted',
    ),
    'medication',
    enabled: true,
    localTime: '10:05',
  ),
);

/// Summer time in London, whatever zone the tests run in.
DateTime _london(int hour, [int minute = 0]) =>
    DateTime.utc(2026, 7, 15, hour - 1, minute).toLocal();

const _today = 'settings-medication:2026-07-15:10:05';

void main() {
  late FakePhone phone;
  Future<void> start(TestApp app, {String? reminders}) async {
    phone = FakePhone();
    app.notifications = phone;
    app.now = _london(10);
    await app.seed(
      settings: {SK.onboarded: '1', reminderSettingsKey: ?reminders},
    );
    await app.start();
    await app.settle();
  }

  Future<void> tapOn(TestApp app, String action) async {
    phone.taps.add(
      NotificationAction(
        action: action,
        reminderId: 'settings-medication',
        occurrenceKey: _today,
        route: 'today',
      ),
    );
    await app.settle();
  }

  bool isPlanned(String day) =>
      phone.rings('settings-medication', '2026-07-$day') == 1;

  testApp('the first start plans the reminders that were on', (app) async {
    await start(app, reminders: _saved);
    for (final day in ['15', '16', '31']) {
      expect(isPlanned(day), isTrue);
    }
  });

  testApp('nothing is planned when no reminder is on', (app) async {
    await start(app);
    expect(phone.scheduled, isNull);
  });

  testApp('Done takes today off the plan and is saved', (app) async {
    await start(app, reminders: _saved);
    await tapOn(app, 'complete');
    expect(isPlanned('15'), isFalse);
    expect(isPlanned('16'), isTrue);
    await app.tester.runAsync(() async {
      final saved = await app.store.setting(reminderSettingsKey);
      expect(saved, contains('"completed"'));
    });
  });

  testApp('Snooze moves it 15 minutes, once', (app) async {
    await start(app, reminders: _saved);
    String snoozed() => phone.scheduled!
        .singleWhere((item) => item.occurrenceKey == _today)
        .fireAt;
    app.now = _london(10, 6);
    await tapOn(app, 'snooze');
    final first = snoozed();
    expect(DateTime.parse(first), _london(10, 21).toUtc());
    app.now = _london(10, 10);
    await tapOn(app, 'snooze');
    expect(snoozed(), first);
  });

  testApp('a tap on a repeating reminder counts for the day it was for', (
    app,
  ) async {
    await start(app, reminders: _saved);
    for (final (hour, day) in [(12, '15'), (32, "16")]) {
      app.now = _london(hour);
      phone.taps.add(
        const NotificationAction(
          action: 'snooze',
          reminderId: 'settings-medication',
          occurrenceKey: null,
          route: 'today',
        ),
      );
      await app.settle();
      expect(
        phone.scheduled!.singleWhere((item) => item.state == 'snoozed'),
        isA<MaterializedReminderRequest>().having(
          (item) => item.occurrenceKey,
          'the day',
          'settings-medication:2026-07-15:10:05',
        ),
        reason: day,
      );
    }
  });

  testApp('Done and Snooze in quick succession are both kept', (app) async {
    await start(app, reminders: _saved);
    for (final (action, day) in [('complete', '15'), ('snooze', '16')]) {
      phone.taps.add(
        NotificationAction(
          action: action,
          reminderId: 'settings-medication',
          occurrenceKey: 'settings-medication:2026-07-$day:10:05',
          route: 'today',
        ),
      );
    }
    await app.settle();
    await app.settle();
    await app.tester.runAsync(() async {
      final saved = await app.store.setting(reminderSettingsKey);
      expect(saved, allOf(contains('"completed"'), contains('"snoozed"')));
    });
  });
}
