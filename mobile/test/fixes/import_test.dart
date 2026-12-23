import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/setting_keys.dart';

import '../support/app.dart';
import '../support/memory_vault.dart';

Map<String, Object?> _file(Map<String, Object?> parts) => {
  'app': 'lunara',
  'v': 1,
  ...parts,
};

void main() {
  group('19. an import asks first', () {
    Future<void> open(TestApp app) async {
      await app.seed(
        settings: onboarded,
        logs: [
          {'date': '2026-07-01', 'flow': 'heavy', 'notes': 'mine'},
          {'date': '2026-07-02', 'flow': 'light'},
        ],
      );
      app.device.picked = jsonEncode(
        _file({
          'dailyLogs': [
            {'date': '2026-07-01', 'flow': 'light'},
            {'date': '2026-07-02', 'flow': 'light'},
            {'date': '2026-07-03', 'flow': 'light'},
          ],
        }),
      );
      await app.start();
      await app.open('/settings/backup');
      await app.tap(find.text('Import from file'));
      await app.settle();
    }

    Future<Map<String, Object?>> stored(TestApp app) async =>
        (await app.tester.runAsync(() async {
          final logs = await app.store.dailyLogs();
          return {for (final log in logs) log.date: log.notes ?? log.flow};
        }))!;

    testApp('and says how many days it adds and which differ', (app) async {
      await open(app);
      expect(find.text('Import 3 days?'), findsOneWidget);
      expect(find.textContaining('1 day would be added'), findsOneWidget);
      expect(find.textContaining('1 day differs'), findsOneWidget);
      await app.tap(find.text('Cancel'));
      expect(find.text('Nothing was imported.'), findsOneWidget);
      expect(await stored(app), {'2026-07-01': 'mine', '2026-07-02': 'light'});
      expect(find.text('Undo the last import'), findsNothing);
    });

    testApp('and keeps the days of this phone', (app) async {
      await open(app);
      await app.tap(find.text('Keep mine'));
      await app.settle();
      expect(await stored(app), {
        '2026-07-01': 'mine',
        '2026-07-02': 'light',
        '2026-07-03': 'light',
      });
    });

    testApp('or takes every day of the file, which can be undone', (app) async {
      await open(app);
      await app.tap(find.text('Replace with the file'));
      await app.settle();
      expect((await stored(app))['2026-07-01'], 'light');
      await app.tap(find.text('Undo the last import'));
      await app.tap(find.text('Undo the import'));
      await app.settle();
      expect(await stored(app), {'2026-07-01': 'mine', '2026-07-02': 'light'});
      expect(find.text('Undo the last import'), findsNothing);
    });
  });

  group('19. where both have a date', () {
    late HealthStore store;
    setUp(() {
      store = HealthStore(AppDatabase(NativeDatabase.memory()), MemoryVault());
    });
    tearDown(() => store.close());
    Future<ImportChoice?> keep(ImportPreview _) async => ImportChoice.keepNewer;

    Future<void> seed() => store.putAll({
      RecordKind.dailyLogs: [
        {'date': '2026-07-01', 'flow': 'heavy'},
      ],
      RecordKind.settings: [
        {'key': SK.goal, 'value': 'cycle'},
        {'key': SK.pinHash, 'value': 'secret'},
      ],
      RecordKind.contraceptionRegimens: [
        for (final id in ['older', 'newer', 'undated'])
          {
            'id': id,
            'method': 'barrier',
            'startDate': '2026-01-01',
            if (id != 'undated') 'updatedAt': '2026-05-05T00:00:00.000Z',
          },
      ],
    });
    Map<String, Object?> file(String profileDate) => _file({
      'settings': [
        {'key': SK.goal, 'value': 'ttc'},
        {'key': SK.reminderTime, 'value': '09:00'},
      ],
      'healthProfile': {
        'primaryGoal': 'ttc',
        'goals': ['ttc'],
        'updatedAt': profileDate,
      },
      'contraceptionRegimens': [
        for (final (id, date) in [
          ('older', '2026-04-04T00:00:00.000Z'),
          ('newer', '2026-06-06T00:00:00.000Z'),
          ('undated', '2026-06-06T00:00:00.000Z'),
        ])
          {
            'id': id,
            'method': 'implant',
            'startDate': '2026-01-01',
            'updatedAt': date,
          },
      ],
    });

    test('the newer record stays, and mine without a date', () async {
      await seed();
      await store.putHealthProfile({'primaryGoal': 'cycle'});
      await applyImport(store, file('2020-01-01T00:00:00Z'), confirm: keep);
      final methods = {
        for (final entry in await store.contraceptionRegimens())
          entry.id: entry.method,
      };
      expect(methods, {
        'older': 'barrier',
        'newer': 'implant',
        'undated': 'barrier',
      });
      expect((await store.healthProfile()).primaryGoal, 'cycle');
      expect(await store.setting(SK.goal), 'cycle');
      expect(await store.setting(SK.reminderTime), '09:00');
    });

    test('a newer profile brings the settings that repeat it', () async {
      await seed();
      await store.putHealthProfile({'primaryGoal': 'cycle'});
      await applyImport(store, file('2099-01-01T00:00:00Z'), confirm: keep);
      expect((await store.healthProfile()).primaryGoal, 'ttc');
      expect(await store.setting(SK.goal), 'ttc');
    });

    test('undo brings back every record and keeps the PIN', () async {
      await seed();
      await store.putHealthProfile({'primaryGoal': 'cycle'});
      Map<RecordKind, Object?> without(Map<RecordKind, Object?> all) =>
          {...all}..remove(RecordKind.importCopies);
      final before = without(await store.everything());
      await applyImport(store, file('2099-01-01T00:00:00Z'));
      await store.setSetting(SK.pinHash, 'changed since');
      expect(await undoLastImport(store), isTrue);
      await store.setSetting(SK.pinHash, 'secret');
      expect(without(await store.everything()), before);
      expect(await undoLastImport(store), isFalse);
    });

    test('three copies are kept, and none is exported', () async {
      await seed();
      for (var i = 0; i < 5; i++) {
        await applyImport(store, file('2020-01-01T00:00:00Z'));
        await Future<void>.delayed(const Duration(milliseconds: 3));
      }
      final copies = await store.importCopies();
      expect(copies, hasLength(3));
      expect(jsonEncode(copies), isNot(contains('secret')));
      expect(await exportFile(store), isNot(contains('importCopies')));
    });

    test('a file that cannot be used changes nothing', () async {
      await seed();
      await expectLater(
        applyImport(store, {'app': 'other'}),
        throwsFormatException,
      );
      expect(await store.importCopies(), isEmpty);
    });
  });

  group('20. a damaged file', () {
    late HealthStore store;
    setUp(() {
      store = HealthStore(AppDatabase(NativeDatabase.memory()), MemoryVault());
    });
    tearDown(() => store.close());

    test('cannot store days that do not exist', () async {
      final count = await applyImport(
        store,
        _file({
          'dailyLogs': [
            {'date': '2026-02-31', 'flow': 'light'},
            {'date': '2026-13-45', 'flow': 'light'},
            {'date': '2026-02-28', 'flow': 'light'},
          ],
        }),
      );
      expect(count, 1);
    });

    test('cannot store a pregnancy date that breaks Summary', () async {
      for (final dating in [
        {'method': 'lmp'},
        {'method': 'lmp', 'inputDate': 'soon'},
        {'method': 'guess', 'inputDate': '2026-05-01'},
      ]) {
        await applyImport(
          store,
          _file({
            'healthProfile': {
              'reproductive': {'pregnancyDating': dating},
            },
            'settings': [
              {'key': SK.pregnancyLMP, 'value': 'soon'},
            ],
          }),
        );
        expect(
          (await store.healthProfile()).reproductive.pregnancyDating,
          isNull,
        );
        expect(await store.setting(SK.pregnancyLMP), isNull);
      }
    });
  });

  test('a bad date that is already stored reads as no date', () {
    HealthProfile profile(Object? dating) => HealthProfile({
      'reproductive': {'pregnancyDating': dating},
    });
    for (final dating in [
      {'method': 'lmp'},
      {'method': 'lmp', 'inputDate': 'soon'},
    ]) {
      expect(storedPregnancyDating(profile(dating), const {}), isNull);
    }
    expect(
      storedPregnancyDating(profile(null), {SK.pregnancyLMP: 'soon'}),
      isNull,
    );
    expect(
      storedPregnancyDating(profile(null), {SK.pregnancyLMP: '2026-05-01'}),
      isNotNull,
    );
  });

  test('only days that exist are dates', () {
    for (final text in ['2024-02-29', '2026-12-31']) {
      expect(isCalendarDate(text), isTrue);
    }
    for (final text in ['2026-02-29', '2026-00-10', '2026-1-1', '', 'soon']) {
      expect(isCalendarDate(text), isFalse);
    }
  });
}
