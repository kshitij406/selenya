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
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/legacy_data.dart';
import 'package:selenya/services/secure_vault.dart';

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
    for (var i = 0; i < 20 && !find.text('Enter PIN').tryEvaluate(); i++) {
      await app.settle();
    }
    expect(find.text('Enter PIN'), findsOneWidget);
  });
}
