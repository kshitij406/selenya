import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/content/tracker_catalog.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/calendar.dart';
import 'package:selenya/ui/screens/settings_actions.dart';

import 'package:selenya/app/router.dart';

import '../support/app.dart';

Future<DailyLog?> _log(TestApp app, String date) =>
    app.tester.runAsync<DailyLog?>(() => app.store.dailyLog(date));
Future<Map<String, String>> _settings(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))!;

Future<void> _enterPin(TestApp app, String pin) async {
  for (final digit in pin.split('')) {
    await app.tester.tap(find.text(digit).last);
    await app.tester.pump(const Duration(milliseconds: 60));
  }
  // Hashing runs outside the test clock. The digits clear when it is done.
  for (var i = 0; i < 100; i++) {
    await app.settle();
    if (find.bySemanticsLabel('4 of 4 digits entered').evaluate().isEmpty) {
      break;
    }
  }
}

void main() {
  test('a logged period wins over estimates on the calendar', () {
    final prediction = predict(
      const EngineInput(
        periodStarts: ['2026-05-06', '2026-06-03', '2026-07-01'],
        ovulations: [],
        today: '2026-07-15',
      ),
    );
    DayMark mark(String date, [Set<String> logged = const {}]) =>
        dayMark(date, logged, prediction);
    expect(mark(prediction.nextPeriodStart!), DayMark.predicted);
    expect(
      mark(prediction.nextPeriodStart!, {prediction.nextPeriodStart!}),
      DayMark.period,
    );
    expect(mark(prediction.ovulationDate!), DayMark.ovulation);
    expect(mark(prediction.fertileWindow!.start), DayMark.fertile);
    expect(mark(addDays(prediction.nextPeriodStart!, 5)), DayMark.none);
    expect(dayMark('2026-07-15', const {}, null), DayMark.none);
  });

  testApp('Summary shows an estimate, and logging changes the day', (
    app,
  ) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    expect(find.text('9–19'), findsOneWidget);
    expect(find.text('Period estimate Jul 24–Aug 3'), findsOneWidget);

    await app.openLog();
    expect(find.text('July 15, day 15'), findsOneWidget);
    await app.tap(find.text('Heavy'));
    // Heavy flow opens the safety questions.
    expect(find.text('Thoughts of self-harm'), findsOneWidget);
    await app.tap(find.text('Cramps').first);
    await app.tap(find.text('Save'));
    expect(find.text('Saved'), findsOneWidget);
    final saved = await _log(app, '2026-07-15');
    expect(saved!.flow, 'heavy');
    expect(saved.symptoms, ['Cramps']);
    await app.tap(find.bySemanticsLabel('Close'));
    expect(find.text('Period logged'), findsOneWidget);
  });

  testApp('the period button keeps the rest of the day', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        ...periodLogs,
        {
          'date': '2026-07-15',
          'flow': 'light',
          'symptoms': ['Cramps'],
          'fromLater': 1,
        },
      ],
    );
    await app.start();
    await app.tap(find.text('Period logged'));
    var log = await _log(app, '2026-07-15');
    expect(log!.json.containsKey('flow'), isFalse);
    expect(log.symptoms, ['Cramps']);
    // A second tap brings the same flow back.
    await app.tap(find.text('Log period'));
    log = await _log(app, '2026-07-15');
    expect(log!.flow, 'light');
    expect(log.json['fromLater'], 1);
  });

  testApp('the period button removes a day with nothing else', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.tap(find.text('Log period'));
    expect((await _log(app, '2026-07-15'))!.flow, 'medium');
    await app.tap(find.text('Period logged'));
    expect(await _log(app, '2026-07-15'), isNull);
  });

  testApp('the safety questions open once for a day, also after a restart', (
    app,
  ) async {
    await app.seed(
      settings: onboarded,
      logs: [
        {'date': '2026-07-15', 'flow': 'heavy'},
      ],
    );
    await app.start();
    final question = find.text('Thoughts of self-harm');
    await app.openLog();
    expect(question, findsOneWidget);
    expect((await _settings(app))[SK.safetyListOpenedFor], '2026-07-15');
    await app.tap(find.bySemanticsLabel('Close'));
    await app.openLog();
    expect(question, findsNothing);
    // It stays on this phone.
    final export = await app.tester.runAsync(() => exportFile(app.store));
    expect(export, isNot(contains(SK.safetyListOpenedFor)));
  });

  testApp('Log follows the chosen trackers', (app) async {
    await app.seed(
      settings: {
        ...onboarded,
        trackerCustomizationKey: '{"order":["notes","mood"],"hidden":["flow"]}',
      },
    );
    await app.start();
    await app.openLog();
    expect(find.text('Notes'), findsOneWidget);
    expect(find.text('Flow'), findsNothing);
    expect(
      app.tester.getTopLeft(find.text('Notes')).dy,
      lessThan(app.tester.getTopLeft(find.text('Mood')).dy),
    );
  });

  testApp('the calendar keeps its key and warning above the months', (
    app,
  ) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.tap(find.bySemanticsLabel('Calendar'));
    final warning = find.textContaining('must not be used');
    final legend = find.text('Fertile window (estimate)');
    final before = app.tester.getTopLeft(warning);
    await app.tester.drag(find.text('July'), const Offset(0, -500));
    await app.settle();
    expect(app.tester.getTopLeft(warning), before);
    expect(
      find.ancestor(of: legend, matching: find.byType(CustomScrollView)),
      findsNothing,
    );
  });

  testApp('period days can be added and removed on the calendar', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.tap(find.bySemanticsLabel('Calendar'));
    await app.tap(find.text('Edit period dates'));
    await app.tap(find.bySemanticsLabel(RegExp('July 6')));
    await app.tap(find.bySemanticsLabel(RegExp('July 5')));
    expect((await _log(app, '2026-07-06'))!.flow, 'medium');
    expect(await _log(app, '2026-07-05'), isNull);
  });

  group('PIN lock', () {
    Future<void> locked(TestApp app) async {
      await app.seed(settings: onboarded, logs: periodLogs);
      await app.tester.runAsync(() => setPin(app.store, '4821'));
      await app.start();
    }

    testApp('hides the app until the PIN is right', (app) async {
      await locked(app);
      expect(find.text('Log period'), findsNothing);
      await _enterPin(app, '1111');
      expect(find.text('Log period'), findsNothing);
      await _enterPin(app, '4821');
      expect(find.text('Log period'), findsOneWidget);
    });

    testApp('waits after five wrong PINs, also after a restart', (app) async {
      await locked(app);
      for (var i = 0; i < 5; i++) {
        await _enterPin(app, '1111');
      }
      final until = int.parse((await _settings(app))[SK.pinLockUntil]!);
      expect(until, app.now.millisecondsSinceEpoch + 30000);
      await _enterPin(app, '4821');
      expect(find.text('Log period'), findsNothing);

      app.now = app.now.add(const Duration(seconds: 31));
      await app.tester.pump(const Duration(seconds: 1));
      await _enterPin(app, '4821');
      expect(find.text('Log period'), findsOneWidget);
      expect((await _settings(app))[SK.pinFailCount], isNull);
    });

    testApp('locks again when the app goes to the background', (app) async {
      await locked(app);
      await _enterPin(app, '4821');
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        app.tester.binding.handleAppLifecycleStateChanged(state);
      }
      await app.settle();
      expect(app.container.read(sessionProvider).locked, isTrue);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        app.tester.binding.handleAppLifecycleStateChanged(state);
      }
      await app.settle();
      expect(find.text('Log period'), findsNothing);
    });
  });

  group('settings', () {
    Future<void> open(
      TestApp app, {
      Map<String, String> more = const {},
    }) async {
      await app.seed(settings: {...onboarded, ...more}, logs: periodLogs);
      await app.start();
      await app.open(Routes.settings);
    }

    testApp('switching to pregnancy asks for a date and saves it', (app) async {
      await open(app);
      await app.tap(find.text('Pregnancy'));
      expect(find.textContaining('Add your current dating'), findsOneWidget);
      await app.tap(find.text('First day of last period').last);
      await app.tap(find.text('1'));
      await app.tap(find.text('OK'));
      await app.tap(find.text('Update pregnancy timeline'));
      final profile = await app.tester.runAsync(app.store.healthProfile);
      expect(profile!.reproductive.pregnancyDating!['inputDate'], '2026-07-01');
      expect((await _settings(app))[SK.pregnancyLMP], '2026-07-01');
    });

    testApp('export and import work through files', (app) async {
      await open(app);
      await app.tap(find.text('Export a backup file'));
      final file = app.device.shared.single;
      expect(file.name, 'lunara-backup-2026-07-15.json');
      await app.tester.runAsync(() => app.store.deleteDailyLog('2026-07-01'));

      app.device.picked = file.text;
      await app.tap(find.text('Import from file'));
      expect(find.text('Imported 15 days.'), findsOneWidget);
      expect(await _log(app, '2026-07-01'), isNotNull);
    });

    testApp('an encrypted import with the wrong passphrase says so', (
      app,
    ) async {
      await open(app);
      app.device.picked = await app.tester.runAsync(
        () => encryptedExportFile(app.store, 'right words'),
      );
      await app.tap(find.text('Import from file'));
      await app.tester.enterText(find.byType(TextField).last, 'wrong words');
      await app.tap(find.text('Import').last);
      for (var i = 0; i < 20; i++) {
        await app.settle();
      }
      expect(find.text('Could not decrypt.'), findsOneWidget);
    });

    testApp('a file that is not an export is refused', (app) async {
      await open(app);
      app.device.picked = '{"hello": 1}';
      await app.tap(find.text('Import from file'));
      expect(find.text('Not a Lunara export file'), findsOneWidget);
    });

    testApp('unfinished features say they are unavailable', (app) async {
      await open(app);
      expect(find.text('Share my data with a partner'), findsNothing);
      expect(find.text('Encrypted cloud backup'), findsNothing);
      expect(find.textContaining('Apple Health'), findsNothing);
      await app.tap(find.byType(Switch).at(2));
      expect(
        find.textContaining(
          'Reminders cannot be delivered in this version, so',
        ),
        findsOneWidget,
      );
      expect(
        (await _settings(app))['reminderPlansV1'],
        contains('"enabled":true'),
      );
    });

    testApp('delete all data returns to setup', (app) async {
      await open(app);
      await app.tap(find.text('Delete all data'));
      await app.tap(find.text('Delete everything'));
      expect(find.text('A clearer map of your changing body.'), findsOneWidget);
      expect(await app.tester.runAsync(app.store.dailyLogs), isEmpty);
    });

    testApp('delete all data says when the remote copy stays', (app) async {
      app.client = MockClient((_) async => http.Response('', 500));
      await open(
        app,
        more: {
          SK.backupEndpoint: 'https://relay.example',
          SK.recoveryCode: 'ABCD-EFGH-JKLM-NPQR',
        },
      );
      await app.tap(find.text('Delete all data'));
      await app.tap(find.text('Delete everything'));
      expect(find.text('Your data was deleted here only'), findsOneWidget);
      expect(
        find.textContaining('your encrypted cloud backup'),
        findsOneWidget,
      );
    });
  });

  testApp('a viewed partner\'s data cannot be edited', (app) async {
    await app.seed(
      settings: {
        ...onboarded,
        SK.partnerViewerMode: 'true',
        SK.partnerViewerLabel: 'Alex',
      },
      logs: periodLogs,
    );
    await app.start();
    expect(find.textContaining('Viewing Alex cycle'), findsOneWidget);
    expect(find.text('Log period'), findsNothing);
    await app.tap(find.bySemanticsLabel('See today’s log'));
    expect(find.textContaining('read-only'), findsOneWidget);
    expect(find.text('Heavy'), findsNothing);
    expect(find.text('Save'), findsNothing);
  });

  for (final (name, logs) in [
    ('no data', const <JsonMap>[]),
    ('some data', periodLogs),
  ]) {
    testApp('every tab fits at double text size with $name', (app) async {
      await app.seed(settings: onboarded, logs: logs);
      await app.start(textScale: 2);
      expect(app.tester.takeException(), isNull);
      for (final tab in ['Calendar', 'Cycles', 'Summary']) {
        await app.tap(find.bySemanticsLabel(tab));
        expect(app.tester.takeException(), isNull, reason: tab);
      }
      await app.openLog();
      expect(app.tester.takeException(), isNull);
      await app.tap(find.bySemanticsLabel('Close'));
      await app.open(Routes.settings);
      expect(app.tester.takeException(), isNull);
    });
  }
}
