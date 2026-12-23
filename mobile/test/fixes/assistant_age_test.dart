import 'dart:async';

import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/assistant_age.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';

import '../support/app.dart';
import 'support.dart';

const _key = 'sk-ant-api-test';

void main() {
  bool allowed(num? profile, String? setting, {bool partner = false}) =>
      assistantAllowed(
        year: 2026,
        profile: profile == null ? null : profileWith({'birthYear': profile}),
        settings: {
          SK.birthYear: ?setting,
          if (partner) SK.partnerViewerMode: 'true',
        },
      );

  test('only people who are certainly 18 may use the assistant', () {
    expect(allowed(1994, '1994'), isTrue);
    expect(allowed(1994, null), isTrue);
    expect(allowed(null, '1994'), isTrue);
    expect(allowed(2007, '2007'), isTrue);
    // May still be 17.
    expect(allowed(2008, '2008'), isFalse);
    expect(allowed(2012, '2012'), isFalse);
  });

  test('an age that is not known, or not believable, is no', () {
    expect(allowed(null, null), isFalse);
    expect(allowed(null, ''), isFalse);
    expect(allowed(null, 'abcd'), isFalse);
    expect(allowed(0, null), isFalse);
    expect(allowed(1800, null), isFalse);
    expect(allowed(2090, null), isFalse);
    // The two copies disagree.
    expect(allowed(1994, '2012'), isFalse);
    expect(allowed(2012, '1994'), isFalse);
    // The year may be the partner's.
    expect(allowed(1994, '1994', partner: true), isFalse);
  });

  for (final (name, settings) in [
    ('under 18', {...onboarded, SK.birthYear: '2011'}),
    ('of unknown age', {...onboarded}..remove(SK.birthYear)),
    ('with a partner’s data', {...onboarded, SK.partnerViewerMode: 'true'}),
  ]) {
    testApp('someone $name cannot reach the AI, and the key stays', (
      app,
    ) async {
      await app.vault.write(SecureSecretKeys.anthropicApiKey, _key);
      await app.seed(settings: settings);
      await app.start();

      await app.open(Routes.assistant);
      expect(find.text('For adults only'), findsOneWidget);
      expect(find.byType(EditableText), findsNothing);
      expect(find.text('Set up the assistant'), findsNothing);
      expect(find.bySemanticsLabel('Open AI settings'), findsNothing);
      expect(find.textContaining('is not used'), findsOneWidget);
      expect(await app.vault.read(SecureSecretKeys.anthropicApiKey), _key);

      app.container.read(routerProvider).pop();
      await app.settle();
      await app.open(Routes.you);
      await app.tester.scrollUntilVisible(find.text('Assistant'), 200);
      expect(find.text('For adults only'), findsOneWidget);
      await app.open(Routes.insights);
      await app.tester.enterText(find.byType(EditableText), 'zzzz');
      await app.settle();
      expect(find.textContaining('ask Selenya AI'), findsNothing);
      expect(find.text('Ask a question'), findsNothing);
      expect(await app.vault.read(SecureSecretKeys.anthropicApiKey), _key);
    });
  }

  testApp('the key can still be removed by hand', (app) async {
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _key);
    await app.seed(settings: {...onboarded, SK.birthYear: '2011'});
    await app.start();
    await app.open(Routes.assistant);
    await app.tap(find.text('Remove saved key'));
    expect(await app.vault.read(SecureSecretKeys.anthropicApiKey), isNull);
    expect(find.text('The saved key was removed.'), findsOneWidget);
  });

  testApp('an open chat closes when the birth year changes', (app) async {
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _key);
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    expect(find.text('What would you like to understand?'), findsOneWidget);
    // Inside the test's clock, so it can only be waited for by settling.
    unawaited(app.store.setSetting(SK.birthYear, '2011'));
    await app.settle();
    expect(find.text('For adults only'), findsOneWidget);
    expect(find.byType(EditableText), findsNothing);
  });
}
