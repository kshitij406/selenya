// A day keeps when the person last edited it, and a deleted day only comes
// back after a yes. Owner's decision of 23 December 2026.
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/health_import.dart';
import 'package:selenya/domain/log_draft.dart';
import 'package:selenya/domain/setting_keys.dart';

import '../support/app.dart';
import '../support/memory_vault.dart';

const _old = '2026-07-01T08:00:00.000Z';
const _new = '2026-07-02T08:00:00.000Z';

JsonMap _file(List<JsonMap> logs) => {
  'app': 'lunara',
  'v': 1,
  'dailyLogs': logs,
};

void main() {
  late AppDatabase database;
  late HealthStore store;
  setUp(() {
    database = AppDatabase(NativeDatabase.memory());
    store = HealthStore(database, MemoryVault());
  });
  tearDown(() => store.close());

  Future<ImportChoice?> keep(ImportPreview _) async => ImportChoice.keepNewer;
  Future<ImportChoice?> replace(ImportPreview _) async => ImportChoice.useFile;
  Future<Map<String, String?>> flows() async => {
    for (final log in await store.dailyLogs()) log.date: log.flow,
  };

  group('the date of change', () {
    test('is set by an edit, and only when something changed', () async {
      const date = '2026-07-01';
      await store.putDailyLog(DailyLog({'date': date, 'flow': 'heavy'}));
      expect((await store.dailyLog(date))!.updatedAt, isNull);
      // Saved without a change.
      await store.saveEditedDay(DailyLog({'date': date, 'flow': 'heavy'}));
      expect((await store.dailyLog(date))!.updatedAt, isNull);
      await store.saveEditedDay(DailyLog({'date': date, 'flow': 'light'}));
      final first = (await store.dailyLog(date))!.updatedAt!;
      expect(DateTime.parse(first).isUtc, isTrue);
      await Future<void>.delayed(const Duration(milliseconds: 3));
      await store.saveEditedDay((await store.dailyLog(date))!);
      expect((await store.dailyLog(date))!.updatedAt, first);
    });

    test('is not readable in the database', () async {
      await store.saveEditedDay(
        DailyLog({'date': '2026-07-01', 'flow': 'light'}),
      );
      final written = (await store.dailyLog('2026-07-01'))!.updatedAt!;
      for (final row
          in await database.select(database.encryptedRecords).get()) {
        final text = latin1.decode([...row.iv, ...row.data]);
        expect(text, isNot(contains('updatedAt')));
        expect(text, isNot(contains(written)));
      }
    });

    test('is not set by an import from a health app', () async {
      await store.putDailyLog(
        DailyLog({'date': '2026-07-01', 'flow': 'light'}),
      );
      await store.applyHealthSamples([_steps('2026-07-01')], 'apple-health');
      final log = (await store.dailyLog('2026-07-01'))!;
      expect(log.steps, 4000);
      expect(log.updatedAt, isNull);
    });

    test('alone does not keep an emptied day', () {
      final log = DailyLog({
        'date': '2026-07-01',
        'flow': 'light',
        'updatedAt': _old,
      });
      expect(togglePeriodDay(log, log.date), isNull);
    });

    test('goes into a backup and comes back unchanged', () async {
      await store.saveEditedDay(
        DailyLog({'date': '2026-07-01', 'flow': 'light'}),
      );
      final before = (await store.dailyLog('2026-07-01'))!.json;
      final backup = parseExportFile(await exportFile(store));
      final other = HealthStore(
        AppDatabase(NativeDatabase.memory()),
        MemoryVault(),
      );
      addTearDown(other.close);
      await applyImport(other, backup, confirm: keep);
      expect((await other.dailyLog('2026-07-01'))!.json, before);
    });
  });

  test('an import takes the newer day only when both have a date', () async {
    const cases = [
      // here, in the file, what stays
      (_old, _new, 'file'),
      (_new, _old, 'phone'),
      (_old, _old, 'phone'),
      (null, _new, 'phone'),
      (_old, null, 'phone'),
      (null, null, 'phone'),
      (_old, 'soon', 'phone'),
    ];
    JsonMap log(int i, String flow, String? changed) => {
      'date': '2026-07-0${i + 1}',
      'flow': flow,
      'updatedAt': ?changed,
    };
    await store.putAll({
      RecordKind.dailyLogs: [
        for (final (i, item) in cases.indexed) log(i, 'heavy', item.$1),
      ],
    });
    final file = _file([
      for (final (i, item) in cases.indexed) log(i, 'light', item.$2),
    ]);
    expect(await applyImport(store, file, confirm: keep), 1);
    expect(await flows(), {
      for (final (i, item) in cases.indexed)
        '2026-07-0${i + 1}': item.$3 == 'file' ? 'light' : 'heavy',
    });
    expect((await store.dailyLog('2026-07-01'))!.updatedAt, _new);
    // The rest of a day with an unusable date is kept, without the date.
    await applyImport(store, file, confirm: replace);
    final last = (await store.dailyLog('2026-07-07'))!;
    expect((last.flow, last.updatedAt), ('light', null));
  });

  test('an old backup without dates still imports', () async {
    await store.saveEditedDay(
      DailyLog({'date': '2026-07-01', 'flow': 'heavy'}),
    );
    final file = _file([
      {'date': '2026-07-01', 'flow': 'light'},
      {'date': '2026-07-02', 'flow': 'light'},
    ]);
    await applyImport(store, file, confirm: keep);
    expect(await flows(), {'2026-07-01': 'heavy', '2026-07-02': 'light'});
    expect((await store.dailyLog('2026-07-02'))!.updatedAt, isNull);
  });

  test('the same day with another date is not a difference', () async {
    await store.saveEditedDay(
      DailyLog({'date': '2026-07-01', 'flow': 'heavy'}),
    );
    final preview = await previewImport(
      store,
      _file([
        {'date': '2026-07-01', 'flow': 'heavy'},
      ]),
    );
    expect(preview.changed, 0);
  });

  group('a deleted day', () {
    final file = _file([
      {
        'date': '2026-07-01',
        'flow': 'light',
        'updatedAt': '2099-01-01T00:00:00Z',
      },
      {'date': '2026-07-02', 'flow': 'light'},
    ]);
    setUp(() async {
      for (final date in ['2026-07-01', '2026-07-03']) {
        await store.saveEditedDay(DailyLog({'date': date, 'flow': 'heavy'}));
      }
      await store.deleteEditedDay('2026-07-01');
      // Nothing was here, so nothing was deleted.
      await store.deleteEditedDay('2026-07-09');
    });

    for (final answer in [keep, replace]) {
      test('stays deleted without a yes ($answer)', () async {
        expect(await store.deletedDays(), {'2026-07-01'});
        final preview = await previewImport(store, file);
        expect((preview.added, preview.deleted), (1, 1));
        await applyImport(store, file, confirm: answer);
        expect(await flows(), {'2026-07-02': 'light', '2026-07-03': 'heavy'});
        await applyImport(
          store,
          file,
          confirm: answer,
          confirmDeleted: (days) async => days != 1,
        );
        expect((await flows()).keys, isNot(contains('2026-07-01')));
        expect(await store.deletedDays(), {'2026-07-01'});
      });

      test('comes back after a yes, and undo removes it ($answer)', () async {
        await applyImport(
          store,
          file,
          confirm: answer,
          confirmDeleted: (_) async => true,
        );
        expect((await flows())['2026-07-01'], 'light');
        expect(await store.deletedDays(), isEmpty);
        expect(await undoLastImport(store), isTrue);
        expect(await flows(), {'2026-07-03': 'heavy'});
        expect(await store.deletedDays(), {'2026-07-01'});
      });
    }

    test('is also asked about when no day is left here', () async {
      await store.deleteEditedDay('2026-07-03');
      var asked = 0;
      await applyImport(
        store,
        file,
        confirm: (_) => fail('nothing here to keep'),
        confirmDeleted: (_) async {
          asked++;
          return false;
        },
      );
      expect(asked, 1);
      expect(await flows(), {'2026-07-02': 'light'});
    });

    test('cancelling changes nothing', () async {
      await expectLater(
        applyImport(
          store,
          file,
          confirm: keep,
          confirmDeleted: (_) async => null,
        ),
        throwsA(isA<ImportDeclined>()),
      );
      expect(await flows(), {'2026-07-03': 'heavy'});
      expect(await store.importCopies(), isEmpty);
    });

    test('is forgotten once it is logged again', () async {
      await store.saveEditedDay(
        DailyLog({'date': '2026-07-01', 'flow': 'light'}),
      );
      expect(await store.deletedDays(), isEmpty);
    });

    test('is not brought back by a health app', () async {
      final result = await store.applyHealthSamples([
        _steps('2026-07-01'),
        _steps('2026-07-03'),
      ], 'apple-health');
      expect(result.deletedDays, 1);
      expect(result.changedLogs.map((log) => log.date), ['2026-07-03']);
    });

    test('stays on this phone and out of the file', () async {
      expect(await exportFile(store), isNot(contains(SK.deletedDays)));
      await applyImport(store, {
        ..._file(const []),
        'settings': [
          {'key': SK.deletedDays, 'value': '["2026-07-03"]'},
        ],
      });
      expect(await store.deletedDays(), {'2026-07-01'});
    });

    test('a copy saved by the version before can still be undone', () async {
      await applyImport(store, file, confirm: keep);
      final copy = {...(await store.importCopies()).last}
        ..remove(SK.deletedDays);
      await store.putAll({
        RecordKind.importCopies: [copy],
      });
      expect(await undoLastImport(store), isTrue);
      expect(await flows(), {'2026-07-03': 'heavy'});
      expect(await store.deletedDays(), {'2026-07-01'});
    });
  });

  testApp('Log and the period button set the date, and Backup asks', (
    app,
  ) async {
    await app.seed(
      settings: onboarded,
      logs: [
        {'date': '2026-07-15', 'flow': 'light'},
        {'date': '2026-07-10', 'flow': 'light'},
      ],
    );
    app.device.picked = jsonEncode(
      _file([
        {'date': '2026-07-15', 'flow': 'light'},
      ]),
    );
    await app.start();
    await app.tap(find.text('Period logged'));
    await app.settle();
    Future<List<String>> dates() async => (await app.tester.runAsync(
      () async => [for (final log in await app.store.dailyLogs()) log.date],
    ))!;
    expect(await dates(), ['2026-07-10']);
    await app.open('/settings/backup');
    await app.tap(find.text('Import from file'));
    await app.settle();
    await app.tap(find.text('Keep mine'));
    await app.settle();
    expect(find.text('Bring back 1 day?'), findsOneWidget);
    await app.tap(find.text('Keep them deleted'));
    await app.settle();
    expect(await dates(), ['2026-07-10']);
    await app.tap(find.text('Import from file'));
    await app.settle();
    await app.tap(find.text('Keep mine'));
    await app.settle();
    await app.tap(find.text('Bring them back'));
    await app.settle();
    expect(await dates(), ['2026-07-10', '2026-07-15']);
  });
}

HealthSample _steps(String date) => HealthSample({
  'id': 'steps-$date',
  'type': 'steps',
  'startDate': '${date}T10:00:00.000Z',
  'endDate': '${date}T11:00:00.000Z',
  'localDate': date,
  'value': 4000,
});
