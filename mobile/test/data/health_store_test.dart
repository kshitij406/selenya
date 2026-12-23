import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/data/crypto.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/health_import.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';

import '../domain/fixture_support.dart';
import '../support/memory_vault.dart';

/// Ports of encryption.test.ts, vault.test.ts, healthImport.test.ts and the
/// storage cases of schema.test.ts, against a real SQLite database.
void main() {
  late AppDatabase db;
  late MemoryVault vault;
  late HealthStore store;
  setUp(() {
    db = AppDatabase(NativeDatabase.memory());
    vault = MemoryVault();
    store = HealthStore(db, vault);
  });
  tearDown(() => store.close());

  DailyLog log(String date, [JsonMap fields = const {}]) =>
      DailyLog({'date': date, ...fields});

  group('encrypted storage', () {
    test('returns what was saved, unknown fields included', () async {
      final saved = log('2026-02-01', {
        'flow': 'heavy',
        'notes': 'a private note',
        'futureField': {
          'nested': [1, 2.5, null],
        },
      });
      await store.putDailyLog(saved);
      expect((await store.dailyLog('2026-02-01'))!.json, saved.json);
      expect(await store.dailyLog('2026-02-02'), isNull);
    });

    test('writes only ciphertext, for every kind of record', () async {
      const secret = 'zq-private-zq';
      await store.putDailyLog(log('2026-02-02', {'notes': secret}));
      await store.setSetting(SK.pinHash, secret);
      await store.putHealthProfile({'displayName': secret});
      await store.addContraceptionRegimen({
        'method': 'implant',
        'startDate': '2026-01-01',
        'notes': secret,
      });
      await store.addBookmark('cycle-basics');
      final rows = await db.select(db.encryptedRecords).get();
      expect(rows.map((row) => row.kind).toSet(), hasLength(5));
      for (final row in rows) {
        final bytes = latin1.decode([...row.iv, ...row.data]);
        expect(bytes, isNot(contains(secret)));
        expect(bytes, isNot(contains('savedAt')));
        expect(row.iv, hasLength(12));
      }
      expect(rows.map((row) => base64.encode(row.iv)).toSet(), hasLength(5));
    });

    test('keeps a 256-bit key in the vault and reuses it', () async {
      await store.setSetting('goal', 'ttc');
      final key = vault.secrets[SecureSecretKeys.dbEncryptionKey]!;
      expect(base64.decode(key), hasLength(32));
      final reopened = HealthStore(db, vault);
      expect(await reopened.setting('goal'), 'ttc');
      expect(vault.secrets[SecureSecretKeys.dbEncryptionKey], key);
    });

    test('never replaces a missing key while records exist', () async {
      await store.setSetting('goal', 'ttc');
      final key = vault.secrets.remove(SecureSecretKeys.dbEncryptionKey)!;
      final reopened = HealthStore(db, vault);
      await expectLater(
        reopened.setSetting('goal', 'cycle'),
        throwsA(isA<DatabaseKeyMissing>()),
      );
      expect(vault.secrets, isEmpty);
      // The same store recovers once the vault answers again.
      vault.secrets[SecureSecretKeys.dbEncryptionKey] = key;
      expect(await reopened.setting('goal'), 'ttc');
    });

    test('rejects a record moved to another row', () async {
      await store.putDailyLog(log('2026-02-02', {'flow': 'light'}));
      await db.customStatement("UPDATE encrypted_records SET id='2026-02-03'");
      await expectLater(store.dailyLogs(), throwsA(anything));
    });

    test('parallel first writes share one key', () async {
      await Future.wait([
        for (var i = 1; i < 9; i++) store.putDailyLog(log('2026-03-0$i')),
      ]);
      expect(await store.dailyLogs(), hasLength(8));
    });

    test('watching reports later changes', () async {
      final seen = store.watchDailyLogs().map((logs) => logs.length);
      final expectation = expectLater(seen, emitsInOrder([0, 1]));
      await store.dailyLogs();
      await Future<void>.delayed(const Duration(milliseconds: 50));
      await store.putDailyLog(log('2026-03-01'));
      await expectation;
    });

    test('period starts come from stored logs', () async {
      for (final date in ['2026-03-15', '2026-03-02', '2026-03-01']) {
        await store.putDailyLog(log(date, {'flow': 'medium'}));
      }
      expect(periodStartsFromLogs(await store.dailyLogs()), [
        '2026-03-01',
        '2026-03-15',
      ]);
    });
  });

  group('health profile', () {
    test('is derived from old settings without writing', () async {
      await store.setSetting(SK.goal, 'ttc');
      await store.setSetting(SK.cycleLength, '31');
      final profile = await store.healthProfile();
      expect(profile.primaryGoal, 'ttc');
      expect(profile.cycle.typicalCycleLength, 31);
      expect(await db.select(db.encryptedRecords).get(), hasLength(2));
    });
    test('is saved once and keeps edits', () async {
      expect((await store.ensureHealthProfile()).json['id'], 'primary');
      await store.putHealthProfile({'displayName': 'Riley'});
      expect((await store.ensureHealthProfile()).displayName, 'Riley');
      expect((await store.healthProfile()).displayName, 'Riley');
    });
  });

  test('contraception history can be added, edited and deleted', () async {
    final old = await store.addContraceptionRegimen({
      'method': 'injection',
      'startDate': '2024-01-01',
      'notes': 'x',
    });
    final recent = await store.addContraceptionRegimen({
      'method': 'implant',
      'startDate': '2026-01-01',
    });
    expect(old.json['createdAt'], old.json['updatedAt']);
    expect((await store.contraceptionRegimens()).map((r) => r.id), [
      recent.id,
      old.id,
    ]);
    await Future<void>.delayed(const Duration(milliseconds: 5));
    await store.updateContraceptionRegimen(old.id, {
      'endDate': '2025-12-31',
      'notes': null,
    });
    final edited = (await store.contraceptionRegimens()).last;
    expect(edited.endDate, '2025-12-31');
    expect(edited.json, isNot(contains('notes')));
    expect(edited.json['createdAt'], old.json['createdAt']);
    expect(edited.json['updatedAt'], isNot(old.json['updatedAt']));
    await store.updateContraceptionRegimen('gone', {'endDate': '2025-01-01'});
    await store.deleteContraceptionRegimen(old.id);
    expect(await store.contraceptionRegimens(), hasLength(1));
  });

  group('crypto', () {
    final data = loadFixtureCases('transfer').single;
    test('blob ids and PIN hashes match the original', () async {
      for (final item in data['blobIds'] as List) {
        final code = item['code'] as String;
        expect(normalizeRecoveryCode(code), item['normalized']);
        expect(await backupBlobId(code), item['backup']);
        expect(await partnerBlobId(code), item['partner']);
        expect(item['backup'], isNot(item['partner']));
      }
      for (final item in data['pins'] as List) {
        expect(
          await hashPin(item['pin'] as String, item['salt'] as String),
          item['hash'],
        );
      }
    });
    test('round trip, wrong secret and damaged data', () async {
      final envelope = await encryptJson({'a': 'é🌙'}, 'RIGHT');
      expect(envelope['iter'], 600000);
      expect(envelope['kdf'], 'PBKDF2-SHA256');
      expect(await decryptJson(envelope, 'RIGHT'), {'a': 'é🌙'});
      await expectLater(
        decryptJson(envelope, 'WRONG'),
        throwsA(isA<DecryptionFailed>()),
      );
      final bytes = base64.decode(envelope['data']! as String);
      bytes[0] ^= 1;
      await expectLater(
        decryptJson({...envelope, 'data': base64.encode(bytes)}, 'RIGHT'),
        throwsA(isA<DecryptionFailed>()),
      );
      await expectLater(
        decryptJson({...envelope, 'iter': 2000000000}, 'RIGHT'),
        throwsFormatException,
      );
    });
  });

  group('health import', () {
    final data = loadFixtureCases('healthImport').single;
    List<JsonMap> logsOf(Object? value) => [
      for (final item in value! as List) (item as Map).cast<String, Object?>(),
    ];
    Future<void> expectLogs(Object? expected) async => expectJsonMatches([
      for (final item in await store.dailyLogs()) item.json,
    ], expected);

    test('matches the original, including repeats and clearing', () async {
      for (final json in logsOf(data['stored'])) {
        await store.putDailyLog(DailyLog(json));
      }
      for (final step in data['steps'] as List) {
        final result = await store.applyHealthSamples(
          [for (final json in logsOf(step['samples'])) HealthSample(json)],
          'apple-health',
          importedAt: data['at'] as String,
        );
        expectJsonMatches(result.toJson(), step['result']);
        await expectLogs(step['logs']);
      }
      final other = await store.clearHealthImports('health-connect');
      expect(other, (daysChanged: 0, fieldsCleared: 0));
      final cleared = await store.clearHealthImports();
      expect(cleared.daysChanged, data['cleared']['daysChanged']);
      expect(cleared.fieldsCleared, data['cleared']['fieldsCleared']);
      await expectLogs(data['clearedLogs']);
    });

    test('clears only the chosen provider', () async {
      const at = '2026-07-01T00:00:00.000Z';
      await store.putDailyLog(
        log('2026-07-01', {
          'flow': 'medium',
          'bbt': 3670,
          'weightKg': 62,
          'healthImports': {
            'flow': {
              'provider': 'apple-health',
              'sampleIds': ['a'],
              'importedAt': at,
            },
            'bbt': {
              'provider': 'health-connect',
              'sampleIds': ['b'],
              'importedAt': at,
            },
          },
        }),
      );
      await store.clearHealthImports('apple-health');
      final left = (await store.dailyLogs()).single;
      expect((left.flow, left.bbt, left.weightKg), (null, 3670, 62));
      expect(left.healthImports!.keys, ['bbt']);
    });
  });
}
