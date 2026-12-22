import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/engine/reminders.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/native_services.dart';

import '../support/app.dart';

class _Notifications implements NotificationService {
  final taps = StreamController<NotificationAction>();
  String answer = 'granted';
  List<MaterializedReminderRequest>? scheduled;
  @override
  bool get available => true;
  @override
  Future<String> permission({bool request = false}) async => answer;
  @override
  Future<void> schedule(List<MaterializedReminderRequest> requests) async =>
      scheduled = requests;
  @override
  Future<void> cancelAll() async => scheduled = null;
  @override
  Stream<NotificationAction> get actions => taps.stream;
}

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
  late _Notifications phone;
  Future<void> start(TestApp app, {String? reminders}) async {
    phone = _Notifications();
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

  bool isPlanned(String key) =>
      phone.scheduled!.any((item) => item.occurrenceKey == key);

  testApp('the first start plans the reminders that were on', (app) async {
    await start(app, reminders: _saved);
    expect(phone.scheduled, hasLength(greaterThan(25)));
    expect(isPlanned(_today), isTrue);
  });

  testApp('nothing is planned when no reminder is on', (app) async {
    await start(app);
    expect(phone.scheduled, isNull);
  });

  testApp('Done takes today off the plan and is saved', (app) async {
    await start(app, reminders: _saved);
    await tapOn(app, 'complete');
    expect(isPlanned(_today), isFalse);
    expect(isPlanned('settings-medication:2026-07-16:10:05'), isTrue);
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
