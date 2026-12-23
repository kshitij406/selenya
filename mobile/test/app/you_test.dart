import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/content/tracker_catalog.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';
import 'package:selenya/ui/screens/ttc.dart';
import 'package:selenya/ui/design/tokens.dart';

import '../support/app.dart';
import '../support/contrast.dart';

const _start = {SK.onboarded: '1'};

Future<Map<String, String>> _settings(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))!;

void _phoneMode(TestApp app, Brightness brightness) {
  final dispatcher = app.tester.platformDispatcher
    ..platformBrightnessTestValue = brightness;
  addTearDown(dispatcher.clearPlatformBrightnessTestValue);
}

Future<void> _open(
  TestApp app, {
  Map<String, String> settings = const {},
  List<JsonMap> logs = const [],
  double textScale = 1,
}) async {
  await app.seed(settings: {..._start, ...settings}, logs: logs);
  await app.start(textScale: textScale);
  await app.open(Routes.you);
}

/// How the page on show is drawn.
Brightness _brightness(TestApp app) =>
    Palette.of(app.tester.element(find.byType(Text).last)).brightness;

void main() {
  testApp('every row opens its page and comes back', (app) async {
    await _open(app);
    for (final row in [
      'Private to you',
      'Reminders',
      'What you log',
      'Medicine',
      'Backup and export',
      'Partner sharing',
      'For your doctor',
      'Learn',
      'Assistant',
      'Appearance',
      'App icon',
      'Help and about',
    ]) {
      await app.tap(find.text(row));
      expect(find.text('What are you tracking?'), findsNothing, reason: row);
      expect(app.tester.takeException(), isNull, reason: row);
      app.container.read(routerProvider).pop();
      await app.settle();
      expect(find.text('What are you tracking?'), findsOneWidget, reason: row);
    }
    expect(find.text('Apple Health'), findsNothing);
  });

  testApp('the goal is saved and its page can be opened', (app) async {
    await _open(app);
    await app.tap(find.text('Trying'));
    expect((await _settings(app))[SK.goal], 'ttc');
    final profile = await app.tester.runAsync(app.store.healthProfile);
    expect(profile!.primaryGoal, 'ttc');
    await app.tap(find.text('Your daily guide'));
    expect(find.byType(TtcScreen), findsOneWidget);
  });

  testApp('pregnancy without a date says what is missing', (app) async {
    await _open(app);
    await app.tap(find.text('Pregnancy'));
    expect(find.text('Add a pregnancy date to see your week.'), findsOneWidget);
    expect(find.text('Add your pregnancy date'), findsOneWidget);
  });

  testApp('the goal cannot change in partner view', (app) async {
    await _open(
      app,
      settings: {SK.partnerViewerMode: 'true', SK.partnerViewerLabel: 'Alex'},
    );
    await app.tap(find.text('Trying'));
    expect(find.textContaining('can only be read here'), findsOneWidget);
    expect((await _settings(app))[SK.goal], isNull);
  });

  testApp('the rows say what is set', (app) async {
    app.vault.secrets[SecureSecretKeys.anthropicApiKey] = 'a-key';
    await app.tester.runAsync(
      () => app.store.addContraceptionRegimen({
        'id': 'one',
        'method': 'implant',
        'startDate': '2026-01-01',
      }),
    );
    await _open(
      app,
      settings: {
        // The assistant is off without a known age.
        SK.birthYear: '1994',
        trackerCustomizationKey: '{"hidden":["${defaultTrackerOrder.first}"]}',
      },
    );
    final all = defaultTrackerOrder.length;
    for (final state in ['Implant', '${all - 1} of $all shown', 'PIN off']) {
      expect(find.text(state, skipOffstage: false), findsOneWidget);
    }
    await app.tester.scrollUntilVisible(find.text('Assistant'), 200);
    expect(find.text('On'), findsOneWidget);
    expect(find.textContaining('a-key'), findsNothing);
  });

  testApp('appearance follows the choice, then the phone', (app) async {
    _phoneMode(app, Brightness.light);
    await _open(app);
    await app.tap(find.text('Appearance'));
    expect(_brightness(app), Brightness.light);

    await app.tap(find.text('Dark'));
    expect(_brightness(app), Brightness.dark);
    expect((await _settings(app))[SK.appearance], 'dark');
    expect(unreadableTexts(app.tester), isEmpty);
    // The phone changes, the choice stays.
    _phoneMode(app, Brightness.dark);
    await app.settle();
    await app.tap(find.text('Light'));
    expect(_brightness(app), Brightness.light);

    await app.tap(find.text('Match phone'));
    expect(_brightness(app), Brightness.dark);
    expect((await _settings(app))[SK.appearance], isNull);
    _phoneMode(app, Brightness.light);
    await app.settle();
    expect(_brightness(app), Brightness.light);
  });

  testApp('a saved choice is used at the start and stays on this phone', (
    app,
  ) async {
    _phoneMode(app, Brightness.light);
    await _open(app, settings: {SK.appearance: 'dark'});
    expect(_brightness(app), Brightness.dark);
    final file = await app.tester.runAsync(() => exportFile(app.store));
    expect(file, isNot(contains('appearance')));
  });

  testApp('an iPhone also has Apple Health', (app) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await _open(app);
      expect(find.text('Apple Health', skipOffstage: false), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  for (final brightness in Brightness.values) {
    for (final scale in [1.0, 2.0]) {
      testApp('fits and can be read, ${brightness.name} at $scale', (
        app,
      ) async {
        _phoneMode(app, brightness);
        for (final route in [Routes.you, Routes.appearance, Routes.appIcon]) {
          if (route == Routes.you) {
            await _open(app, settings: {SK.goal: 'peri'}, textScale: scale);
          } else {
            await app.open(route);
          }
          app.tester.view.physicalSize = Size(
            320 * app.tester.view.devicePixelRatio,
            5000 * app.tester.view.devicePixelRatio,
          );
          await app.settle();
          expect(app.tester.takeException(), isNull, reason: route);
          expect(unreadableTexts(app.tester), isEmpty, reason: route);
        }
      });
    }
  }
}
