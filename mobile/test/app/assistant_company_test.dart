import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';

import '../support/app.dart';

const _companies = {
  'anthropic': ('Anthropic', SecureSecretKeys.anthropicApiKey, 'sk-ant-api-x'),
  'openai': ('OpenAI', SecureSecretKeys.openAiApiKey, 'sk-x'),
  'openrouter': ('OpenRouter', SecureSecretKeys.openRouterApiKey, 'sk-or-x'),
};

String _line(String company) =>
    'Messages are sent to $company. Don’t include anything you need to keep private.';

void main() {
  for (final MapEntry(key: provider, value: (name, secret, key))
      in _companies.entries) {
    for (final (scale, size) in const [
      (1.0, Size(375, 667)),
      (1.0, Size(320, 568)),
      (2.0, Size(320, 568)),
    ]) {
      testApp(
        'says that $name gets the messages, at text size $scale on $size',
        (app) async {
          await app.vault.write(secret, key);
          await app.seed(settings: {...onboarded, SK.aiProvider: provider});
          await app.start(textScale: scale);
          app.tester.view.physicalSize = size;
          await app.open(Routes.assistant);
          final line = find.text(_line(name));
          void aboveTheBox() {
            expect(app.tester.takeException(), isNull);
            expect(line.hitTestable(), findsOneWidget);
            expect(
              app.tester.getRect(line).bottom,
              lessThan(app.tester.getRect(find.byType(TextField)).top),
            );
          }

          aboveTheBox();
          app.tester.view.viewInsets = const FakeViewPadding(bottom: 260);
          addTearDown(app.tester.view.resetViewInsets);
          await app.settle();
          expect(find.byType(TextField).hitTestable(), findsOneWidget);
          expect(find.text('Need urgent help?').hitTestable(), findsOneWidget);
          if (size.height > 600) return aboveTheBox();
          // No room above the box, so it is the last line of the page.
          expect(app.tester.takeException(), isNull);
          await app.tester.scrollUntilVisible(
            line,
            60,
            scrollable: find.byType(Scrollable).first,
          );
          await Scrollable.ensureVisible(
            app.tester.element(line),
            alignment: 0.5,
          );
          await app.settle();
          expect(line.hitTestable(), findsOneWidget);
        },
      );
    }
  }

  testApp('without a key nothing is sent, so it names nobody', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    expect(find.textContaining('Messages are sent to'), findsNothing);
  });
}
