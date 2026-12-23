import 'package:material_ui/material_ui.dart' show Brightness, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/ui/screens/log.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/perimenopause_relief.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/history_row.dart';
import 'package:selenya/ui/screens/perimenopause.dart';

import '../support/app.dart';
import '../support/contrast.dart';

final _logs = [
  ...periodLogs,
  {
    'date': '2026-07-14',
    'symptoms': ['Insomnia'],
  },
  {
    'date': '2026-07-15',
    'symptoms': ['Insomnia', 'Hot flashes', 'Cramps'],
  },
];

void main() {
  testApp('empty history invites a first check-in', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.perimenopause);

    expect(find.textContaining('Not a diagnosis'), findsOneWidget);
    for (final text in [
      'Perimenopause',
      'Last 28 days',
      'Ready for your first check-in',
      'Add symptoms on a few days to create a personal, descriptive baseline.',
      'Log 5+ days in each window to compare',
      'Start a check-in',
      'No tracked midlife symptoms in this window',
      'This means none were logged; it does not mean none occurred.',
      'No strong cycle marker yet',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.bySemanticsLabel('0 out of 100'), findsOneWidget);
    await app.tap(find.text('Symptom groups'));
    expect(find.text('0%'), findsNWidgets(5));
  });

  testApp('summarises the past 28 days', (app) async {
    await app.seed(settings: onboarded, logs: _logs);
    await app.start();
    await app.open(Routes.perimenopause);

    for (final text in [
      'Your logged pattern is ready',
      'Calculated across 7 logged days with 25% calendar coverage.',
      'More symptom burden than the prior 28 days',
      'Update today’s check-in',
      'Insomnia',
      'Hot flashes',
      '2 days',
      '1 day',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Cramps'), findsNothing);
    expect(find.text('Latest Jul 15'), findsNWidgets(2));
    expect(find.bySemanticsLabel('14 out of 100'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(r'28-day window: .* to Jul 15, 14 burden score'),
      ),
      findsOneWidget,
    );
    await app.tap(find.text('Symptom groups'));
    expect(find.text('29%'), findsOneWidget);
    expect(find.text('14%'), findsOneWidget);
  });

  testApp('relief topics, questions, links and back work', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.perimenopause);

    final first = perimenopauseRelief.first;
    final sleep = perimenopauseRelief[1];
    expect(find.text(first.askAbout.first), findsNothing);
    await app.tap(find.text('To ask your doctor'));
    expect(find.text(first.askAbout.first), findsOneWidget);
    expect(find.text(sleep.askAbout.first), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Back'));

    await app.tap(find.text('What can help'));
    await app.tap(find.text(sleep.title));
    expect(find.text(sleep.intro), findsOneWidget);
    expect(find.text(first.intro), findsNothing);
    expect(find.text(sleep.tryNow.first), findsOneWidget);
    expect(find.text(sleep.askAbout.first), findsOneWidget);
    await app.tap(find.text('Read public-health guidance'));
    await app.tap(find.bySemanticsLabel('Back'));
    await app.tap(find.bySemanticsLabel('Back'));

    await app.tap(find.text('Sources'));
    await app.tap(find.text(perimenopauseSources.first.label));
    expect(app.device.opened.map((uri) => '$uri'), [
      sleep.sourceUrl,
      perimenopauseSources.first.url,
    ]);
    await app.tap(find.bySemanticsLabel('Back'));

    await app.tap(find.bySemanticsLabel('Back'));
    expect(find.byType(PerimenopauseScreen), findsNothing);
  });

  testApp('check-in closes the view and saves today', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.perimenopause);
    await app.tap(find.text('Start a check-in'));
    expect(find.byType(PerimenopauseScreen), findsNothing);
    expect(find.textContaining('July 15').hitTestable(), findsOneWidget);

    await app.tap(find.text('All symptoms'));
    await app.tap(find.text('Insomnia').first);
    await app.tap(find.text('Save'));
    final saved = await app.tester.runAsync<DailyLog?>(
      () => app.store.dailyLog('2026-07-15'),
    );
    expect(saved!.symptoms, ['Insomnia']);
  });

  testApp('a partner view cannot save from the check-in', (app) async {
    await app.seed(settings: {...onboarded, SK.partnerViewerMode: 'true'});
    await app.start();
    await app.open(Routes.perimenopause);
    await app.tap(find.text('Start a check-in'));
    expect(find.text('Wednesday, July 15').last, findsOneWidget);
    expect(find.byType(LogPage), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  });

  testApp('long and irregular cycles show their lengths', (app) async {
    await app.seed(settings: onboarded, logs: _irregular);
    await app.start();
    await app.open(Routes.perimenopause);
    for (final text in [
      'Cycle timing has shifted',
      'Some recent cycles sit outside 21–35 days',
      'A 60-day gap appears in your history',
      '49 days',
      '20 days',
      '79 days',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.byType(HistoryRow), findsNWidgets(3));
    expect(app.tester.takeException(), isNull);
  });

  for (final dark in [false, true]) {
    testApp('readable at 320 wide and double text, dark $dark', (app) async {
      if (dark) {
        app.tester.platformDispatcher.platformBrightnessTestValue =
            Brightness.dark;
        addTearDown(
          app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
        );
      }
      await app.seed(settings: onboarded, logs: [..._irregular, ..._logs]);
      await app.start(textScale: 2);
      app.tester.view.physicalSize = const Size(320, 640);
      await app.open(Routes.perimenopause);
      expect(app.tester.takeException(), isNull);
      expect(unreadableTexts(app.tester), isEmpty);
      for (final row in [
        'To ask your doctor',
        'What can help',
        'Symptom groups',
        'Sources',
      ]) {
        await app.tap(find.text(row));
        expect(app.tester.takeException(), isNull);
        expect(unreadableTexts(app.tester), isEmpty);
        await app.tap(find.bySemanticsLabel('Back'));
      }
    });
  }
}

final _irregular = [
  for (final start in ['2026-01-02', '2026-02-20', '2026-03-12', '2026-05-30'])
    {'date': start, 'flow': 'heavy'},
];
