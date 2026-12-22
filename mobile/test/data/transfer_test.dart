import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:selenya/data/crypto.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/relay.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/secure_vault.dart';

import '../domain/fixture_support.dart';
import '../support/memory_vault.dart';

/// transfer.json holds files written by the unmodified TypeScript app. The
/// other direction is app/scripts/fixtures/dartExports.check.ts, run by
/// tool/check_exports.sh.
void main() {
  final fixture = loadFixtureCases('transfer').single;
  final oldExport = (fixture['plain'] as Map).cast<String, Object?>();
  final passphrase = fixture['passphrase'] as String;

  late MemoryVault vault;
  late HealthStore store;
  setUp(() {
    vault = MemoryVault();
    store = HealthStore(AppDatabase(NativeDatabase.memory()), vault);
  });
  tearDown(() => store.close());

  /// Values this phone already has. An import must leave them alone.
  const local = {
    SK.pinSalt: 'local-salt',
    SK.pinHash: 'local-hash',
    SK.pinFailCount: '2',
    SK.pinLockUntil: '5',
    SK.aiKey: 'local-ai-key',
    SK.recoveryCode: 'LOCAL-RECOVERY',
    SK.partnerShareCode: 'LOCAL-SHARE',
    SK.partnerViewCode: 'LOCAL-VIEW',
    SK.partnerViewerMode: 'false',
    SK.partnerViewerLabel: 'Local label',
    SK.partnerLastSyncedAt: 'local-time',
    SK.backupEndpoint: 'https://local.example',
  };
  Future<void> addLocalSecrets() async {
    for (final MapEntry(:key, :value) in local.entries) {
      await store.setSetting(key, value);
    }
  }

  Future<void> expectOldExportOpened() async {
    expectJsonMatches([
      for (final log in await store.dailyLogs()) log.json,
    ], oldExport['dailyLogs']);
    expect(await store.bookmarks(), oldExport['contentBookmarks']);
    expectJsonMatches(
      {...(await store.healthProfile()).json}..remove('updatedAt'),
      {...oldExport['healthProfile']! as Map}..remove('updatedAt'),
    );
    final settings = await store.settings();
    for (final item in oldExport['settings']! as List) {
      if (deviceOnlySettings.contains(item['key'])) continue;
      expect(settings[item['key']], item['value']);
    }
  }

  group('files from the old app', () {
    test('a plain export opens', () async {
      final file = parseExportFile(
        const JsonEncoder.withIndent('  ').convert(oldExport),
      );
      expect(isEncryptedExport(file), isFalse);
      expect(await applyImport(store, file), 80);
      await expectOldExportOpened();
    });

    test('a passphrase-protected export opens', () async {
      final file = parseExportFile(jsonEncode(fixture['encrypted']));
      expect(isEncryptedExport(file), isTrue);
      await expectLater(
        decryptImport(store, file, 'wrong'),
        throwsA(isA<DecryptionFailed>()),
      );
      expect(await store.dailyLogs(), isEmpty);
      expect(await decryptImport(store, file, passphrase), 80);
      await expectOldExportOpened();
    });

    test('leaked secrets in them are ignored', () async {
      final keys = [
        for (final item in oldExport['settings']! as List) item['key'],
      ];
      expect(
        keys,
        containsAll([
          SK.recoveryCode,
          SK.partnerShareCode,
          SK.partnerViewCode,
          SK.partnerViewerMode,
        ]),
      );
      await applyImport(store, oldExport);
      final fresh = await store.settings();
      expect(fresh.keys.where(deviceOnlySettings.contains), isEmpty);

      await addLocalSecrets();
      await applyImport(store, oldExport);
      final settings = await store.settings();
      for (final MapEntry(:key, :value) in local.entries) {
        expect(settings[key], value, reason: key);
      }
    });
  });

  test('exports hold no secret or partner state', () async {
    await applyImport(store, oldExport);
    await addLocalSecrets();
    for (final key in ['openai-api-key', 'anthropic-api-key']) {
      await vault.write(key, 'vault-$key');
    }
    final plain = await exportFile(store);
    final opened = await decryptJson(
      parseExportFile(await encryptedExportFile(store, passphrase)),
      passphrase,
    );
    for (final text in [plain, jsonEncode(opened)]) {
      for (final MapEntry(:key, :value) in local.entries) {
        expect(text, isNot(contains('"$key"')));
        if (value.length > 5) expect(text, isNot(contains(value)));
      }
      for (final secret in vault.secrets.values) {
        expect(text, isNot(contains(secret)));
      }
    }
    expect((opened! as Map).keys, [...oldExport.keys, 'contraceptionRegimens']);
  });

  test('an export survives a trip through a second phone', () async {
    await applyImport(store, oldExport);
    final other = HealthStore(
      AppDatabase(NativeDatabase.memory()),
      MemoryVault(),
    );
    addTearDown(other.close);
    await applyImport(other, parseExportFile(await exportFile(store)));
    expectJsonMatches(
      [for (final log in await other.dailyLogs()) log.json],
      [for (final log in await store.dailyLogs()) log.json],
    );
  });

  JsonMap payload(JsonMap fields) => {'app': 'lunara', 'v': 1, ...fields};

  group('contraception history', () {
    Future<List<JsonMap>> entries(HealthStore store) async => [
      for (final entry in await store.contraceptionRegimens()) entry.json,
    ];
    Future<JsonMap> addLocal() async => (await store.addContraceptionRegimen({
      'method': 'implant',
      'startDate': '2025-03-04',
      'productName': 'Test product',
      'renewalIntervalDays': 90,
      'nextRenewalDate': '2025-06-02',
      'notes': 'left arm',
    })).json;
    HealthStore secondPhone() {
      final other = HealthStore(
        AppDatabase(NativeDatabase.memory()),
        MemoryVault(),
      );
      addTearDown(other.close);
      return other;
    }

    test('is in plain and passphrase-protected exports', () async {
      final entry = await addLocal();
      final plain = secondPhone();
      await applyImport(plain, parseExportFile(await exportFile(store)));
      expect(await entries(plain), [entry]);
      final protected = secondPhone();
      await decryptImport(
        protected,
        parseExportFile(await encryptedExportFile(store, passphrase)),
        passphrase,
      );
      expect(await entries(protected), [entry]);
    });

    test('is restored from a cloud backup', () async {
      final entry = await addLocal();
      const code = 'ABCD-EFGH-JKMN-PQRS-TVWX-YZ23';
      final backup = await encryptJson(await collectExport(store), code);
      final client = RelayClient(
        MockClient(
          (_) async =>
              http.Response.bytes(utf8.encode(jsonEncode(backup)), 200),
        ),
      );
      final other = secondPhone();
      await client.restoreBackup(other, 'https://relay.example', code);
      expect(await entries(other), [entry]);
    });

    test('stays when an older file or backup has none', () async {
      final entry = await addLocal();
      expect(oldExport.containsKey('contraceptionRegimens'), isFalse);
      await applyImport(store, oldExport);
      expect(await entries(store), [entry]);
      final old = fixture['backup'] as Map;
      final client = RelayClient(
        MockClient(
          (_) async => http.Response.bytes(
            utf8.encode(jsonEncode(old['envelope'])),
            200,
          ),
        ),
      );
      await client.restoreBackup(
        store,
        'https://relay.example',
        old['code'] as String,
      );
      expect(await entries(store), [entry]);
      await applyImport(store, payload({'contraceptionRegimens': []}));
      expect(await entries(store), [entry]);
    });

    test('merges by entry, and skips malformed ones', () async {
      final entry = await addLocal();
      await applyImport(
        store,
        payload({
          'contraceptionRegimens': [
            {...entry, 'endDate': '2026-01-01'},
            {'id': 'b', 'method': 'copper-iud', 'startDate': '2020-01-01'},
            {'id': 'c', 'method': 'copper-iud', 'startDate': 'spring'},
            {'id': 'd', 'method': 5, 'startDate': '2020-01-01'},
            {'id': '', 'method': 'implant', 'startDate': '2020-01-01'},
            {
              'id': 'e',
              'method': 'implant',
              'startDate': '2019-01-01',
              'endDate': 5,
              'renewalIntervalDays': 'often',
              'notes': [],
              'future': 1,
            },
            null,
          ],
        }),
      );
      expect(await entries(store), [
        {...entry, 'endDate': '2026-01-01'},
        {'id': 'b', 'method': 'copper-iud', 'startDate': '2020-01-01'},
        {
          'id': 'e',
          'method': 'implant',
          'startDate': '2019-01-01',
          'future': 1,
        },
      ]);
    });
  });

  group('untrusted files', () {
    test('other files are refused', () async {
      for (final bad in <Object?>[
        null,
        [],
        {'app': 'other', 'v': 1},
        {'app': 'lunara', 'v': 2},
      ]) {
        await expectLater(applyImport(store, bad), throwsFormatException);
      }
      expect(() => parseExportFile('[]'), throwsFormatException);
      expect(() => parseExportFile('nope'), throwsFormatException);
    });

    test('malformed rows are skipped', () async {
      final count = await applyImport(
        store,
        payload({
          'dailyLogs': [
            {'date': '2026-07-26', 'flow': 'medium'},
            {'date': 'not-a-date', 'flow': 'medium'},
            {'date': '2026-07-27', 'flow': 'invented-flow-level'},
            {'date': '2026-07-28', 'bbt': 'hot'},
            {'date': '2026-07-29', 'flow': null},
            {'notFlow': true},
            null,
          ],
          'settings': [
            {'key': 'goal', 'value': 'ttc'},
            {'key': SK.pinHash, 'value': 'never'},
            {'value': 'missing-key'},
          ],
          'contentBookmarks': [
            {'slug': 'cycle-basics', 'savedAt': '2026-07-26T00:00:00.000Z'},
            {'slug': ''},
          ],
        }),
      );
      expect(count, 1);
      expect((await store.dailyLogs()).single.json, {
        'date': '2026-07-26',
        'flow': 'medium',
      });
      expect(await store.settings(), {'goal': 'ttc'});
      expect(await store.bookmarks(), hasLength(1));
    });

    test('a wrong type in an unchecked field does not break the app', () async {
      await applyImport(
        store,
        payload({
          'dailyLogs': [
            {
              'date': '2026-07-26',
              'flow': 'light',
              'opk': 5,
              'sex': [],
              'intimacyEvents': 'x',
              'healthImports': {'flow': 1},
              'safetyCheckIn': {'dizziness': 'yes'},
              'future': 3,
            },
          ],
          'healthProfile': {
            'primaryGoal': 5,
            'goals': 'ttc',
            'birthYear': 'x',
            'cycle': 'bad',
            'reproductive': {'contraception': 9, 'pregnancyDating': 'x'},
            'privacy': {'consentLedger': 'x', 'ageBand': 'adult'},
          },
        }),
      );
      expect((await store.dailyLogs()).single.json, {
        'date': '2026-07-26',
        'flow': 'light',
        'future': 3,
      });
      final profile = await store.healthProfile();
      expect(profile.primaryGoal, 'cycle');
      expect(profile.reproductive.contraception, 'unknown');
      expect(profile.privacy.ageBand, 'adult');
      expect(profile.privacy.consentLedger, isEmpty);
    });

    test('a profile is applied only when the file has one', () async {
      await applyImport(
        store,
        payload({
          'healthProfile': {
            'primaryGoal': 'pregnancy',
            'goals': ['pregnancy'],
          },
        }),
      );
      expect((await store.healthProfile()).primaryGoal, 'pregnancy');
      await applyImport(store, payload({}));
      expect((await store.healthProfile()).primaryGoal, 'pregnancy');
    });
  });

  group('relay', () {
    final backup = fixture['backup'] as Map;
    final code = backup['code'] as String;
    final requests = <String>[];
    setUp(requests.clear);
    RelayClient relay(int status, [Object? body]) => RelayClient(
      MockClient((request) async {
        requests.add('${request.method} ${request.url}');
        return http.Response.bytes(utf8.encode(jsonEncode(body)), status);
      }),
    );

    test('restores a cloud backup the old app cannot restore', () async {
      expect(backup['oldRestoreError'], contains('Could not decrypt'));
      final client = relay(200, backup['envelope']);
      for (final typed in [code, code.toLowerCase().replaceAll('-', ' ')]) {
        expect(
          await client.restoreBackup(store, 'https://relay.example/', typed),
          80,
        );
        expect(requests.last, 'GET ${backup['url']}');
      }
      await expectOldExportOpened();
      expect(await store.setting(SK.recoveryCode), normalizeRecoveryCode(code));
      expect(await store.setting(SK.backupEndpoint), 'https://relay.example/');
      expect(await store.setting(SK.partnerShareCode), isNull);
    });

    test('restores a backup made with a code without dashes', () async {
      final client = relay(200, fixture['normalizedBackup']);
      expect(
        await client.restoreBackup(store, 'https://relay.example', code),
        80,
      );
    });

    test('explains restore problems and changes nothing', () async {
      Future<void> fails(RelayClient client, String typed, String text) =>
          expectLater(
            client.restoreBackup(store, 'https://relay.example', typed),
            throwsA(
              isA<RelayException>().having((e) => e.message, 'message', text),
            ),
          );
      await fails(relay(404), code, 'No backup found for that recovery code.');
      await fails(relay(500), code, 'Restore failed (500)');
      await fails(
        relay(200, backup['envelope']),
        'WRONG',
        'Could not decrypt — is the recovery code correct?',
      );
      await fails(
        RelayClient(MockClient((_) => throw const SocketException('down'))),
        code,
        'Could not reach the backup server. Check your network connection.',
      );
      for (final address in ['not a url', 'http://relay.example']) {
        requests.clear();
        await expectLater(
          relay(200).restoreBackup(store, address, code),
          throwsA(isA<RelayException>()),
        );
        expect(requests, isEmpty);
      }
      expect(await store.settings(), isEmpty);
    });

    // Run by tool/cloud_backup/run.sh with the real Worker and original app.
    final live = Platform.environment['CLOUD_BACKUP'];
    test('real cloud backup', skip: live == null, () async {
      final made = jsonDecode(File(live!).readAsStringSync()) as Map;
      final (relay, code) = (made['relay'] as String, made['code'] as String);
      final plain = (made['plain'] as Map).cast<String, Object?>();
      final web = http.Client();
      addTearDown(web.close);

      Future<Object?> contents() async => {
        ...await collectExport(store),
        'exportedAt': null,
        'settings': await store.settings(),
      };
      await store.putDailyLog(
        DailyLog({'date': '2019-05-05', 'notes': 'already here'}),
      );
      await store.setSetting(SK.goal, 'cycle');
      await store.ensureHealthProfile();
      final before = await contents();
      for (final (address, typed, text) in [
        (relay, 'WRON-GCOD-E234-WRON-GCOD-E234', 'No backup found'),
        (relay, '${code.substring(0, code.length - 1)}?', 'No backup found'),
        ('http://localhost:9', code, 'Could not reach'),
      ]) {
        await expectLater(
          RelayClient(web).restoreBackup(store, address, typed),
          throwsA(
            isA<RelayException>().having(
              (e) => e.message,
              'message',
              startsWith(text),
            ),
          ),
        );
        expect(await contents(), before, reason: text);
      }

      // As someone would type it.
      final typed = code.toLowerCase().replaceAll('-', ' ');
      expect(await RelayClient(web).restoreBackup(store, relay, typed), 80);
      final logs = [for (final log in await store.dailyLogs()) log.json];
      expect(logs.first['notes'], 'already here');
      expectJsonMatches(logs.sublist(1), plain['dailyLogs']);
      expect(await store.bookmarks(), plain['contentBookmarks']);
      expectJsonMatches(
        {...(await store.healthProfile()).json}..remove('updatedAt'),
        {...plain['healthProfile']! as Map}..remove('updatedAt'),
      );
      final settings = await store.settings();
      for (final item in plain['settings']! as List) {
        if (deviceOnlySettings.contains(item['key'])) continue;
        expect(settings[item['key']], item['value'], reason: item['key']);
      }

      // Deleting everything removes the copy on the server as well.
      expect(await eraseAllData(store, RelayClient(web)), isEmpty);
      await expectLater(
        RelayClient(web).restoreBackup(store, relay, code),
        throwsA(isA<RelayException>()),
      );
    });

    group('delete all data', () {
      setUp(() async {
        await store.putDailyLog(DailyLog({'date': '2026-01-01'}));
        await vault.write(SecureSecretKeys.openAiApiKey, 'sk');
      });
      Future<void> addCodes() async {
        await store.setSetting(SK.backupEndpoint, 'https://relay.example/');
        await store.setSetting(SK.recoveryCode, code);
        await store.setSetting(SK.partnerShareCode, 'SHAR-ECOD');
        await store.setSetting(SK.partnerViewCode, 'SOMEONE-ELSES');
      }

      Future<void> expectErased() async {
        expect(vault.secrets, isEmpty);
        expect(await store.dailyLogs(), isEmpty);
        expect(await store.settings(), isEmpty);
        await store.setSetting('goal', 'cycle'); // starts again with a new key
        expect(await store.setting('goal'), 'cycle');
      }

      test('removes the user\'s remote copies, then local data', () async {
        await addCodes();
        expect(await eraseAllData(store, relay(200)), isEmpty);
        expect(requests, [
          'DELETE https://relay.example/v1/blob/${await backupBlobId(code)}',
          'DELETE https://relay.example/v1/blob/'
              '${await partnerBlobId('SHAR-ECOD')}',
        ]);
        await expectErased();
      });

      test('reports a failed remote delete and still erases', () async {
        await addCodes();
        expect(await eraseAllData(store, relay(500)), RemoteCopy.values);
        await expectErased();
      });

      test('works offline and reports what may remain', () async {
        await addCodes();
        await store.removeSetting(SK.partnerShareCode);
        final offline = RelayClient(
          MockClient((_) => throw const SocketException('down')),
        );
        expect(await eraseAllData(store, offline), [RemoteCopy.backup]);
        await expectErased();
      });

      test('gives up on a relay that never answers', () async {
        await addCodes();
        final stuck = RelayClient(
          MockClient(
            (_) => Future.delayed(const Duration(days: 1), () {
              return http.Response('', 200);
            }),
          ),
          timeout: const Duration(milliseconds: 20),
        );
        expect(await eraseAllData(store, stuck), RemoteCopy.values);
        await expectErased();
      });

      test('still erases when the saved address is mistyped', () async {
        for (final address in ['https:/relay.example', 'https:x', 'x', '::']) {
          await store.putDailyLog(DailyLog({'date': '2026-01-01'}));
          await addCodes();
          await store.setSetting(SK.backupEndpoint, address);
          final client = RelayClient(http.Client());
          expect(await eraseAllData(store, client), RemoteCopy.values);
          await expectErased();
          await store.eraseEverything();
        }
      });

      test('a save during it leaves nothing unreadable behind', () async {
        final erasing = store.eraseEverything();
        final saves = [
          for (var day = 10; day < 30; day++)
            store
                .putDailyLog(DailyLog({'date': '2026-01-$day'}))
                .then((_) {}, onError: (_) {}),
        ];
        await erasing;
        await Future.wait(saves);
        await store.dailyLogs(); // throws if a record's key is gone
        await expectLater(store.setSetting('goal', 'cycle'), completes);
      });

      test('the shared copy can be deleted on its own', () async {
        await addCodes();
        await expectLater(
          relay(500).stopSharing(store),
          throwsA(isA<RelayException>()),
        );
        expect(await store.setting(SK.partnerShareCode), 'SHAR-ECOD');
        requests.clear();
        await relay(200).stopSharing(store);
        expect(requests, [
          'DELETE https://relay.example/v1/blob/'
              '${await partnerBlobId('SHAR-ECOD')}',
        ]);
        expect(await store.setting(SK.partnerShareCode), isNull);
        expect(await store.setting(SK.recoveryCode), code);
        expect(await store.dailyLogs(), hasLength(1));
      });

      test('reports a copy whose address is unknown', () async {
        await store.setSetting(SK.recoveryCode, code);
        expect(await eraseAllData(store, relay(200)), [RemoteCopy.backup]);
        expect(requests, isEmpty);
      });

      test('makes no request when nothing was shared', () async {
        expect(await eraseAllData(store, relay(200)), isEmpty);
        expect(requests, isEmpty);
        await expectErased();
      });
    });
  });

  test('writes exports for the old app to open', () async {
    await applyImport(store, oldExport);
    await addLocalSecrets();
    final files = {
      'plain.json': await exportFile(store),
      'encrypted.json': await encryptedExportFile(store, passphrase),
    };
    for (final MapEntry(key: name, value: text) in files.entries) {
      File('test/fixtures/dart_exports/$name').writeAsStringSync('$text\n');
    }
  }, skip: Platform.environment['WRITE_DART_EXPORTS'] != '1');
}
