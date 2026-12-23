import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/rows.dart';
import 'package:selenya/ui/screens/support_prompt.dart';

import '../support/app.dart';
import '../support/contrast.dart';

/// Settles until [found] shows, as a note does not stay for long.
Future<void> _waitFor(TestApp app, Finder found) async {
  for (var i = 0; i < 40 && found.evaluate().isEmpty; i++) {
    await app.settle();
  }
  expect(found, findsOneWidget);
}

const _viewing = {SK.partnerViewerMode: 'true', SK.partnerViewerLabel: 'Alex'};
const _leftBehind = {
  SK.legacyUnreadable: '[{"kind":"dailyLogs","id":"2026-01-02"}]',
};
const _imported = {
  'date': '2026-07-10',
  'steps': 900,
  'healthImports': {
    'steps': {'provider': 'apple-health'},
  },
};

Future<Map<String, String>> _settings(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))!;

Future<void> _open(
  TestApp app,
  String route, {
  Map<String, String> settings = const {},
  List<Map<String, Object?>> logs = const [],
  double textScale = 1,
}) async {
  await app.seed(settings: {...onboarded, ...settings}, logs: logs);
  await app.start(textScale: textScale);
  await app.open(route);
}

String _page(SettingsPart part) => Routes.settings(part);

Finder _switch(String title) => find.widgetWithText(SwitchRow, title).last;

void main() {
  testApp('a reminder that is on shows its time, and it can be changed', (
    app,
  ) async {
    await _open(app, _page(SettingsPart.reminders));
    expect(find.text('All off'), findsOneWidget);
    expect(find.text('9:00 AM'), findsNothing);
    await app.tap(_switch('Medication'));
    expect(find.text('1 on'), findsOneWidget);
    await app.tap(find.text('9:00 AM'));
    await app.tap(find.text('PM'));
    await app.tap(find.text('OK'));
    expect((await _settings(app))[reminderSettingsKey], contains('"21:00"'));
  });

  testApp('private previews and quiet hours are saved', (app) async {
    await _open(app, _page(SettingsPart.reminders));
    await app.tap(_switch('Private previews'));
    expect(
      (await _settings(app))[reminderSettingsKey],
      contains('"privatePreviews":false'),
    );
    await app.tap(find.text('Quiet hours'));
    final row = app.tester.widget<SwitchRow>(_switch('Quiet hours'));
    await app.tap(_switch('Quiet hours'));
    expect(app.tester.widget<SwitchRow>(_switch('Quiet hours')).on, !row.on);
    expect(find.text('From'), row.on ? findsNothing : findsOneWidget);
  });

  testApp('an encrypted export needs a passphrase', (app) async {
    await _open(app, _page(SettingsPart.backup), logs: periodLogs);
    await app.tap(find.text('Export encrypted'));
    await app.tester.enterText(find.byType(TextField), 'right words');
    await app.tap(find.text('Export'));
    await _waitFor(app, find.text('Encrypted export saved.'));
    expect(app.device.shared.single.name, 'lunara-encrypted-2026-07-15.json');
    expect(app.device.shared.single.text, isNot(contains('2026-07-01')));
    expect(find.text('Clear imported health data'), findsNothing);
  });

  // Such a phone has no other way to get its own data back.
  testApp('partner view can still import and restore', (app) async {
    await _open(app, _page(SettingsPart.backup), settings: _viewing);
    await app.tap(find.text('Import from file'));
    expect(find.textContaining('can only be read here'), findsNothing);
    await app.tap(find.text('Restore from cloud backup'));
    expect(find.text('Backup server address'), findsWidgets);
  });

  testApp('imported values can be cleared from Backup on Android', (app) async {
    await _open(app, _page(SettingsPart.backup), logs: [_imported]);
    await app.tap(find.text('Clear imported health data'));
    expect(
      find.textContaining('Cleared 1 imported value across 1 day.'),
      findsOneWidget,
    );
    expect(find.text('Clear imported health data'), findsNothing);
  });

  testApp('an iPhone clears imported values on Apple Health', (app) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await _open(app, _page(SettingsPart.backup), logs: [_imported]);
      expect(find.text('Clear imported health data'), findsNothing);
      await app.open(_page(SettingsPart.health));
      await app.tap(find.text('Clear imported health data'));
      expect(find.textContaining('Cleared 1 imported'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testApp('records left behind are on You and can be tried again', (app) async {
    await _open(app, Routes.you, settings: _leftBehind);
    await app.tap(find.textContaining('could not be read'));
    expect(find.text('Unreadable records'), findsOneWidget);
    await app.tap(find.text('Try to read them again'));
    expect(
      find.text('The old copy could not be opened. Nothing changed.'),
      findsOneWidget,
    );
    expect((await _settings(app))[SK.legacyUnreadable], isNotNull);
  });

  testApp('Backup opens the unreadable records', (app) async {
    await _open(app, _page(SettingsPart.backup), settings: _leftBehind);
    await app.tap(find.text('1 record could not be read'));
    expect(find.text('Try to read them again'), findsOneWidget);
  });

  testApp('the shared copy can be deleted', (app) async {
    final requests = <String>[];
    app.client = MockClient((request) async {
      requests.add(request.method);
      return http.Response('', 200);
    });
    await _open(
      app,
      _page(SettingsPart.partner),
      settings: {
        SK.partnerShareCode: 'ABCD-EFGH-JKLM-NPQR',
        SK.backupEndpoint: 'https://relay.example',
      },
    );
    await app.tap(find.text('Delete the shared copy'));
    await _waitFor(app, find.text('The shared copy was deleted.'));
    expect(requests, ['DELETE']);
    expect((await _settings(app))[SK.partnerShareCode], isNull);
    expect(find.text('Delete the shared copy'), findsNothing);
  });

  testApp('About opens the contact links', (app) async {
    await _open(app, _page(SettingsPart.about));
    expect(find.textContaining('not affiliated with Flo'), findsOneWidget);
    expect(find.textContaining('Not a medical device'), findsOneWidget);
    await app.tap(find.text('Contact'));
    await app.tap(find.text('Support on Ko-fi'));
    expect(app.device.opened, [koFiUri]);
  });

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testApp('fits and can be read, ${brightness.name} at $scale', (
        app,
      ) async {
        app.tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(
          app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
        );
        await app.seed(
          settings: {
            ...onboarded,
            ..._leftBehind,
            SK.partnerShareCode: 'ABCD',
            reminderSettingsKey: '{"quietHours":{"enabled":true}}',
          },
          logs: [...periodLogs, _imported],
        );
        await app.start(textScale: scale);
        for (final route in [
          for (final part in SettingsPart.values) _page(part),
          Routes.unreadable,
        ]) {
          await app.open(route);
          app.tester.view.physicalSize = Size(
            320 * app.tester.view.devicePixelRatio,
            5000 * app.tester.view.devicePixelRatio,
          );
          await app.settle();
          expect(app.tester.takeException(), isNull, reason: route);
          expect(unreadableTexts(app.tester), isEmpty, reason: route);
          app.container.read(routerProvider).pop();
          await app.settle();
        }
      });
    }
  }
}
