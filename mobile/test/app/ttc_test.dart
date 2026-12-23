import 'package:material_ui/material_ui.dart' show Brightness, Navigator, Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/ttc_guide.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/petal.dart';
import 'package:selenya/ui/screens/log.dart';
import 'package:selenya/ui/screens/ttc.dart';

import '../support/app.dart';
import '../support/contrast.dart';

void main() {
  testApp('empty history explains what is missing', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.ttc);

    for (final text in [
      'Trying',
      'Wednesday, July 15',
      'More data needed',
      'Selenya needs enough cycle history to estimate an ovulation window.',
      'More cycle history needed',
      'Two period starts create the first calendar estimate.',
      'Not started',
      'No temperatures are logged in the past 30 days.',
      'Ovulation tests',
      'No OPKs are logged in this cycle.',
      'No test date yet',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('0 of 14'), findsOneWidget);
    expect(find.textContaining('Expected period'), findsNothing);
    expect(
      find.textContaining('must not be used as contraception.'),
      findsOneWidget,
    );
    await app.tap(find.text('When to take a pregnancy test'));
    expect(
      find.text(
        'There is not enough cycle information to place a test on the calendar yet.',
      ),
      findsOneWidget,
    );
    expect(find.textContaining('Expected period'), findsNothing);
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
      'Positive test: higher-fertility estimate',
      'Estimated ovulation Jul 15 · ±5 days on the period estimate',
      '1 of 14',
      'Building baseline',
      'Last positive: Jul 13',
      'Calendar marker: Jul 29',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    // Sex days, BBT readings and ovulation tests are each 1.
    for (final text in [
      '1 day with sex logged in this estimated window',
      '1 reading in the past 30 days',
      '1 test this cycle',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(
      find.byWidgetPredicate((w) => w is DayCapsule && w.selected),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Jul 15, today, estimated ovulation'),
      findsOneWidget,
    );
    expect(find.bySemanticsLabel('Jul 10'), findsOneWidget);
    expect(find.bySemanticsLabel('Jul 16'), findsOneWidget);
    await app.tap(find.text('When to take a pregnancy test'));
    expect(find.text('Expected period Jul 29'), findsOneWidget);
    expect(find.textContaining('2026-'), findsNothing);
  });

  testApp('guide cards open, and links and back work', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.ttc);

    final card = ttcGuide.first;
    final body = find.text(card.body);
    expect(body, findsNothing);
    await app.tap(find.text('Learn'));
    expect(body, findsOneWidget);
    await app.tap(find.text('Read source').first);
    await app.tap(find.bySemanticsLabel('Back'));
    expect(body, findsNothing);
    await app.tap(find.text('Sources'));
    await app.tap(find.text(ttcSources.first.label));
    expect(app.device.opened.map((uri) => '$uri'), [
      card.sourceUrl,
      ttcSources.first.url,
    ]);
    await app.tap(find.bySemanticsLabel('Back'));

    await app.tap(find.bySemanticsLabel('Back'));
    expect(find.byType(TtcScreen), findsNothing);
  });

  testApp('the buttons open Log for today', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.ttc);
    for (final button in ['Add a test', 'Temperature']) {
      // The card of the same name has no tap, so the button is first.
      await app.tap(find.text(button).first);
      expect(find.byType(LogPage), findsOneWidget);
      Navigator.of(app.tester.element(find.byType(LogPage))).pop();
      await app.settle();
    }
  });

  testApp('a partner view has no buttons', (app) async {
    await app.seed(
      settings: {...onboarded, SK.partnerViewerMode: 'true'},
      logs: periodLogs,
    );
    await app.start();
    await app.open(Routes.ttc);
    expect(find.text('Add a test'), findsNothing);
    expect(find.text('Likely fertile days'), findsOneWidget);
  });

  testApp('shows tests and temperatures, and no old estimate', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        ...periodLogs,
        {'date': '2026-07-10', 'opk': 'negative', 'bbt': 3625},
        {'date': '2026-07-15', 'opk': 'positive', 'bbt': 3640},
      ],
    );
    await app.start();
    await app.open(Routes.ttc);
    for (final text in [
      'Negative',
      'Positive',
      '36.40 °C',
      '2 tests this cycle',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.bySemanticsLabel(RegExp('lowest 36.25')), findsOneWidget);
  });

  testApp('long and irregular cycles fit', (app) async {
    await app.seed(settings: onboarded, logs: _irregular);
    await app.start();
    await app.open(Routes.ttc);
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
      await app.seed(
        settings: onboarded,
        logs: [
          ...periodLogs,
          {'date': '2026-07-13', 'opk': 'positive', 'bbt': 3640},
          {
            'date': '2026-07-14',
            'opk': 'negative',
            'events': ['Prenatal vitamin'],
          },
        ],
      );
      await app.start(textScale: 2);
      app.tester.view.physicalSize = const Size(320, 640);
      await app.open(Routes.ttc);
      expect(app.tester.takeException(), isNull);
      expect(unreadableTexts(app.tester), isEmpty);
      for (final row in ['When to take a pregnancy test', 'Learn', 'Sources']) {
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
