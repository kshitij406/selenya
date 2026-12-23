import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';

import '../support/app.dart';
import '../support/contrast.dart';

const _testKey = 'sk-ant-api-test';

/// Answers every request and keeps what was sent.
List<http.Request> _answer(TestApp app, String text, [int status = 200]) {
  final sent = <http.Request>[];
  app.client = MockClient((request) async {
    if (request.url.host != 'api.anthropic.com') return http.Response('', 404);
    sent.add(request);
    return http.Response(
      jsonEncode({
        'content': [
          {'type': 'text', 'text': text},
        ],
      }),
      status,
    );
  });
  return sent;
}

Future<void> _message(TestApp app, String text) async {
  await app.tester.enterText(find.byType(TextField), text);
  await app.tester.pump();
  await app.tap(find.bySemanticsLabel('Send message'));
}

/// The setup page, from the first page of the assistant.
Future<void> _setUp(TestApp app) => app.tap(find.text('Set up the assistant'));

Future<void> _back(TestApp app) => app.tap(find.bySemanticsLabel('Back'));

Future<Map<String, String>> _settings(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))!;

void main() {
  testApp('without a key it opens on setup and saves the key in the vault', (
    app,
  ) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    await _setUp(app);
    expect(find.text('Choose where answers come from'), findsOneWidget);

    await app.tap(find.text('Save connection'));
    expect(find.textContaining('Add an Anthropic API key'), findsOneWidget);

    await app.tester.enterText(find.byType(TextField), 'nonsense');
    await app.tap(find.text('Save connection'));
    expect(find.textContaining('start with sk-ant-'), findsOneWidget);

    await app.tester.enterText(find.byType(TextField), _testKey);
    await app.tap(find.text('Save connection'));
    expect(find.text('What would you like to understand?'), findsOneWidget);
    expect(find.text('AI connection settings saved.'), findsOneWidget);
    expect(await app.vault.read(SecureSecretKeys.anthropicApiKey), _testKey);

    final settings = await _settings(app);
    expect(settings[SK.aiProvider], 'anthropic');
    expect(settings.values.join(), isNot(contains(_testKey)));
    final export = await app.tester.runAsync(() => exportFile(app.store));
    expect(export, isNot(contains(_testKey)));
  });

  testApp('nothing is shared until a category is chosen', (app) async {
    final sent = _answer(app, 'A general answer.');
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _testKey);
    await app.seed(
      settings: onboarded,
      logs: [
        ...periodLogs,
        {'date': '2026-07-10', 'note': 'private words'},
      ],
    );
    await app.start();
    await app.open(Routes.assistant);
    expect(find.text('Nothing shared'), findsOneWidget);

    await app.tap(find.text('What can change cycle length?'));
    expect(find.text('A general answer.'), findsOneWidget);
    var system = (jsonDecode(sent.last.body) as JsonMap)['system']! as String;
    expect(system, contains('has not shared tracker data'));
    expect(sent.last.body, isNot(contains('2026-07-01')));

    await app.tap(find.text('What to share'));
    await app.tap(find.text('Cycle summary'));
    expect(find.text('1 category selected'), findsOneWidget);
    await _back(app);
    await _message(app, 'And mine?');
    system = (jsonDecode(sent.last.body) as JsonMap)['system']! as String;
    expect(system, contains('"sharedCategories":["cycle"]'));
    expect(system, contains('2026-07-01'));
    expect(sent.last.body, isNot(contains('private words')));
    expect(jsonDecode((await _settings(app))[SK.aiConsent]!), {
      'cycle': true,
      'symptoms': false,
      'fertility': false,
      'notes': false,
    });
  });

  testApp('urgent symptoms are answered on the device', (app) async {
    final sent = _answer(app, 'unreachable');
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _testKey);
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    await _message(app, 'I have severe chest pain');
    expect(
      find.textContaining('Those symptoms can require urgent'),
      findsOneWidget,
    );
    expect(find.textContaining('no provider request was made'), findsOneWidget);
    expect(sent, isEmpty);
  });

  testApp('an urgent message is not sent along with a later question', (
    app,
  ) async {
    final sent = _answer(app, 'A general answer.');
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _testKey);
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    await _message(app, 'I keep thinking about killing myself');
    expect(find.textContaining('call or text 988'), findsOneWidget);
    expect(sent, isEmpty);
    await _message(app, 'What can change cycle length?');
    expect(sent, hasLength(1));
    expect(sent.single.body, isNot(contains('killing myself')));
    expect(sent.single.body, isNot(contains('988')));
  });

  testApp('a failed request shows a plain error and keeps the question', (
    app,
  ) async {
    _answer(app, 'echoed secret', 401);
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _testKey);
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    await _message(app, 'Why is it late?');
    expect(find.text('Why is it late?'), findsOneWidget);
    expect(
      find.textContaining('Anthropic rejected that credential'),
      findsOneWidget,
    );
    expect(find.textContaining('echoed secret'), findsNothing);
  });

  testApp('a subscription token is explained and not saved', (app) async {
    const token = 'sk-ant-oat01-old';
    await app.vault.write(SecureSecretKeys.anthropicApiKey, token);
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    expect(find.textContaining('Claude subscription token'), findsOneWidget);
    await _setUp(app);
    await app.tap(find.text('Remove saved credential'));
    await app.tester.enterText(find.byType(TextField).first, token);
    await app.tap(find.textContaining('Save').last);
    expect(find.textContaining('Claude subscription token'), findsOneWidget);
    expect(await app.vault.read(SecureSecretKeys.anthropicApiKey), isNull);
  });

  testApp('providers can be switched and a key removed', (app) async {
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _testKey);
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    await app.tap(find.bySemanticsLabel('Open AI settings'));
    expect(find.textContaining('Create a key for Selenya'), findsOneWidget);
    expect(find.textContaining('setup-token'), findsNothing);

    await app.tap(find.text('OpenRouter'));
    expect(find.textContaining('Only free-tier models'), findsOneWidget);
    expect(find.text('Remove saved credential'), findsNothing);
    expect(find.text('DeepSeek Chat v3.1 · free'), findsOneWidget);

    await app.tap(find.text('Anthropic'));
    await app.tap(find.text('Remove saved credential'));
    expect(
      find.textContaining('Anthropic credential removed from this device.'),
      findsOneWidget,
    );
    expect(await app.vault.read(SecureSecretKeys.anthropicApiKey), isNull);
  });

  testApp('a key from an early version moves out of the database', (app) async {
    await app.seed(
      settings: {...onboarded, SK.aiProvider: 'openai', SK.aiKey: 'sk-old'},
    );
    await app.start();
    await app.open(Routes.assistant);
    expect(find.text('What would you like to understand?'), findsOneWidget);
    expect(await app.vault.read(SecureSecretKeys.openAiApiKey), 'sk-old');
    expect((await _settings(app))[SK.aiKey], isNull);
  });

  testApp('the first page says what leaves the phone and sends nothing', (
    app,
  ) async {
    final sent = _answer(app, 'unreachable');
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    expect(find.textContaining('Nothing until you send'), findsOneWidget);
    expect(find.textContaining('OpenRouter passes'), findsOneWidget);
    expect(find.textContaining('not diagnosis or emergency'), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(sent, isEmpty);
  });

  testApp('a request that fails for another reason says so', (app) async {
    app.client = MockClient((_) async => throw http.ClientException('private'));
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _testKey);
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    await _message(app, 'Why is it late?');
    // The client tries once more after half a second.
    await app.tester.pump(const Duration(seconds: 1));
    await app.settle();
    expect(find.textContaining('Could not reach Anthropic'), findsOneWidget);
    expect(find.textContaining('private'), findsNothing);
  });

  testApp('a partner phone can stop sharing but not add to it', (app) async {
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _testKey);
    await app.seed(
      settings: {
        ...onboarded,
        SK.partnerViewerMode: 'true',
        SK.aiConsent: '{"cycle":true}',
      },
    );
    await app.start();
    await app.open(Routes.assistant);
    await app.tap(find.text('What to share'));
    expect(find.textContaining('can only be turned off'), findsOneWidget);
    await app.tap(find.text('Private notes'));
    expect((await _settings(app))[SK.aiConsent], '{"cycle":true}');
    await app.tap(find.text('Cycle summary'));
    expect(find.text('Nothing shared'), findsOneWidget);
    expect((await _settings(app))[SK.aiConsent], contains('"cycle":false'));
  });

  testApp('sharing is also reached from the settings page', (app) async {
    await app.vault.write(SecureSecretKeys.openAiApiKey, 'sk-proj-test');
    await app.seed(settings: {...onboarded, SK.aiProvider: 'openai'});
    await app.start();
    await app.open(Routes.assistant);
    await app.tap(find.bySemanticsLabel('Open AI settings'));
    await app.tap(find.text('What to share'));
    await app.tap(find.text('Private notes'));
    expect(find.text('1 category selected'), findsOneWidget);
    await _back(app);
    await app.tester.enterText(find.byType(TextField).last, 'my-model');
    await app.tap(find.text('Save connection'));
    expect((await _settings(app))[SK.aiModel], 'my-model');
    expect(find.text('Answers come from OpenAI'), findsOneWidget);
    expect(find.text('1 category selected'), findsOneWidget);
  });

  for (final dark in [false, true]) {
    for (final narrow in [false, true]) {
      testApp('readable: dark $dark, narrow large $narrow', (app) async {
        final platform = app.tester.platformDispatcher;
        platform.platformBrightnessTestValue = dark
            ? Brightness.dark
            : Brightness.light;
        addTearDown(platform.clearPlatformBrightnessTestValue);
        _answer(app, 'A general answer about cycle length.', 200);
        await app.seed(settings: onboarded, logs: periodLogs);
        await app.start(textScale: narrow ? 2 : 1);
        if (narrow) app.tester.view.physicalSize = const Size(320, 700);

        void check(String page) {
          expect(app.tester.takeException(), isNull, reason: page);
          expect(unreadableTexts(app.tester), isEmpty, reason: page);
        }

        await app.open(Routes.assistant);
        check('introduction');
        await _setUp(app);
        check('settings');
        await app.tester.enterText(find.byType(TextField), 'nonsense');
        await app.tap(find.text('Save connection'));
        check('settings error');
        await app.tester.enterText(find.byType(TextField), _testKey);
        await app.tap(find.text('Save connection'));
        check('chat');
        await app.tap(find.text('What to share'));
        check('sharing');
        await _back(app);
        await _message(app, 'What can change it?');
        check('answer');
        await _message(app, 'I have severe chest pain');
        check('safety reply');
      });
    }
  }

  testApp('fits at double text size', (app) async {
    await app.vault.write(SecureSecretKeys.anthropicApiKey, _testKey);
    await app.seed(settings: onboarded);
    await app.start(textScale: 2);
    await app.open(Routes.assistant);
    await app.tap(find.text('What to share'));
    expect(app.tester.takeException(), isNull);
    await _back(app);
    await app.tap(find.bySemanticsLabel('Open AI settings'));
    expect(app.tester.takeException(), isNull);
  });
}
