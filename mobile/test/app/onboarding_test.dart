import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/age.dart';
import 'package:selenya/domain/assistant_age.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/cycle_ring.dart';
import 'package:selenya/ui/design/wheel.dart';
import 'package:selenya/ui/screens/onboarding_model.dart';
import 'package:selenya/ui/screens/setup/ring.dart';
import 'package:selenya/ui/screens/setup/frame.dart';

import '../screens/every_screen.dart';
import '../support/app.dart';
import '../support/contrast.dart';
import '../support/ui.dart';

ObDraft _draft(String goal, {String contraception = 'none'}) => ObDraft()
  ..birthYear = '1994'
  ..goal = goal
  ..contraception = contraception;

Future<Map<String, String>> _stored(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))!;

/// The bar at the top, from 0 to 1. Null where there is none.
double? _bar(WidgetTester tester) =>
    tester.widgetList<SetupBar>(find.byType(SetupBar)).firstOrNull?.done;

void main() {
  test('no goal has more than 8 steps, and the needed ones are there', () {
    for (final goal in goalOptions) {
      for (final method in contraceptionOptions) {
        final pages = _draft(goal.id, contraception: method.id).pages;
        expect(pages.length, lessThanOrEqualTo(8), reason: goal.id);
        // Consent is on the first page, and the age check cannot be left out.
        expect(pages.take(3), [
          SetupPage.welcome,
          SetupPage.goal,
          SetupPage.birthYear,
        ]);
        expect(
          pages.contains(SetupPage.contraception),
          goal.id != 'pregnancy',
          reason: goal.id,
        );
        expect(pages.last, SetupPage.ring);
      }
    }
    expect(
      _draft('cycle', contraception: 'implant').pages,
      isNot(contains(SetupPage.lastPeriod)),
    );
  });

  test('"none" clears the other answers and the reverse', () {
    expect(toggleAnswer(['a', 'b'], 'none', 'none'), ['none']);
    expect(toggleAnswer(['none'], 'a', 'none'), ['a']);
    expect(toggleAnswer(['a', 'b'], 'a', 'none'), ['b']);
  });

  test('what setup does not ask is stored as not answered', () {
    final profile = normalizeHealthProfile(
      _draft('cycle').profile(year: 2026, now: '2026-07-15T12:00:00.000Z'),
      '2026-07-15T12:00:00.000Z',
    );
    final empty = createDefaultHealthProfile('2026-07-15T12:00:00.000Z');
    expect(profile.section('wellbeing'), empty.section('wellbeing'));
    expect(profile.section('biometrics'), isEmpty);
    expect(profile.cycle.abnormalities, isEmpty);
    expect(profile.cycle.typicalCycleLength, 28);
    expect(profile.cycle.typicalPeriodLength, 5);
    expect(profile.reproductive.numberOfBabies, isNull);
  });

  testApp('a new user can finish setup and see an estimate', (app) async {
    final tester = app.tester;
    await app.start();
    Future<void> press(String text) => app.tap(find.text(text).last);

    await app.tap(find.text('Read the full privacy policy'));
    expect('${app.device.opened.single}', endsWith('PRIVACY_POLICY.md'));
    // Consent is off until the person turns it on, and is needed to go on.
    await press('Get started');
    expect(find.text('Welcome to Selenya'), findsOneWidget);
    await press('Store my selected health information locally');
    await press('Get started');

    // No bar before the goal, which decides how many pages there are.
    expect(_bar(tester), isNull);
    await press('Understand my cycle');
    await press('Continue');
    expect(_bar(tester), greaterThan(0));

    // The wheel can be dragged.
    await chooseYear(app, 1994);
    await press('Continue');
    await press('None');
    await press('Continue');
    await press('1');
    await press('It was July 1');
    // Tapping a number brings it to the middle.
    await press('30');
    await press('Continue');
    await press('PCOS');
    await press('Continue');

    expect(_bar(tester), 1);
    expect(find.byType(CycleRing), findsOneWidget);
    final drawn = tester.widget<CycleRing>(find.byType(CycleRing)).days;
    await press('Open Selenya');
    for (var i = 0; i < 10; i++) {
      await app.settle();
    }

    expect(find.text('Your estimates'), findsOneWidget);
    expect(find.textContaining('Period estimate '), findsOneWidget);
    // Summary has the ring that setup drew.
    final ring = tester.widget<CycleRing>(find.byType(CycleRing));
    expect(
      [for (final day in ring.days) day.description],
      [for (final day in drawn) day.description],
    );

    final settings = await _stored(app);
    expect(settings[SK.onboarded], '1');
    expect(settings[SK.cycleLength], '30');
    expect(settings[SK.birthYear], '1994');
    final profile = (await tester.runAsync(app.store.healthProfile))!;
    expect(profile.primaryGoal, 'cycle');
    expect(profile.birthYear, 1994);
    expect(profile.conditions, ['pcos']);
    expect(profile.privacy.ageBand, 'adult');
    expect(profile.privacy.minimumAgeConfirmed, isTrue);
    expect(profile.privacy.consentLedger.first, {
      'purpose': 'local-health-storage',
      'state': 'granted',
      'version': 1,
      'decidedAt': isA<String>(),
    });
    final logs = (await tester.runAsync(app.store.dailyLogs))!;
    expect(logs.map((log) => log.date).toSet(), {'2026-07-01'});
  });

  testApp('back keeps the answers, and only back empties the bar', (app) async {
    await app.start();
    Future<void> press(String text) => app.tap(find.text(text).last);
    await press('Store my selected health information locally');
    await press('Get started');
    await press('Understand my cycle');
    await press('Continue');
    await chooseYear(app, 1994);
    await press('Continue');
    final before = _bar(app.tester)!;
    // A hormonal method leaves pages out. The bar only ever grows.
    await press('Implant');
    expect(_bar(app.tester), before);
    await press('None');
    expect(_bar(app.tester), before);
    await press('Continue');
    expect(_bar(app.tester), greaterThan(before));
    await app.tester.binding.handlePopRoute();
    await app.settle();
    expect(_bar(app.tester), before);
    expect(find.text('Are you using contraception now?'), findsOneWidget);
    // Still chosen, so it can go on at once.
    await press('Continue');
    expect(find.text('When did your last period start?'), findsOneWidget);
  });

  testApp('the year is no answer until the wheel is moved or tapped', (
    app,
  ) async {
    await app.start();
    Future<void> press(String text) => app.tap(find.text(text).last);
    await press('Store my selected health information locally');
    await press('Get started');
    await press('Understand my cycle');
    await press('Continue');
    expect(find.text('Skip'), findsNothing);

    Future<void> cannotGoOn() async {
      await press('Continue');
      expect(find.text('What year were you born?'), findsOneWidget);
    }

    // It starts on words, and the years beside them are nobody's.
    final wheel = find.bySemanticsLabel('Year of birth');
    String shown() => app.tester.getSemantics(wheel).value;
    expect(shown(), 'Choose a year');
    expect(find.textContaining('aged 13'), findsNothing);
    await cannotGoOn();
    // A tap on the words is no answer either.
    await press('Choose a year');
    await cannotGoOn();

    // Someone under 13 cannot go on.
    await press('2025');
    expect(shown(), '2025');
    expect(find.textContaining('aged 13 or older'), findsOneWidget);
    await cannotGoOn();

    // Back on the words, an answer is taken away again.
    await app.tester.drag(find.byType(NumberWheel), const Offset(0, 1500));
    await app.settle();
    expect(find.textContaining('aged 13'), findsNothing);
    await app.tester.fling(
      find.byType(NumberWheel),
      const Offset(0, -700),
      9000,
    );
    for (var i = 0; i < 6; i++) {
      await app.settle();
    }
    expect(shown(), 'Choose a year');
    await cannotGoOn();

    // A tap on a year is an answer.
    await chooseYear(app, 1994);
    await press('1995');
    expect(shown(), '1995');
    await press('Continue');
    expect(find.text('Are you using contraception now?'), findsOneWidget);
  });

  // The year the wheel once stood on, untouched.
  for (final (how, choose) in <(String, Future<void> Function(TestApp))>[
    (
      'a tap',
      (app) async {
        await chooseYear(app, 1997);
        await app.tap(find.text('1998'));
      },
    ),
    ('a screen reader', (app) => stepToYear(app, 1998)),
  ]) {
    testApp('someone born in 1998 can say so with $how', (app) async {
      await app.start();
      Future<void> press(String text) => app.tap(find.text(text).last);
      await press('Store my selected health information locally');
      await press('Get started');
      await press('Understand my cycle');
      await press('Continue');
      await choose(app);
      expect(
        app.tester.getSemantics(find.bySemanticsLabel('Year of birth')).value,
        '1998',
      );
      await press('Continue');
      expect(find.text('Are you using contraception now?'), findsOneWidget);
    });
  }

  test('setup and the assistant agree on every year of birth', () {
    for (var born = 1880; born <= 2030; born++) {
      final draft = _draft('cycle')..birthYear = '$born';
      final profile = normalizeHealthProfile(
        draft.profile(year: 2026, now: '2026-07-15T12:00:00.000Z'),
        '2026-07-15T12:00:00.000Z',
      );
      final adult = profile.privacy.ageBand == 'adult';
      expect(
        assistantAllowed(
          year: 2026,
          profile: profile,
          settings: draft.settings,
        ),
        adult,
        reason: '$born',
      );
      // Certainly 18, and no year that setup refuses.
      expect(adult, born <= 2007 && born >= 1906, reason: '$born');
      expect(validBirthYear(born, 2026), born <= 2013 && born >= 1906);
    }
  });

  testApp('who turns 18 this year is not an adult anywhere yet', (app) async {
    Future<void> press(String text) => app.tap(find.text(text).last);
    await app.start();
    await press('Store my selected health information locally');
    await press('Get started');
    await press('Follow my pregnancy');
    await press('Continue');
    await chooseYear(app, 2008);
    expect(find.textContaining('guardian requirements'), findsOneWidget);
    await press('2007');
    expect(find.textContaining('guardian requirements'), findsNothing);
    await press('2008');
    await press('Continue');
    await press('Choose a date');
    await press('1');
    await press('OK');
    await press('Continue');
    await press('Open Selenya');
    for (var i = 0; i < 10; i++) {
      await app.settle();
    }
    final profile = (await app.tester.runAsync(app.store.healthProfile))!;
    expect(profile.privacy.ageBand, '16-17');
    await app.open(Routes.assistant);
    expect(find.text('For adults only'), findsOneWidget);
  });

  for (final goal in setupGoals) {
    for (final dark in [false, true]) {
      testApp('every page reads: $goal${dark ? ', dark' : ''}', (app) async {
        final platform = app.tester.platformDispatcher;
        if (dark) {
          platform.platformBrightnessTestValue = Brightness.dark;
          addTearDown(platform.clearPlatformBrightnessTestValue);
        }
        await app.start();
        final pages = await visitSetup(app, goal, (_) async {
          expect(app.tester.takeException(), isNull);
          expect(unreadableTexts(app.tester), isEmpty);
        });
        expect(pages, lessThanOrEqualTo(8));
      });
    }
    testApp('every page fits a small phone at double text: $goal', (app) async {
      await app.start(textScale: 2);
      app.tester.view.physicalSize = const Size(320, 640);
      await app.settle();
      await visitSetup(
        app,
        goal,
        (_) async => expect(app.tester.takeException(), isNull),
      );
    });
  }

  testApp('questions that are left open are stored as before', (app) async {
    Future<void> press(String text) => app.tap(find.text(text).last);
    await app.start();
    await press('Store my selected health information locally');
    await press('Get started');
    await press('Understand my cycle');
    await press('Continue');
    await chooseYear(app, 1994);
    await press('Continue');
    await press('Skip');
    // A date that is picked and then not remembered is not kept.
    await press('2');
    expect(find.text('It was July 2'), findsOneWidget);
    await press('I don’t remember');
    await press('30');
    await press('Not sure');
    await press('None of these');
    await press('Open Selenya');
    for (var i = 0; i < 10; i++) {
      await app.settle();
    }

    expect((await _stored(app))[SK.cycleLength], '28');
    final profile = (await app.tester.runAsync(app.store.healthProfile))!;
    expect(
      profile.json['reproductive'],
      containsPair('contraception', 'prefer-not-to-say'),
    );
    expect(profile.json['cycle'], containsPair('dateConfidence', 'unknown'));
    expect(profile.json['cycle'], containsPair('regularity', 'unsure'));
    expect(await app.tester.runAsync(app.store.dailyLogs), isEmpty);
  });

  testApp('a pregnancy date is stored', (app) async {
    await app.start();
    await visitSetup(app, 'Follow my pregnancy', (_) async {});
    await app.tap(find.text('Open Selenya'));
    for (var i = 0; i < 10; i++) {
      await app.settle();
    }
    expect((await _stored(app))[SK.pregnancyLMP], '2026-07-01');
    final profile = (await app.tester.runAsync(app.store.healthProfile))!;
    expect(profile.reproductive.pregnancyLmp, '2026-07-01');
  });

  testApp('nothing is saved before the last button', (app) async {
    await app.start();
    await visitSetup(app, 'Understand my cycle', (_) async {});
    expect((await _stored(app))[SK.onboarded], isNull);
    expect((await _stored(app))[SK.birthYear], isNull);
    final profile = (await app.tester.runAsync(app.store.healthProfile))!;
    expect(profile.json['birthYear'], isNull);
    expect(await app.tester.runAsync(app.store.dailyLogs), isEmpty);
  });

  testApp('with less motion the pages fade and the ring is there', (app) async {
    app.tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      app.tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    await app.start();
    await visitSetup(app, 'Understand my cycle', (_) async {
      expect(
        find.descendant(
          of: find.byType(AnimatedSwitcher).first,
          matching: find.byType(SlideTransition),
        ),
        findsNothing,
      );
    });
    final ring = app.tester.widget<CycleRing>(find.byType(CycleRing));
    expect(ring.entrance!.value, 1);
  });

  testWidgets('a failed finish says so and can be tried again', (tester) async {
    var tries = 0;
    await pumpScreen(
      tester,
      Scaffold(
        body: RingPage(
          SetupContext(
            draft: _draft('cycle'),
            today: '2026-07-15',
            edit: (change) => change(),
            next: () {},
          ),
          saving: false,
          error: 'Could not finish setup. Please try again.',
          finish: () => tries++,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.text('Could not finish setup. Please try again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Open Selenya'));
    expect(tries, 1);
  });
}
