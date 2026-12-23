import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/ui/design/rows.dart';

import '../support/app.dart';
import '../support/phone.dart';

const _id = 'settings-period';

void main() {
  late FakePhone phone;
  Future<void> start(TestApp app, {JsonMap? profile, String? saved}) async {
    phone = FakePhone();
    app.notifications = phone;
    await app.seed(
      settings: {...onboarded, reminderSettingsKey: ?saved},
      logs: periodLogs,
    );
    if (profile != null) {
      await app.tester.runAsync(() => app.store.putHealthProfile(profile));
    }
    await app.start();
    await app.settle();
    await app.open('/settings/reminders');
  }

  final toggle = find.widgetWithText(SwitchRow, 'Period reminder');

  testApp('rings the day before the earliest day of the estimate', (app) async {
    await start(app);
    await app.tap(toggle);
    // Next period 29 July, 5 days either way.
    expect(
      phone.scheduled!.where((item) => item.reminderId == _id),
      hasLength(1),
    );
    expect(phone.rings(_id, '2026-07-23'), 1);
  });

  testApp('its text on the lock screen never says what it is', (app) async {
    await start(app);
    await app.tap(toggle);
    final words = RegExp(
      'period|cycle|bleed|menstru|fertil|pregnan|estimate|flow',
      caseSensitive: false,
    );
    for (final private in [true, false]) {
      if (!private) {
        await app.tap(find.widgetWithText(SwitchRow, 'Private previews'));
      }
      final request = phone.scheduled!.single;
      expect('${request.title} ${request.body}', isNot(matches(words)));
    }
  });

  testApp('follows a newly logged period', (app) async {
    await start(app);
    await app.tap(toggle);
    await app.tap(find.bySemanticsLabel('Back'));
    await app.tap(find.text('Log period').first);
    await app.settle();
    expect(phone.rings(_id, '2026-07-23'), 0);
  });

  testApp('is silent while estimates are paused', (app) async {
    await start(
      app,
      profile: {
        'goals': ['pregnancy'],
        'primaryGoal': 'pregnancy',
      },
    );
    await app.tap(toggle);
    expect(phone.scheduled ?? const [], isEmpty);
    expect(find.textContaining('no estimate right now'), findsOneWidget);
  });
}
