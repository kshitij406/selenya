import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/perimenopause_relief.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/perimenopause.dart';

import '../support/app.dart';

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

    for (final text in [
      'Midlife changes',
      'Your monthly symptom snapshot',
      'Not a diagnosis',
      'Ready for your first check-in',
      'Add symptoms on a few days to create a personal, descriptive baseline.',
      'log 5+ days in each window to compare',
      'Start a check-in',
      'No tracked midlife symptoms in this window',
      'This means none were logged; it does not mean none occurred.',
      'No strong cycle marker yet',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.bySemanticsLabel('0 out of 100'), findsOneWidget);
    expect(find.text('0%'), findsNWidgets(5));
  });

  testApp('summarises the past 28 days', (app) async {
    await app.seed(settings: onboarded, logs: _logs);
    await app.start();
    await app.open(Routes.perimenopause);

    for (final text in [
      'Your logged pattern is ready',
      'Calculated across 7 logged days with 25% calendar coverage.',
      'more symptom burden than the prior 28 days',
      'Update today’s check-in',
      'Insomnia',
      '2 logged days · latest Jul 15',
      '1 logged day · latest Jul 15',
      '29%',
      '14%',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('Cramps'), findsNothing);
    // The row, and the relief topic chip.
    expect(find.text('Hot flashes'), findsNWidgets(2));
    expect(find.bySemanticsLabel('14 out of 100'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        RegExp(r'28-day window: .*, Jul 15 14 burden score$'),
      ),
      findsOneWidget,
    );
  });

  testApp('relief topics, questions, links and back work', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.perimenopause);

    final first = perimenopauseRelief.first;
    final sleep = perimenopauseRelief[1];
    expect(find.text(first.title), findsOneWidget);
    expect(find.text(first.askAbout.first), findsNothing);
    await app.tap(find.text('Questions for a clinician'));
    expect(find.text(first.askAbout.first), findsOneWidget);

    await app.tap(find.text('Sleep changes').first);
    expect(find.text(sleep.intro), findsOneWidget);
    expect(find.text(first.title), findsNothing);
    // As in the original, the questions stay open when the topic changes.
    expect(find.text(sleep.askAbout.first), findsOneWidget);

    await app.tap(find.text('Read public-health guidance'));
    await app.tap(find.text(perimenopauseSources.first.label));
    expect(app.device.opened.map((uri) => '$uri'), [
      sleep.sourceUrl,
      perimenopauseSources.first.url,
    ]);

    await app.tap(find.bySemanticsLabel('Close perimenopause view'));
    expect(find.byType(PerimenopauseScreen), findsNothing);
  });

  testApp('check-in closes the view and saves today', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.perimenopause);
    await app.tap(find.text('Start a check-in'));
    expect(find.byType(PerimenopauseScreen), findsNothing);
    expect(find.textContaining('July 15'), findsOneWidget);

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
    expect(find.text('Wednesday, July 15'), findsOneWidget);
    expect(find.text('Save'), findsNothing);
  });

  testApp('fits at double text size', (app) async {
    await app.seed(settings: onboarded, logs: _logs);
    await app.start(textScale: 2);
    await app.open(Routes.perimenopause);
    await app.tap(find.text('Questions for a clinician'));
    await app.tap(find.text(perimenopauseSources.last.label));
    expect(app.tester.takeException(), isNull);
  });
}
