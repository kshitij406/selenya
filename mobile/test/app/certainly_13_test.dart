// New users have to be certainly 13. A phone that is already set up with a
// difference of 13 keeps working and keeps its records as they are.
import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:drift/drift.dart' show driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/relay.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/legacy_data.dart';
import 'package:selenya/ui/design/wheel.dart';
import 'package:webcrypto/webcrypto.dart';

import '../screens/every_screen.dart';
import '../support/app.dart';
import '../support/memory_vault.dart';

const _tooYoung =
    'Selenya is for people aged 13 or older. It goes by your birth year, so '
    'you can start in the year after you turn 13.';
const _privacy13 = {'ageBand': '13-15', 'minimumAgeConfirmed': true};
final _set13 = {...onboarded, SK.birthYear: '2013'};

String _shown(TestApp app) =>
    app.tester.getSemantics(find.bySemanticsLabel('Year of birth')).value;

Future<T> _io<T>(TestApp app, Future<T> Function() work) async =>
    (await app.tester.runAsync(work)) as T;

Future<JsonMap> _profile(TestApp app) async =>
    (await _io(app, app.store.healthProfile)).json;

Future<void> _type(TestApp app, String text) async {
  await app.tap(find.text('Type the year'));
  await app.tester.enterText(find.byType(TextField), text);
  await app.settle();
  await app.tap(find.text('OK'));
}

void _onSummary(TestApp app) {
  final router = app.container.read(routerProvider);
  expect(router.routerDelegate.currentConfiguration.uri.path, Routes.today);
  expect(find.text('Welcome to Selenya'), findsNothing);
}

Future<void> _setUp13(TestApp app) async {
  await app.seed(settings: _set13, logs: periodLogs);
  await app.tester.runAsync(
    () => app.store.putHealthProfile({'privacy': _privacy13}),
  );
}

Future<void> _yearPage(TestApp app) async {
  await app.start();
  await app.open(Routes.details);
  await app.tap(find.text('Year of birth'));
}

void main() {
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;

  for (final born in [2014, 2013, 2012]) {
    for (final way in ['wheel', 'typing']) {
      testApp('a new user born $born, by $way', (app) async {
        await app.start();
        for (final text in [
          'Store my selected health information locally',
          'Get started',
          'Understand my cycle',
          'Continue',
        ]) {
          await app.tap(find.text(text).last);
        }
        way == 'wheel'
            ? await chooseYear(app, born)
            : await _type(app, '$born');
        final allowed = born == 2012;
        if (!allowed) {
          expect(find.text(_tooYoung), findsOneWidget);
          if (way == 'typing') await app.tap(find.text('Cancel'));
        }
        await app.tap(find.text('Continue').last);
        expect(
          find.text('Are you using contraception now?'),
          allowed ? findsOneWidget : findsNothing,
        );
      });
    }
  }

  testApp('born 2013 and set up: nothing changes on opening or editing', (
    app,
  ) async {
    await _setUp13(app);
    final before = await _io(app, app.store.everything);
    await app.start();
    _onSummary(app);
    final after = await _io(app, app.store.everything);
    for (final kind in [RecordKind.dailyLogs, RecordKind.healthProfiles]) {
      expect(after[kind], before[kind], reason: kind.name);
    }
    await app.open(Routes.details);
    expect(find.text('2013'), findsOneWidget);
    await app.tap(find.text('Name'));
    await app.tester.enterText(find.byType(TextField), 'Sam');
    await app.tap(find.text('Save'));
    final profile = await _profile(app);
    expect(profile['displayName'], 'Sam');
    expect(profile['birthYear'], 2013);
    expect(
      profile['privacy'],
      before[RecordKind.healthProfiles]![0]['privacy'],
    );
  });

  testApp('born 2013 and set up: the year page keeps the year', (app) async {
    await _setUp13(app);
    final before = await _profile(app);
    expect(before['privacy'], containsPair('minimumAgeConfirmed', true));
    await _yearPage(app);
    Future<void> unchanged() async {
      expect(await _profile(app), before);
      expect(await _io(app, () => app.store.setting(SK.birthYear)), '2013');
    }

    expect(_shown(app), '2013');
    await app.tap(find.text('Save'));
    await unchanged();

    await app.tap(find.text('Year of birth'));
    await _type(app, '2013');
    expect(find.byType(AlertDialog), findsNothing);
    expect(_shown(app), '2013');
    await app.tap(find.text('Save'));
    await unchanged();

    await app.tap(find.text('Year of birth'));
    await _type(app, '2014');
    expect(find.text(_tooYoung), findsOneWidget);
    await app.tap(find.text('Cancel'));
    await _type(app, '2012');
    await app.tap(find.text('Save'));
    expect((await _profile(app))['birthYear'], 2012);
    expect(await _io(app, () => app.store.setting(SK.birthYear)), '2012');
  });

  testApp('set up without a year: 2013 cannot be chosen', (app) async {
    await app.seed(
      settings: {...onboarded}..remove(SK.birthYear),
      logs: periodLogs,
    );
    await _yearPage(app);
    expect(app.tester.widget<NumberWheel>(find.byType(NumberWheel)).last, 2012);
    await chooseYear(app, 2013);
    expect(_shown(app), isNot('2013'));
    await _type(app, '2013');
    expect(find.text(_tooYoung), findsOneWidget);
    await app.tap(find.text('Cancel'));
    expect(_shown(app), isNot('2013'));
  });

  testApp('update from the old app with a birth year of 2013', (app) async {
    final fixture = jsonDecode(
      File('test/fixtures/legacyDatabase.json').readAsStringSync(),
    ) as JsonMap;
    final secrets = (fixture['secrets']! as Map).cast<String, String?>();
    for (final MapEntry(:key, :value) in secrets.entries) {
      if (value != null) app.vault.secrets[key] = value;
    }
    final raw = fixture['raw']! as Map;
    final tables = (raw['tables'] as Map).map(
      (table, rows) => MapEntry('$table', (rows as List).cast<JsonMap>()),
    );
    // The lock is left out, so that the app opens straight away.
    tables['settings']!.removeWhere(
      (row) => [SK.pinHash, SK.pinSalt, SK.biometricLock].contains(row['key']),
    );
    late JsonMap expected;
    // The rows are sealed: open the two that hold the year and seal them again.
    await app.tester.runAsync(() async {
      final key = await AesGcmSecretKey.importRawKey(
        base64.decode(secrets['db-encryption-key']!),
      );
      Future<JsonMap> change(JsonMap row, void Function(JsonMap) edit) async {
        final plain = jsonDecode(
          utf8.decode(
            await key.decryptBytes(
              base64.decode(row['data']! as String),
              base64.decode(row['iv']! as String),
            ),
          ),
        ) as JsonMap;
        edit(plain);
        final iv = Uint8List(12);
        fillRandomBytes(iv);
        final data = await key.encryptBytes(utf8.encode(jsonEncode(plain)), iv);
        row['iv'] = base64.encode(iv);
        row['data'] = base64.encode(data);
        return plain;
      }

      await change(
        tables['settings']!.firstWhere((row) => row['key'] == SK.birthYear),
        (setting) => setting['value'] = '2013',
      );
      expected = await change(tables['healthProfiles']!.single, (profile) {
        profile['birthYear'] = 2013;
        (profile['privacy'] as Map).addAll(_privacy13);
      });
    });
    app.legacy.database = LegacyDatabase(
      version: raw['version'] as int,
      counts: tables.map((table, rows) => MapEntry(table, rows.length)),
      tables: tables,
    );
    await app.start();
    for (var i = 0; i < 20; i++) {
      await app.settle();
    }
    _onSummary(app);
    expect(await _profile(app), {'id': 'primary', ...expected});
    expect(
      await _io(app, app.store.dailyLogs),
      hasLength(tables['dailyLogs']!.length),
    );
    expect(await _io(app, () => app.store.setting(SK.birthYear)), '2013');
  });

  for (final born in ['1994', '2013']) {
    for (final way in ['plain file', 'encrypted file', 'cloud backup']) {
      testApp('born $born, import by $way that says 2013', (app) async {
        await app.seed(
          settings: {...onboarded, SK.birthYear: born},
          logs: periodLogs,
        );
        await app.tester.runAsync(() async {
          final source = HealthStore(
            AppDatabase(NativeDatabase.memory()),
            MemoryVault(),
          );
          await source.setSetting(SK.onboarded, '1');
          await source.setSetting(SK.birthYear, '2013');
          await source.putHealthProfile({
            'birthYear': 2013,
            'privacy': _privacy13,
          });
          await source.putDailyLog(
            DailyLog({'date': '2026-07-10', 'flow': 'light'}),
          );
          const code = 'ABCD-EFGH-JKMN-PQRS-TVWX-YZ23';
          if (way == 'plain file') {
            await applyImport(
              app.store,
              parseExportFile(await exportFile(source)),
            );
          } else {
            final sealed = await encryptedExportFile(source, code);
            if (way == 'encrypted file') {
              await decryptImport(app.store, parseExportFile(sealed), code);
            } else {
              await RelayClient(
                MockClient(
                  (_) async => http.Response.bytes(utf8.encode(sealed), 200),
                ),
              ).restoreBackup(app.store, 'https://relay.example', code);
            }
          }
          await source.close();
        });
        await app.start();
        _onSummary(app);
        final dates = [
          for (final log in await _io(app, app.store.dailyLogs)) log.date,
        ];
        expect(dates, contains('2026-07-10'));
        expect(dates, hasLength(periodLogs.length + 1));
        final profile = await _profile(app);
        expect(profile['birthYear'], 2013);
        expect(profile['privacy'], containsPair('minimumAgeConfirmed', true));
        expect(await _io(app, () => app.store.setting(SK.birthYear)), '2013');
      });
    }
  }
}
