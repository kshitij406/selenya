// Your details: what setup no longer asks can be seen and changed.
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/wheel.dart';

import '../screens/every_screen.dart' show stepToYear;
import '../support/app.dart';

Future<HealthProfile> _profile(TestApp app) async =>
    (await app.tester.runAsync(app.store.healthProfile))!;

void main() {
  testApp('answers are saved in the fields they always had', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.open(Routes.details);
    Future<void> press(String text) => app.tap(find.text(text).last);

    await press('Name');
    await app.tester.enterText(find.byType(TextField), 'Sam');
    await press('Save');
    expect(find.text('Sam'), findsOneWidget);
    // It can be taken away again.
    await press('Name');
    await app.tester.enterText(find.byType(TextField), '');
    await press('Save');
    expect((await _profile(app)).displayName, isNull);

    await press('Weight');
    await app.tester.enterText(find.byType(TextField), '999');
    await press('Save');
    expect(find.textContaining('20 to 500'), findsOneWidget);
    await app.tester.enterText(find.byType(TextField), '61,5');
    await press('Save');
    expect((await _profile(app)).weightKg, 61.5);

    await press('Usual cycle');
    expect(find.byType(NumberWheel), findsOneWidget);
    await press('30');
    await press('Save');
    expect((await _profile(app)).cycle.typicalCycleLength, 30);
    final settings = (await app.tester.runAsync(app.store.settings))!;
    expect(settings[SK.cycleLength], '30');

    await press('Predictable cycles');
    await press('Often unpredictable');
    await app.tap(find.bySemanticsLabel('Back').last);
    expect((await _profile(app)).cycle.regularity, 'irregular');

    await press('Conditions');
    // The pause after a birth counts from setup, see docs/SETUP_STEPS.md.
    expect(find.text('Recently postpartum'), findsNothing);
    await press('PCOS');
    await press('Fibroids');
    await app.tap(find.bySemanticsLabel('Back').last);
    expect((await _profile(app)).conditions, ['pcos', 'fibroids']);
    expect(find.text('PCOS and 1 more'), findsOneWidget);
    expect(app.tester.takeException(), isNull);
  });

  testApp('urgent words are in view where signs are chosen', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.open(Routes.details);
    await app.tap(find.text('Cycle signs'));
    expect(
      find.text('Seek urgent care for severe symptoms.').hitTestable(),
      findsOneWidget,
    );
  });

  testApp('a new year of birth changes the age band with it', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.open(Routes.details);
    await app.tap(find.text('Year of birth'));
    await app.tester.fling(
      find.byType(NumberWheel),
      const Offset(0, -700),
      6000,
    );
    for (var i = 0; i < 6; i++) {
      await app.settle();
    }
    await app.tap(find.text('Save'));
    final profile = await _profile(app);
    // The wheel ends at the youngest who is certainly 13.
    expect(profile.birthYear, 2012);
    expect(profile.privacy.ageBand, '13-15');
  });

  testApp('an unknown year of birth has to be chosen before it is saved', (
    app,
  ) async {
    await app.seed(
      settings: {...onboarded}..remove(SK.birthYear),
      logs: periodLogs,
    );
    await app.start();
    await app.open(Routes.details);
    await app.tap(find.text('Year of birth'));
    expect(find.text('Choose a year'), findsOneWidget);
    await app.tap(find.text('Save'));
    expect(find.byType(NumberWheel), findsOneWidget);
    expect((await _profile(app)).birthYear, isNull);

    await app.tap(find.text('2012'));
    await app.tap(find.text('Save'));
    expect(find.byType(NumberWheel), findsNothing);
    expect((await _profile(app)).birthYear, 2012);
  });

  for (final how in ['a tap', 'a screen reader']) {
    testApp('someone born in 1998 can say so with $how', (app) async {
      await app.seed(
        settings: {...onboarded}..remove(SK.birthYear),
        logs: periodLogs,
      );
      await app.start();
      await app.open(Routes.details);
      await app.tap(find.text('Year of birth'));
      if (how == 'a tap') {
        final height = app.tester.getSize(find.byType(NumberWheel)).height / 5;
        // From the words below 2012 to 1997.
        await app.tester.drag(find.byType(NumberWheel), Offset(0, 16 * height));
        await app.settle();
        await app.tap(find.text('1998'));
      } else {
        await stepToYear(app, 1998);
      }
      await app.tap(find.text('Save'));
      final profile = await _profile(app);
      expect(profile.birthYear, 1998);
      expect(profile.privacy.ageBand, 'adult');
    });
  }

  testApp('a year that is saved shows as chosen', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.open(Routes.details);
    await app.tap(find.text('Year of birth'));
    expect(find.text('Choose a year'), findsNothing);
    expect(
      app.tester.getSemantics(find.bySemanticsLabel('Year of birth')).value,
      '1994',
    );
    await app.tap(find.text('Save'));
    expect(find.byType(NumberWheel), findsNothing);
    expect((await _profile(app)).birthYear, 1994);
  });

  testApp('a partner’s phone does not offer it', (app) async {
    await app.seed(
      settings: {
        ...onboarded,
        SK.partnerViewerMode: 'true',
        SK.partnerViewerLabel: 'Alex',
      },
      logs: periodLogs,
    );
    await app.start();
    await app.open(Routes.you);
    expect(find.text('Your details'), findsNothing);
  });
}
