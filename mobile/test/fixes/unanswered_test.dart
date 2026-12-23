// People who updated from the original app and never answered the question
// about contraception. Owner's decision of 23 December 2026.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/legacy_data.dart';
import 'package:selenya/ui/screens/summary.dart';

import '../support/app.dart';
import 'support.dart';

/// What the original app saved, with [starts] as periods and the question left
/// open. The first release had no profile at all.
LegacyDatabase _oldData({bool firstRelease = false}) {
  final saved = jsonDecode(
    File('test/fixtures/legacyDatabase.json').readAsStringSync(),
  ) as JsonMap;
  final records = (saved['records']! as Map).cast<String, List<Object?>>();
  final profile = (records['healthProfiles']!.single! as Map)
      .cast<String, Object?>();
  final tables = <String, List<JsonMap>>{
    'dailyLogs': [
      for (final log in periods(['2026-05-06', '2026-06-03', '2026-07-01']))
        log.json,
    ],
    'settings': [
      {'key': SK.onboarded, 'value': '1'},
      {'key': SK.goal, 'value': 'cycle'},
    ],
    'contentBookmarks': const [],
    'cycles': const [],
    if (!firstRelease) ...{
      'healthProfiles': [
        {
          ...profile,
          'goals': ['cycle'],
          'primaryGoal': 'cycle',
          'conditions': <String>[],
          'reproductive': {'contraception': 'unknown'},
        },
      ],
      'contraceptionRegimens': const [],
    },
  };
  return LegacyDatabase(
    version: firstRelease ? 10 : 30,
    counts: tables.map((table, rows) => MapEntry(table, rows.length)),
    tables: tables,
  );
}

void main() {
  for (final firstRelease in [false, true]) {
    group('after an update (first release: $firstRelease)', () {
      Future<void> open(TestApp app) async {
        app.legacy.database = _oldData(firstRelease: firstRelease);
        await app.start();
        await app.settle();
        // The notice about the new app comes first.
        if (find.text('Got it').evaluate().isNotEmpty) {
          await app.tap(find.text('Got it'));
          await app.settle();
        }
      }

      testApp('the period is estimated and fertile days are not', (app) async {
        await open(app);
        final forecast = app.container.read(summaryProvider)!.model.forecast;
        expect(forecast.prediction.nextPeriodStart, isNotNull);
        expect(forecast.prediction.fertileWindow, isNull);
        expect(forecast.pause!.code, 'method-unanswered');
        expect(find.text(_question), findsOneWidget);
        expect(find.text('Contraception not answered'), findsOneWidget);
        expect(
          find.textContaining('may be wrong with hormonal contraception'),
          findsOneWidget,
        );
      });

      testApp('the question can be answered', (app) async {
        await open(app);
        await app.tap(find.text('Answer'));
        await app.tap(find.text('None'));
        await app.settle();
        expect(find.text(_question), findsNothing);
        final forecast = app.container.read(summaryProvider)!.model.forecast;
        expect(forecast.prediction.fertileWindow, isNotNull);
      });

      testApp('or closed, and then it stays closed', (app) async {
        await open(app);
        await app.tap(find.text('Close this question'));
        await app.settle();
        expect(find.text(_question), findsNothing);
        final forecast = app.container.read(summaryProvider)!.model.forecast;
        expect(forecast.prediction.nextPeriodStart, isNotNull);
        expect(forecast.prediction.fertileWindow, isNull);
        final closed = await app.tester.runAsync(
          () => app.store.setting(SK.contraceptionQuestionClosed),
        );
        expect(closed, '1');
      });
    });
  }

  testApp('someone who does not want to say is not asked again', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        for (final log in periods(['2026-06-03', '2026-07-01'])) log.json,
      ],
    );
    await app.tester.runAsync(
      () => app.store.putHealthProfile({
        'reproductive': {'contraception': 'prefer-not-to-say'},
      }),
    );
    await app.start();
    expect(find.text(_question), findsNothing);
    expect(find.text('You chose not to say'), findsOneWidget);
    await app.open('/contraception');
    expect(find.text('Choose a method'), findsOneWidget);
  });
}

const _question = 'Do you use contraception?';
