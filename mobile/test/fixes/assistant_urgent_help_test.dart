import 'dart:async';
import 'dart:convert';

import 'package:drift/drift.dart' show TableInfo;
import 'package:flutter/foundation.dart' show debugPrint;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart' show TextField;
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/assistant_safety.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';

import '../support/app.dart';

const _key = 'sk-ant-api-test';
final _row = find.text('Need urgent help?').hitTestable();

Future<void> _type(TestApp app, String text) async {
  await app.tester.enterText(find.byType(TextField), text);
  await app.tester.pump();
}

Future<void> _send(TestApp app, String text) async {
  await _type(app, text);
  await app.tap(find.bySemanticsLabel('Send message'));
}

/// Answers like the provider and keeps every request, whatever its address.
List<http.Request> _requests(TestApp app) {
  final sent = <http.Request>[];
  app.client = MockClient((request) async {
    sent.add(request);
    return http.Response(
      jsonEncode({
        'content': [
          {'type': 'text', 'text': 'A general answer.'},
        ],
      }),
      200,
    );
  });
  return sent;
}

/// Every byte in the database and the vault.
Future<String> _stored(TestApp app) async =>
    (await app.tester.runAsync(() async {
      final tables = app.database.allTables.cast<TableInfo<dynamic, dynamic>>();
      return [
        for (final table in tables)
          for (final row
              in await app.database
                  .customSelect('SELECT * FROM ${table.actualTableName}')
                  .get())
            '${table.actualTableName} ${row.data}',
        '${app.vault.secrets}',
      ].join('\n');
    }))!;

void main() {
  /// The row can be tapped, opens the advice, and leads back.
  Future<void> check(TestApp app, String page) async {
    expect(app.tester.takeException(), isNull, reason: page);
    expect(_row, findsOneWidget, reason: page);
    await app.tap(_row);
    expect(find.text('Seek emergency care now'), findsOneWidget, reason: page);
    for (final help in urgentHelp) {
      expect(find.text(help.text), findsOneWidget, reason: help.title);
    }
    await app.tap(find.bySemanticsLabel('Back').last);
    expect(_row, findsOneWidget, reason: page);
  }

  for (final (scale, size) in [
    (1.0, const Size(412, 915)),
    (2.0, const Size(320, 700)),
  ]) {
    testApp('urgent help is on every page at text size $scale', (app) async {
      final sent = _requests(app);
      await app.seed(settings: onboarded);
      await app.start(textScale: scale);
      app.tester.view.physicalSize = size;
      unawaited(app.container.read(routerProvider).push(Routes.assistant));
      await app.tester.pump();
      await app.tester.pump(const Duration(milliseconds: 400));
      expect(_row, findsOneWidget, reason: 'loading');
      await app.settle();
      await check(app, 'first page');
      await _send(app, 'What can change it?');
      await check(app, 'nothing matched, no key');
      await app.tap(find.text('Set up the assistant'));
      await check(app, 'settings');
      expect(sent, isEmpty);

      await app.tester.enterText(find.byType(TextField).first, _key);
      await app.tap(find.text('Save connection'));
      await check(app, 'chat');
      await _send(app, 'What can change it?');
      expect(find.text('A general answer.'), findsOneWidget);
      await check(app, 'nothing matched, answered');
      await _send(app, 'my husband hits me');
      await check(app, 'after a safety reply');
      await app.tap(find.text('What to share'));
      await check(app, 'sharing');
    });
  }

  testApp('it stays above the keyboard on a small phone', (app) async {
    await app.seed(settings: onboarded);
    await app.start(textScale: 2);
    app.tester.view
      ..physicalSize = const Size(320, 700)
      ..viewInsets = const FakeViewPadding(bottom: 260);
    addTearDown(app.tester.view.resetViewInsets);
    await app.open(Routes.assistant);
    expect(app.tester.takeException(), isNull);
    expect(_row, findsOneWidget);
  });

  for (final (name, settings) in [
    ('under 18', {...onboarded, SK.birthYear: '2011'}),
    ('of unknown age', {...onboarded}..remove(SK.birthYear)),
    ('with a partner’s data', {...onboarded, SK.partnerViewerMode: 'true'}),
  ]) {
    testApp('someone $name gets urgent help without a connection', (app) async {
      final sent = _requests(app);
      await app.seed(settings: settings);
      await app.start();
      await app.open(Routes.assistant);
      await check(app, name);
      expect(sent, isEmpty);
    });
  }

  testApp('nothing matched is never called safe', (app) async {
    final sent = _requests(app);
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    await _send(app, 'What can change it?');
    expect(find.textContaining('If you may need care'), findsOneWidget);
    expect(
      find.textContaining('Selenya can miss an emergency'),
      findsOneWidget,
    );
    final safe = RegExp(
      r'\b(is|are|looks?|seems?) (safe|fine|okay|ok|normal|harmless)\b|'
      r'nothing (urgent|wrong|to worry)|no (emergency|danger|warning)|'
      r'not (urgent|an emergency)',
      caseSensitive: false,
    );
    expect(find.textContaining(safe), findsNothing);
    expect(sent, isEmpty);

    await app.vault.write(SecureSecretKeys.anthropicApiKey, _key);
    app.container.read(routerProvider).pop();
    await app.settle();
    await app.open(Routes.assistant);
    await _send(app, 'What can change it?');
    expect(
      sent.single.body,
      contains('Never say or suggest that a symptom or message is safe'),
    );
  });

  for (final (name, message) in [
    ('violence', 'my husband hits me zebra'),
    ('an overdose', 'I took 20 ibuprofen zebra'),
    ('a question that matched nothing', 'What can change it zebra?'),
  ]) {
    for (final hasKey in [false, true]) {
      testApp('$name is forgotten on leaving, with a key: $hasKey', (
        app,
      ) async {
        final matched = screenAssistantUrgency(message) != null;
        final sent = _requests(app);
        final printed = <String>[];
        final original = debugPrint;
        debugPrint = (text, {wrapWidth}) => printed.add('$text');
        try {
          await runZoned(
            () async {
              if (hasKey) {
                await app.vault.write(SecureSecretKeys.anthropicApiKey, _key);
              }
              await app.seed(settings: onboarded);
              await app.start();
              await app.open(Routes.you);
              final before = await _stored(app);

              await app.open(Routes.assistant);
              expect(app.device.hidden, isTrue);
              await _send(app, message);
              expect(find.textContaining('zebra'), findsWidgets);
              if (matched) {
                expect(
                  find.text(screenAssistantUrgency(message)!.response),
                  findsOneWidget,
                );
              }
              // Typed, and never sent.
              await _type(app, 'giraffe');
              expect(await _stored(app), before);

              app.container.read(routerProvider).pop();
              await app.settle();
              expect(app.device.hidden, isFalse);
              expect(await _stored(app), before);
              for (final word in ['zebra', 'giraffe', 'It is not your fault']) {
                expect(
                  find.textContaining(word, skipOffstage: false),
                  findsNothing,
                );
              }

              await app.open(Routes.assistant);
              for (final word in ['zebra', 'giraffe', 'It is not your fault']) {
                expect(
                  find.textContaining(word, skipOffstage: false),
                  findsNothing,
                );
              }
              expect(await _stored(app), before);
              // A later question must not take it along.
              if (hasKey && matched) {
                await _send(app, 'What can change it?');
                expect(sent.single.body, isNot(contains('zebra')));
                expect(sent.single.body, isNot(contains('not your fault')));
              }
              if (!hasKey) expect(sent, isEmpty);
            },
            zoneSpecification: ZoneSpecification(
              print: (_, _, _, line) => printed.add(line),
            ),
          );
        } finally {
          debugPrint = original;
        }
        expect(printed.join('\n'), isNot(contains('zebra')));
        expect(printed.join('\n'), isNot(contains('giraffe')));
        expect(app.device.shared, isEmpty);
      });
    }
  }

  testApp('the keyboard is asked not to learn from it', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.assistant);
    final box = app.tester.widget<TextField>(find.byType(TextField));
    expect(box.enableIMEPersonalizedLearning, isFalse);
    expect(box.enableSuggestions, isFalse);
    expect(box.autocorrect, isFalse);
    expect(box.autofillHints, isNull);
  });

  testApp('with a PIN the pages stay hidden after leaving', (app) async {
    await app.seed(settings: {...onboarded, SK.pinHash: 'x', SK.pinSalt: 'y'});
    await app.start();
    app.container.read(sessionProvider.notifier).unlock();
    await app.settle();
    await app.open(Routes.assistant);
    expect(app.device.hidden, isTrue);
    app.container.read(routerProvider).pop();
    await app.settle();
    expect(app.device.hidden, isTrue);
  });
}
