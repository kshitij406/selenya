import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/ttc_guide.dart';
import 'package:selenya/ui/screens/ttc.dart';

import '../support/app.dart';

void main() {
  testApp('empty history explains what is missing', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.ttc);

    for (final text in [
      'Trying to conceive',
      'WEDNESDAY, JULY 15',
      'More data needed.',
      'Selenya needs enough cycle history to estimate an ovulation window.',
      'More cycle history needed',
      'Two period starts create the first calendar estimate.',
      'BBT · not started',
      'No temperatures are logged in the past 30 days.',
      'OPK',
      'No OPKs are logged in this cycle.',
      'No test date yet',
      'There is not enough cycle information to place a test on the calendar yet.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('0/14'), findsOneWidget);
    expect(find.textContaining('Expected period'), findsNothing);
    expect(
      find.textContaining('must not be used as contraception.'),
      findsOneWidget,
    );
  });

  testApp('shows the estimated window and the logged evidence', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        ...periodLogs,
        {'date': '2026-07-12', 'sex': 'protected', 'bbt': 36.4},
        {'date': '2026-07-13', 'opk': 'positive'},
        {
          'date': '2026-07-14',
          'events': ['Prenatal vitamin'],
        },
      ],
    );
    await app.start();
    await app.open(Routes.ttc);

    for (final text in [
      'Higher-fertility estimate.',
      'Estimated ovulation Jul 15 · ±5 days on the period estimate',
      '1/14',
      'BBT · building baseline',
      'OPK · positive Jul 13',
      'Calendar marker: Jul 29',
      'Expected period Jul 29',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // Sex days, BBT readings and ovulation tests are each 1.
    expect(find.text('1'), findsNWidgets(3));
    expect(find.text('TODAY'), findsOneWidget);
    expect(
      find.bySemanticsLabel('Jul 15, today, estimated ovulation'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Jul 10'), findsOneWidget);
    expect(find.bySemanticsLabel('Jul 16'), findsOneWidget);
  });

  testApp('guide cards open, and links and back work', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.ttc);

    final card = ttcGuide.first;
    final body = find.textContaining(card.body);
    expect(body, findsNothing);
    await app.tap(find.text(card.title));
    expect(body, findsOneWidget);
    await app.tester.ensureVisible(body);
    await app.settle();
    await app.tester.tapOnText(find.textRange.ofSubstring('Read source'));
    await app.tap(find.text(ttcSources.first.label));
    expect(app.device.opened.map((uri) => '$uri'), [
      card.sourceUrl,
      ttcSources.first.url,
    ]);
    await app.tap(find.text(card.title));
    expect(body, findsNothing);

    await app.tap(find.bySemanticsLabel('Close fertility view'));
    expect(find.byType(TtcScreen), findsNothing);
  });

  testApp('fits at double text size', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start(textScale: 2);
    await app.open(Routes.ttc);
    await app.tap(find.text(ttcGuide.first.title));
    await app.tap(find.text(ttcSources.last.label));
    expect(app.tester.takeException(), isNull);
  });
}
