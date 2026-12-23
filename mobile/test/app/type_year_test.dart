// The year of birth can be typed, by the same rule as on the wheel.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/setting_keys.dart';

import '../support/app.dart';

String _shown(TestApp app) =>
    app.tester.getSemantics(find.bySemanticsLabel('Year of birth')).value;

Future<void> _type(TestApp app, String text) async {
  await app.tap(find.text('Type the year'));
  await app.tester.enterText(find.byType(TextField), text);
  await app.settle();
  await app.tap(find.text('OK'));
}

/// Each place opens on its wheel with no year chosen. [goOn] presses the main
/// button and says whether the answer was taken.
final _places =
    <
      String,
      ({
        Future<void> Function(TestApp) open,
        Future<bool> Function(TestApp) goOn,
      })
    >{
      'setup': (
        open: (app) async {
          await app.start();
          for (final text in [
            'Store my selected health information locally',
            'Get started',
            'Understand my cycle',
            'Continue',
          ]) {
            await app.tap(find.text(text).last);
          }
        },
        goOn: (app) async {
          await app.tap(find.text('Continue').last);
          return find
              .text('Are you using contraception now?')
              .evaluate()
              .isNotEmpty;
        },
      ),
      'Your details': (
        open: (app) async {
          await app.seed(
            settings: {...onboarded}..remove(SK.birthYear),
            logs: periodLogs,
          );
          await app.start();
          await app.open(Routes.details);
          await app.tap(find.text('Year of birth'));
        },
        goOn: (app) async {
          await app.tap(find.text('Save').last);
          final profile = (await app.tester.runAsync(app.store.healthProfile))!;
          return profile.birthYear != null;
        },
      ),
    };

void main() {
  for (final MapEntry(key: place, value: (:open, :goOn)) in _places.entries) {
    testApp('$place: a year can be typed', (app) async {
      await open(app);
      expect(_shown(app), 'Choose a year');
      await _type(app, '1998');
      expect(find.byType(AlertDialog), findsNothing);
      // The wheel follows, and nothing is saved before the main button.
      expect(_shown(app), '1998');
      expect(await goOn(app), isTrue);
      if (place == 'setup') return;
      final profile = (await app.tester.runAsync(app.store.healthProfile))!;
      expect(profile.birthYear, 1998);
      expect(profile.privacy.ageBand, 'adult');
    });

    for (final (name, text, message) in const [
      (
        'too young',
        '2013',
        'Selenya is for people aged 13 or older. It goes by your birth year, '
            'so you can start in the year after you turn 13.',
      ),
      ('too old', '1905', 'Check the year. Selenya takes ages up to 120.'),
      ('incomplete', '199', 'Type all four digits of the year.'),
      ('empty', '', 'Type all four digits of the year.'),
    ]) {
      testApp('$place: a year that is $name is not taken', (app) async {
        await open(app);
        await _type(app, text);
        expect(find.text(message), findsOneWidget);
        expect(find.byType(AlertDialog), findsOneWidget);
        await app.tap(find.text('Cancel'));
        expect(_shown(app), 'Choose a year');
        expect(await goOn(app), isFalse);
      });
    }

    testApp('$place: the youngest and the oldest age are taken', (app) async {
      await open(app);
      await _type(app, '1906');
      expect(_shown(app), '1906');
      await _type(app, '2012');
      expect(_shown(app), '2012');
      expect(await goOn(app), isTrue);
    });

    testApp('$place: cancel keeps what was chosen', (app) async {
      await open(app);
      await _type(app, '1990');
      await app.tap(find.text('Type the year'));
      await app.tester.enterText(find.byType(TextField), '1985');
      await app.tap(find.text('Cancel'));
      expect(find.byType(AlertDialog), findsNothing);
      expect(_shown(app), '1990');
      expect(await goOn(app), isTrue);
    });
  }

  testApp('setup: a typed year of 17 gets the same note as on the wheel', (
    app,
  ) async {
    await _places['setup']!.open(app);
    await _type(app, '2009');
    expect(
      find.text('Regional or guardian requirements may also apply.'),
      findsOneWidget,
    );
  });

  testApp('a length in days has only its wheel', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.open(Routes.details);
    await app.tap(find.text('Usual cycle'));
    expect(find.text('Type the year'), findsNothing);
  });
}
