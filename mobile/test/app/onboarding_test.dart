import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';
import 'package:selenya/ui/screens/onboarding_model.dart';

import '../support/app.dart';

ObDraft _draft(String goal, {String contraception = 'none'}) => ObDraft()
  ..birthYear = '1994'
  ..goal = goal
  ..contraception = contraception;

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

    await press('Build my baseline  →');
    await tester.enterText(find.byType(TextFormField), 'Sam');
    await app.settle();
    await press('Continue as Sam');

    // The year is needed to go on.
    await press('Continue');
    expect(find.text('What year were you born?'), findsOneWidget);
    await tester.enterText(find.byType(TextFormField), '1994');
    await app.settle();
    expect(find.text('32 years old'), findsOneWidget);
    await press('Continue');

    await app.tap(find.text('Read the full privacy policy'));
    expect('${app.device.opened.single}', endsWith('PRIVACY_POLICY.md'));
    // So is consent.
    await press('Continue privately');
    expect(find.text('Read the full privacy policy'), findsOneWidget);
    await press('Store my selected health information locally');
    await press('Continue privately');

    await press('Understand my cycle');
    await press('Shape my setup');
    await press('None');
    await press('Continue');

    // Pick 1 July and 3 June as period starts.
    await press('Most recent');
    await press('1');
    await press('OK');
    await press('One before');
    await tester.tap(find.byTooltip('Previous month'));
    await app.settle();
    await app.settle();
    await tester.tap(find.text('3').last);
    await app.settle();
    await press('OK');
    await press('Continue');

    await press('Personalize my tracker');
    for (var i = 0; i < 6; i++) {
      await press('Continue');
    }
    expect(find.textContaining('Sam setup is ready'), findsOneWidget);
    await press('Continue to optional AI');
    await tester.enterText(find.byType(TextFormField).first, 'test-key');
    await app.settle();
    await press('Continue');
    await press('Enter Selenya');
    for (var i = 0; i < 10; i++) {
      await app.settle();
    }

    expect(find.text('My daily insights · Today'), findsOneWidget);
    expect(find.textContaining('Next period estimated in'), findsOneWidget);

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
    await app.tap(find.text('Build my baseline  →'));
    await app.tester.enterText(find.byType(TextFormField), 'Sam');
    await app.settle();
    await app.tap(find.text('Continue as Sam'));
    await app.tester.binding.handlePopRoute();
    await app.settle();
    expect(find.text('Continue as Sam'), findsOneWidget);
    expect(find.text('Sam'), findsOneWidget);
  });
}
