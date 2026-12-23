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

    testApp('and says how many days it replaces and adds', (app) async {
      await open(app);
      expect(find.text('Replace 1 day?'), findsOneWidget);
      expect(find.textContaining('1 would be added'), findsOneWidget);
      await app.tap(find.text('Cancel'));
      expect(find.text('Nothing was imported.'), findsOneWidget);
      expect(await stored(app), {'2026-07-01': 'mine', '2026-07-02': 'light'});
    });

    testApp('and imports after a yes', (app) async {
      await open(app);
      await app.tap(find.text('Import').last);
      await app.settle();
      expect(await stored(app), hasLength(3));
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
