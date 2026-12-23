import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/screens/onboarding_model.dart';
import 'package:selenya/ui/screens/setup/finish.dart';
import 'package:selenya/ui/screens/setup/frame.dart';

import '../support/app.dart';
import '../support/contrast.dart';
import '../support/ui.dart';

ObDraft _draft(String goal, {String contraception = 'none'}) => ObDraft()
  ..birthYear = '1994'
  ..goal = goal
  ..contraception = contraception;

/// Goes through every page to the last one, answering what has to be answered,
/// and calls [look] on each.
Future<void> _walk(
  TestApp app, {
  required String goal,
  String method = 'None',
  List<String> areas = const [],
  Future<void> Function()? look,
}) async {
  final tester = app.tester;
  Future<void> press(String text) => app.tap(find.text(text).last);
  bool on(String title) => find.text(title).evaluate().isNotEmpty;
  for (var i = 0; i < 40; i++) {
    expect(tester.takeException(), isNull);
    expect(unreadableTexts(tester), isEmpty);
    await look?.call();
    if (on('You are ready to start')) return;
    if (on('What year were you born?')) {
      await tester.enterText(find.byType(TextField), '1994');
      await app.settle();
    }
    if (on('Store my selected health information locally')) {
      await press('Store my selected health information locally');
    }
    if (on('What should Selenya follow?')) await press(goal);
    if (on('Are you using contraception now?')) await press(method);
    if (on('What would you like to understand?')) {
      for (final area in areas) {
        await press(area);
      }
    }
    // The date can be left for later.
    final undated =
        on('Which date should your timeline start from?') &&
        on('Choose a date');
    await app.tap(undated ? find.text('Skip') : find.byType(PillButton).last);
  }
  fail('setup did not end');
}

Future<Map<String, String>> _stored(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))!;

void main() {
  test('the steps follow the goal and earlier answers', () {
    final cycle = _draft('cycle').steps(2026);
    expect(cycle, contains(ObStep.cycleHistory));
    expect(cycle, isNot(contains(ObStep.pregnancyContext)));
    expect(cycle, isNot(contains(ObStep.hormonalContext)));

    final hormonal = _draft('cycle', contraception: 'implant').steps(2026);
    expect(hormonal, contains(ObStep.hormonalContext));

    final pregnancy = _draft('pregnancy').steps(2026);
    expect(pregnancy, contains(ObStep.pregnancyContext));
    expect(_draft('ttc').steps(2026), contains(ObStep.ttcContext));
  });

  test('under 18s are not offered the AI step', () {
    final teen = _draft('cycle')..birthYear = '2011';
    expect(teen.steps(2026), isNot(contains(ObStep.ai)));
    expect(_draft('cycle').steps(2026), contains(ObStep.ai));
  });

  test('"none" clears the other answers and the reverse', () {
    expect(toggleAnswer(['a', 'b'], 'none', 'none'), ['none']);
    expect(toggleAnswer(['none'], 'a', 'none'), ['a']);
    expect(toggleAnswer(['a', 'b'], 'a', 'none'), ['b']);
  });

  testApp('a new user can finish setup, log a period and see an estimate', (
    app,
  ) async {
    final tester = app.tester;
    await app.start();
    Future<void> press(String text) => app.tap(find.text(text).last);

    await press('Get started');
    await tester.enterText(find.byType(TextField), 'Sam');
    await app.settle();
    await press('Continue as Sam');

    // The year is needed to go on.
    await press('Continue');
    expect(find.text('What year were you born?'), findsOneWidget);
    await tester.enterText(find.byType(TextField), '1994');
    await app.settle();
    expect(find.text('32 years old'), findsOneWidget);
    await press('Continue');

    await app.tap(find.text('Read the full privacy policy'));
    expect('${app.device.opened.single}', endsWith('PRIVACY_POLICY.md'));
    // So is consent.
    await press('Continue');
    expect(find.text('Read the full privacy policy'), findsOneWidget);
    await press('Store my selected health information locally');
    await press('Continue');

    await press('Understand my cycle');
    await press('Continue');
    await press('None');
    await press('Continue');

    // Pick 1 July and 3 June as period starts.
    await press('1');
    await press('It was July 1');
    await press('One before');
    await tester.tap(find.byTooltip('Previous month'));
    await app.settle();
    await app.settle();
    await tester.tap(find.text('3').last);
    await app.settle();
    await press('OK');
    await press('Continue');
    // Regularity and the usual lengths.
    await press('Continue');
    await press('Continue');

    // What to track, then the optional questions up to the summary.
    for (var i = 0; i < 10; i++) {
      await press('Continue');
    }
    expect(find.text('Your setup, Sam'), findsOneWidget);
    await press('Continue');
    await tester.enterText(find.byType(TextField).first, 'test-key');
    await app.settle();
    await press('Continue');
    await press('Open Selenya');
    for (var i = 0; i < 10; i++) {
      await app.settle();
    }

    expect(find.text('Your estimates'), findsOneWidget);
    expect(find.textContaining('Period estimate '), findsOneWidget);

    final settings = (await tester.runAsync(app.store.settings))!;
    expect(settings[SK.onboarded], '1');
    expect(settings[SK.cycleLength], '28');
    expect(settings.values, isNot(contains('test-key')));
    final profile = (await tester.runAsync(app.store.healthProfile))!;
    expect(profile.primaryGoal, 'cycle');
    final logs = (await tester.runAsync(app.store.dailyLogs))!;
    expect(logs.map((log) => log.date).toSet(), {'2026-06-03', '2026-07-01'});
    expect(app.vault.secrets[SecureSecretKeys.anthropicApiKey], 'test-key');
  });

  testApp('back returns to the previous question and keeps the answers', (
    app,
  ) async {
    await app.start();
    await app.tap(find.text('Get started'));
    await app.tester.enterText(find.byType(TextField), 'Sam');
    await app.settle();
    await app.tap(find.text('Continue as Sam'));
    await app.tester.binding.handlePopRoute();
    await app.settle();
    expect(find.text('Continue as Sam'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
  });

  const paths = [
    (goal: 'Understand my cycle', method: 'None', areas: ['Sexual wellbeing']),
    (goal: 'Try to conceive', method: 'Implant', areas: ['Sleep']),
    (goal: 'Follow my pregnancy', method: 'None', areas: <String>[]),
    (goal: 'Follow perimenopause', method: 'None', areas: <String>[]),
  ];
  for (final path in paths) {
    for (final dark in [false, true]) {
      testApp('every page reads: ${path.goal}${dark ? ', dark' : ''}', (
        app,
      ) async {
        final platform = app.tester.platformDispatcher;
        if (dark) {
          platform.platformBrightnessTestValue = Brightness.dark;
          addTearDown(platform.clearPlatformBrightnessTestValue);
        }
        await app.start();
        await _walk(
          app,
          goal: path.goal,
          method: path.method,
          areas: path.areas,
        );
      });
    }
    testApp('every page fits a small phone at double text: ${path.goal}', (
      app,
    ) async {
      await app.start(textScale: 2);
      app.tester.view.physicalSize = const Size(320, 640);
      await app.settle();
      await _walk(app, goal: path.goal, method: path.method, areas: path.areas);
    });
  }

  testApp('skipped questions store the same as unanswered ones', (app) async {
    Future<void> press(String text) => app.tap(find.text(text).last);
    await app.start();
    await press('Get started');
    await press('Skip');
    await app.tester.enterText(find.byType(TextField), '1994');
    await app.settle();
    await press('Continue');
    await press('Store my selected health information locally');
    await press('Continue');
    await press('Understand my cycle');
    await press('Continue');
    await press('Skip');
    // The last period: a date that is picked and cleared again is not kept.
    await press('2');
    expect(find.text('It was July 2'), findsOneWidget);
    await press('Clear date');
    expect(find.text('It was July 2'), findsNothing);
    await press('I don’t remember');
    await press('Skip');
    await press('Skip');
    // A length that cannot be right stops Continue; Skip puts the usual back.
    await app.tester.enterText(find.byType(TextField).first, '500');
    await app.settle();
    await press('Continue');
    expect(find.text('Please check'), findsOneWidget);
    await press('Skip');
    await _walk(app, goal: 'Understand my cycle');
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
    expect(await app.tester.runAsync(app.store.dailyLogs), isEmpty);
    expect(app.vault.secrets[SecureSecretKeys.anthropicApiKey], isNull);
  });

  testApp('a pregnancy date and the number of babies are stored', (app) async {
    Future<void> press(String text) => app.tap(find.text(text).last);
    await app.start();
    await press('Get started');
    await press('Skip');
    await app.tester.enterText(find.byType(TextField), '1994');
    await app.settle();
    await press('Continue');
    await press('Store my selected health information locally');
    await press('Continue');
    await press('Follow my pregnancy');
    await press('Continue');
    await press('Choose a date');
    await press('1');
    await press('OK');
    await press('Build pregnancy timeline');
    await press('2');
    await _walk(app, goal: 'Follow my pregnancy');
    await press('Open Selenya');
    for (var i = 0; i < 10; i++) {
      await app.settle();
    }

    expect((await _stored(app))[SK.pregnancyLMP], '2026-07-01');
    final profile = (await app.tester.runAsync(app.store.healthProfile))!;
    final reproductive = profile.json['reproductive'] as Map;
    expect(reproductive['pregnancyLmp'], '2026-07-01');
    expect(reproductive['numberOfBabies'], 2);
  });

  testApp('nothing is saved before the last button', (app) async {
    await app.start();
    await app.tap(find.text('Get started'));
    await _walk(app, goal: 'Understand my cycle');
    expect((await _stored(app))[SK.onboarded], isNull);
    expect((await _stored(app))[SK.birthYear], isNull);
    final profile = (await app.tester.runAsync(app.store.healthProfile))!;
    expect(profile.json['birthYear'], isNull);
    expect(await app.tester.runAsync(app.store.dailyLogs), isEmpty);
  });

  testWidgets('a failed finish says so and can be tried again', (tester) async {
    var tries = 0;
    await pumpScreen(
      tester,
      Scaffold(
        body: FinishPage(
          SetupContext(
            draft: ObDraft(),
            today: '2026-07-15',
            edit: (change) => change(),
            next: () {},
            back: () {},
            number: null,
            total: 1,
            scroll: ScrollController(),
          ),
          saving: false,
          error: 'Could not finish setup. Please try again.',
          finish: () => tries++,
        ),
      ),
    );
    expect(
      find.text('Could not finish setup. Please try again.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Open Selenya'));
    expect(tries, 1);
  });
}
