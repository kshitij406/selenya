import 'dart:convert';
import 'dart:io';

import 'package:collection/collection.dart';
import 'package:drift/drift.dart'
    show
        ApplyInterceptor,
        BatchedStatements,
        QueryExecutor,
        QueryInterceptor,
        driftRuntimeOptions;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/legacy_migration.dart';
import 'package:selenya/data/relay.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/legacy_data.dart';
import 'package:selenya/services/secure_vault.dart';

import 'package:selenya/app/router.dart';

import '../support/app.dart';
import '../support/memory_vault.dart';

/// Fails the next batch of writes, like a full disk.
class _FullDisk extends QueryInterceptor {
  var full = false;
  @override
  Future<void> runBatched(
    QueryExecutor executor,
    BatchedStatements statements,
  ) => full
      ? throw const FileSystemException('full')
      : super.runBatched(executor, statements);
}

/// Replays a database saved by the original app itself. See tool/legacy.
void main() {
  // Each test has its own database in memory; the widget test has a second.
  driftRuntimeOptions.dontWarnAboutMultipleDatabases = true;
  final fixture = jsonDecode(
    File('test/fixtures/legacyDatabase.json').readAsStringSync(),
  ) as JsonMap;
  final truth = (fixture['records']! as Map).map(
    (table, rows) => MapEntry('$table', (rows as List).cast<JsonMap>()),
  );
  final secrets = (fixture['secrets']! as Map).cast<String, String?>();

  LegacyDatabase database([Map<String, List<JsonMap>>? tables]) {
    final raw = fixture['raw']! as Map;
    tables ??= (raw['tables'] as Map).map(
      (table, rows) => MapEntry('$table', [
        for (final row in rows as List) {...row as JsonMap},
      ]),
    );
    return LegacyDatabase(
      version: raw['version'] as int,
      counts: tables.map((table, rows) => MapEntry(table, rows.length)),
      tables: tables,
    );
  }

  late _FullDisk disk;
  late MemoryVault vault;
  late HealthStore store;
  setUp(() {
    disk = _FullDisk();
    vault = MemoryVault();
    for (final MapEntry(:key, :value) in secrets.entries) {
      if (value != null) vault.secrets[key] = value;
    }
    store = HealthStore(
      AppDatabase(NativeDatabase.memory().interceptWith(disk)),
      vault,
    );
  });
  tearDown(() => store.close());

  Future<void> migrate(LegacyDataSource source) =>
      migrateLegacyData(store, vault, source);

  Future<void> expectMoved(Map<String, List<JsonMap>> expected) async {
    final saved = await store.everything();
    for (final kind in RecordKind.values) {
      final rows = expected[kind.name] ?? const [];
      expect(
        saved[kind],
        rows.sortedBy((row) => row[kind.keyField]! as String),
        reason: kind.name,
      );
    }
    expect(await store.legacyOutcome(), 'moved');
  }

  Matcher failsWith(String cause) => throwsA(
    isA<LegacyMigrationFailed>().having((e) => e.cause, 'cause', cause),
  );

  test('moves every record and leaves the secrets alone', () async {
    final before = {...vault.secrets};
    await migrate(FakeLegacyData(database()));
    await expectMoved(truth);
    expect(vault.secrets, before);
    for (final table in truth.keys) {
      expect(truth[table], isNotEmpty, reason: '$table is covered');
    }
  });

  test('keeps checklist ticks and contraception history', () async {
    await migrate(FakeLegacyData(database()));
    final ticks = await store.setting('pregnancyChecklistCompleted');
    expect(jsonDecode(ticks!), ['contact-care', 'history']);
    final regimens = await store.contraceptionRegimens();
    expect(regimens, hasLength(2));
    expect(
      regimens.map((entry) => entry.json),
      unorderedEquals(truth['contraceptionRegimens']!),
    );
  });

  test('keeps the PIN, partner and backup codes', () async {
    await migrate(FakeLegacyData(database()));
    final settings = await store.settings();
    for (final key in [
      SK.pinHash,
      SK.pinSalt,
      SK.pinFailCount,
      SK.biometricLock,
      SK.recoveryCode,
      SK.partnerShareCode,
      SK.partnerViewCode,
      SK.partnerViewerMode,
      SK.partnerViewerLabel,
      SK.partnerLastSyncedAt,
      SK.backupEndpoint,
      SK.aiKey,
    ]) {
      final old = truth['settings']!.firstWhere((row) => row['key'] == key);
      expect(settings[key], old['value'], reason: key);
    }
    // The original saved this one without a value.
    expect(settings.containsKey('noValue'), isFalse);
  });

  test('moves older layouts and records from before encryption', () async {
    final tables = {
      'dailyLogs': <JsonMap>[
        {'date': '2026-07-01', 'flow': 'heavy'},
      ],
      'settings': <JsonMap>[
        {'key': SK.goal, 'value': 'ttc'},
      ],
      'contentBookmarks': <JsonMap>[],
      'cycles': <JsonMap>[
        {'startDate': '2026-07-01'},
      ],
    };
    vault.secrets.clear();
    await migrate(FakeLegacyData(database(tables)));
    await expectMoved(tables);
    expect((await store.ensureHealthProfile()).primaryGoal, 'ttc');
  });

  test('runs once', () async {
    final source = FakeLegacyData(database());
    await migrate(source);
    await store.putDailyLog(DailyLog({'date': '2026-12-01'}));
    await migrate(source);
    expect(source.reads, 1);
    expect(await store.dailyLog('2026-12-01'), isNotNull);
  });

  test('a new phone has nothing to move', () async {
    vault.secrets.clear();
    await migrate(FakeLegacyData());
    expect(await store.legacyOutcome(), 'no-data');
    expect(vault.secrets, isEmpty);
  });

  test('starts over after being killed between saving and checking', () async {
    // Records without the mark that the move finished.
    await store.replaceAll({
      RecordKind.dailyLogs: [
        {'date': '1999-01-01'},
      ],
    });
    await migrate(FakeLegacyData(database()));
    await expectMoved(truth);
  });

  test('a second start cannot replace what was added since', () async {
    await migrate(FakeLegacyData(database()));
    await store.putDailyLog(DailyLog({'date': '2031-01-01'}));
    // It checked whether the move was done before the first one finished.
    expect(await store.replaceAll({}), isFalse);
    expect(await store.dailyLog('2031-01-01'), isNotNull);
  });

  group('a failure changes nothing and can be retried:', () {
    Future<void> check(
      String cause,
      void Function(FakeLegacyData source) breakIt,
      void Function(FakeLegacyData source) repair,
    ) async {
      final source = FakeLegacyData(database());
      breakIt(source);
      await expectLater(migrate(source), failsWith(cause));
      expect(await store.legacyOutcome(), isNull);
      expect(
        (await store.everything()).values.flattened,
        isEmpty,
        reason: 'nothing is half moved',
      );
      repair(source);
      await migrate(source);
      await expectMoved(truth);
    }

    test(
      'the database cannot be read',
      () => check(
        'read open:UnknownError',
        (s) => s.failure = const LegacyReadFailed('open:UnknownError'),
        (s) => s.failure = null,
      ),
    );

    test('the key is missing, and no new one is made', () async {
      final key = vault.secrets.remove(SecureSecretKeys.dbEncryptionKey)!;
      await check('key missing', (_) {}, (_) {
        expect(
          vault.secrets,
          isNot(contains(SecureSecretKeys.dbEncryptionKey)),
        );
        vault.secrets[SecureSecretKeys.dbEncryptionKey] = key;
      });
    });

    test(
      'a row was lost on the way',
      () => check(
        'incomplete read',
        (s) => s.database!.tables['dailyLogs']!.removeLast(),
        (s) => s.database = database(),
      ),
    );

    test(
      'a table is not known',
      () => check(
        'unknown table',
        (s) => s.database = database({
          'surprise': [
            {'id': 1},
          ],
        }),
        (s) => s.database = database(),
      ),
    );

    test('a record is damaged', () async {
      final source = FakeLegacyData(database());
      source.database!.tables['dailyLogs']!.first['data'] = 'AAAA';
      await expectLater(migrate(source), throwsA(isA<LegacyMigrationFailed>()));
      expect((await store.everything()).values.flattened, isEmpty);
    });

    test(
      'the disk is full',
      () => check(
        'FileSystemException',
        (_) => disk.full = true,
        (_) => disk.full = false,
      ),
    );
  });

  group('records that cannot be read', () {
    /// Damages these rows of the old database.
    FakeLegacyData damaged(Map<String, List<int>> rows) {
      final source = FakeLegacyData(database());
      for (final MapEntry(key: table, value: indexes) in rows.entries) {
        for (final index in indexes) {
          source.database!.tables[table]![index]['data'] = 'AAAA';
        }
      }
      return source;
    }

    Future<List<UnreadableRecord>> fail(LegacyDataSource source) async {
      try {
        await migrate(source);
      } on LegacyMigrationFailed catch (error) {
        expect(await store.legacyOutcome(), isNull);
        expect((await store.everything()).values.flattened, isEmpty);
        return error.canLeaveOut;
      }
      throw StateError('it should have failed');
    }

    Future<void> goOn(
      LegacyDataSource source,
      List<UnreadableRecord> records,
    ) => migrateLegacyData(store, vault, source, leaveOut: records);

    String idOf(String table, int index) =>
        truth[table]![index][RecordKind.values.byName(table).keyField]!
            as String;

    test('one: offered the second time, moved, and recovered later', () async {
      final source = damaged({
        'dailyLogs': [0],
      });
      final before = jsonEncode(source.database!.tables);
      final secretsBefore = {...vault.secrets};
      final date = idOf('dailyLogs', 0);
      expect(await fail(source), isEmpty, reason: 'only after a second time');
      final offered = await fail(source);
      expect(offered, [(kind: RecordKind.dailyLogs, id: date)]);
      expect(describeUnreadable(offered), contains('1 daily entry ('));
      expect(describeUnreadable(offered), contains(date.substring(0, 4)));

      await goOn(source, offered);
      expect(await store.legacyOutcome(), 'moved');
      expect(
        await store.dailyLogs(),
        hasLength(truth['dailyLogs']!.length - 1),
      );
      expect(leftBehind(await store.settings()), offered);
      expect(jsonEncode(source.database!.tables), before);
      expect(vault.secrets, secretsBefore);
      expect(await exportFile(store), isNot(contains('legacyUnreadable')));

      // Still damaged: nothing changes.
      expect(await retryLeftBehind(store, vault, source), (
        recovered: 0,
        remaining: 1,
      ));
      expect(leftBehind(await store.settings()), offered);

      // Readable now, after the user has added to that day.
      await store.putDailyLog(DailyLog({'date': date, 'notes': 'newer'}));
      expect(await retryLeftBehind(store, vault, FakeLegacyData(database())), (
        recovered: 1,
        remaining: 0,
      ));
      expect((await store.dailyLog(date))!.json, {
        ...truth['dailyLogs']![0],
        'notes': 'newer',
      });
      expect(leftBehind(await store.settings()), isEmpty);
    });

    test('several of different kinds, some recovered', () async {
      final source = damaged({
        'dailyLogs': [1, 2, 5],
        'contraceptionRegimens': [0],
        'healthProfiles': [0],
      });
      await fail(source);
      final offered = await fail(source);
      expect(offered, hasLength(5));
      expect(
        describeUnreadable(offered),
        allOf(
          startsWith('5 old records could not be read: 3 daily entries ('),
          contains('1 health profile'),
          contains('1 contraception entry'),
        ),
      );
      await goOn(source, offered);
      await store.ensureHealthProfile();
      expect(await store.contraceptionRegimens(), hasLength(1));

      final better = damaged({
        'dailyLogs': [2],
      });
      expect(await retryLeftBehind(store, vault, better), (
        recovered: 4,
        remaining: 1,
      ));
      expect(await store.contraceptionRegimens(), hasLength(2));
      expect(
        (await store.record(RecordKind.healthProfiles, 'primary')),
        truth['healthProfiles']!.single,
      );
      expect(leftBehind(await store.settings()), [
        (kind: RecordKind.dailyLogs, id: idOf('dailyLogs', 2)),
      ]);
    });

    test('a record that breaks later is not left out unasked', () async {
      final one = damaged({
        'dailyLogs': [0],
      });
      await fail(one);
      final offered = await fail(one);
      final two = damaged({
        'dailyLogs': [0, 1],
      });
      await expectLater(
        goOn(two, offered),
        throwsA(isA<LegacyMigrationFailed>()),
      );
      expect(await store.legacyOutcome(), isNull);
    });

    test('half a PIN is not kept, and setup does not start again', () async {
      final keys = [for (final row in truth['settings']!) row['key']];
      final source = damaged({
        'settings': [keys.indexOf(SK.pinSalt), keys.indexOf(SK.onboarded)],
      });
      await fail(source);
      await goOn(source, await fail(source));
      expect(await store.setting(SK.pinHash), isNull);
      expect(await store.setting(SK.onboarded), '1');
      await retryLeftBehind(store, vault, FakeLegacyData(database()));
      final settings = await store.settings();
      for (final key in [SK.pinHash, SK.pinSalt]) {
        final old = truth['settings']!.firstWhere((row) => row['key'] == key);
        expect(settings[key], old['value']);
      }
    });

    test('a wrong key never offers it', () async {
      vault.secrets[SecureSecretKeys.dbEncryptionKey] = base64.encode(
        List.filled(32, 7),
      );
      final source = FakeLegacyData(database());
      for (var i = 0; i < 4; i++) {
        expect(await fail(source), isEmpty);
      }
    });

    test('nor do mostly damaged records or a missing key', () async {
      List<int> all(String table) => [
        for (var i = 0; i < truth[table]!.length; i++) i,
      ];
      final source = damaged({
        'dailyLogs': all('dailyLogs'),
        'settings': all('settings'),
      });
      for (var i = 0; i < 3; i++) {
        expect(await fail(source), isEmpty);
      }
      vault.secrets.remove(SecureSecretKeys.dbEncryptionKey);
      expect(
        await fail(
          damaged({
            'dailyLogs': [0],
          }),
        ),
        isEmpty,
      );
    });

    testApp('the app offers it, opens, and Settings tries again', (app) async {
      app.vault.secrets.addAll(vault.secrets);
      final keys = [for (final row in truth['settings']!) row['key']];
      app.legacy.database = damaged({
        'dailyLogs': [0],
        'settings': [keys.indexOf(SK.pinHash)],
      }).database;
      Future<void> waitFor(Finder finder) async {
        for (var i = 0; i < 30 && !finder.tryEvaluate(); i++) {
          await app.settle();
        }
        expect(finder, findsWidgets);
      }

      await app.start();
      await waitFor(find.text('Try again'));
      expect(find.textContaining('Continue without'), findsNothing);
      await app.tap(find.text('Try again'));
      await waitFor(find.text('Continue without 2 records'));
      expect(find.textContaining('1 daily entry ('), findsOneWidget);
      expect(find.textContaining('lock will be off'), findsOneWidget);
      await app.tap(find.text('Continue without 2 records'));

      await waitFor(find.text('Selenya has been rebuilt'));
      expect(find.textContaining('delete the copy you shared'), findsOneWidget);
      await app.tap(find.text('Got it'));
      expect(find.text('Selenya has been rebuilt'), findsNothing);
      await app.open(Routes.you);
      await waitFor(find.text('2 records could not be read'));
      await app.tap(find.text('2 records could not be read'));
      await waitFor(find.text('Records left behind'));
      app.legacy.database = database();
      await app.tap(find.text('Try to read them again'));
      await waitFor(find.text('Everything was recovered: 2 records.'));
      expect(find.text('Records left behind'), findsNothing);
    });
  });

  test('deleting all data does not bring the old data back', () async {
    final source = FakeLegacyData(database());
    await migrate(source);
    final client = RelayClient(MockClient((_) async => http.Response('', 200)));
    await eraseAllData(store, client);
    await migrate(source);
    expect((await store.everything()).values.flattened, isEmpty);
    expect(source.reads, 1);
  });

  testApp('the app explains a failed move, then shows the data', (app) async {
    app.vault.secrets.addAll(vault.secrets);
    app.legacy
      ..database = database()
      ..failure = const LegacyReadFailed('timeout');
    await app.start();
    expect(find.text('Your data hasn’t moved yet.'), findsOneWidget);
    expect(find.textContaining('Nothing was deleted'), findsOneWidget);
    expect(find.text('LegacyMigrationFailed (read timeout)'), findsOneWidget);
    app.legacy.failure = null;
    await app.tap(find.text('Try again'));
    for (var i = 0; i < 20 && !find.text('Enter your PIN').tryEvaluate(); i++) {
      await app.settle();
    }
    expect(find.text('Enter your PIN'), findsOneWidget);
  });
}
