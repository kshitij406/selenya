import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/day_safety.dart';
import 'package:selenya/domain/engine/forecast.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/pregnancy_end.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/pregnancy_end.dart';
import 'package:selenya/ui/screens/summary.dart';

import '../support/app.dart';
import '../support/memory_vault.dart';
import '../support/phone.dart';
import 'support.dart';

final _pregnant = {
  ...onboarded,
  SK.goal: 'pregnancy',
  SK.pregnancyLMP: '2026-04-15',
};

HealthProfile _ended(
  String date, {
  bool paused = true,
  PregnancyEnd kind = PregnancyEnd.loss,
}) => profileFor('cycle', {
  'reproductive': {
    'pregnancyEnd': {'kind': kind.name, 'date': date, 'paused': paused},
  },
});

/// Saving takes many encrypted steps, more than one settle gives time for.
Future<void> until(TestApp app, bool Function() done) async {
  for (var i = 0; i < 20 && !done(); i++) {
    await app.settle();
  }
  await app.settle();
}

void main() {
  test('it is switched off in every build', () {
    expect(pregnancyEndReviewed, isFalse);
  });

  testApp('nothing offers it while it is switched off', (app) async {
    await app.seed(settings: _pregnant);
    await app.start();
    await app.open(Routes.pregnancy);
    expect(find.textContaining('has ended'), findsNothing);
  });

  group('switched on', () {
    late FakePhone phone;

    Future<void> end(TestApp app, PregnancyEnd kind) async {
      phone = FakePhone();
      app
        ..notifications = phone
        ..overrides = [pregnancyEndOnProvider.overrideWithValue(true)];
      var plans = defaultReminderPreferences(
        timeZone: 'UTC',
        startDate: '2026-07-01',
        permission: 'granted',
      );
      for (final id in ['pregnancy', 'lifestyle', 'medication']) {
        plans = updateReminderPlan(plans, id, enabled: true);
      }
      await app.seed(
        settings: {
          ..._pregnant,
          reminderSettingsKey: serializeReminderPreferences(plans),
        },
        logs: periodLogs,
      );
      await app.start();
      await app.settle();
      await app.open(Routes.pregnancy);
      await app.tap(find.text('If the pregnancy has ended'));
      await app.tap(find.text(kind.label));
      await app.tap(find.text('Save'));
      await until(app, () => find.text('Save').evaluate().isEmpty);
    }

    Future<HealthProfile> profile(TestApp app) async =>
        (await app.tester.runAsync(app.store.healthProfile))!;

    for (final kind in PregnancyEnd.values) {
      testApp('${kind.name}: weeks, dates and reminders stop at once', (
        app,
      ) async {
        await end(app, kind);
        expect(app.container.read(summaryProvider)!.ended, kind);
        expect(find.textContaining('week'), findsNothing);
        expect(find.textContaining('days to'), findsNothing);
        expect(
          find.textContaining('sorry'),
          kind == PregnancyEnd.loss ? findsOneWidget : findsNothing,
        );
        expect(find.textContaining('Congrat'), findsNothing);
        final ids = phone.scheduled!.map((item) => item.reminderId).toSet();
        expect(ids, {'settings-medication'});

        // An old notification or link leads to the quiet page too.
        await app.open(Routes.pregnancy);
        expect(find.text('After your pregnancy'), findsOneWidget);
        expect(find.textContaining('trimester'), findsNothing);
        for (final item in supportFor(kind)) {
          expect(find.text(item.name), findsOneWidget);
        }
      });
    }

    testApp('a mistake can be undone completely', (app) async {
      await end(app, PregnancyEnd.notSaid);
      expect((await profile(app)).reproductive.pregnancyDating, isNull);
      await app.open(Routes.pregnancy);
      await app.tap(find.text('This was saved by mistake'));
      await app.tap(find.text('Go back'));
      await until(
        app,
        () => find.textContaining('trimester').evaluate().isNotEmpty,
      );
      final back = await profile(app);
      expect(back.primaryGoal, 'pregnancy');
      expect(endedPregnancy(back), isNull);
      final settings = await app.tester.runAsync(app.store.settings);
      expect(settings![SK.pregnancyLMP], '2026-04-15');
      expect(find.textContaining('trimester'), findsWidgets);
    });

    testApp('predictions wait for the user, dates can be hidden', (app) async {
      await end(app, PregnancyEnd.ended);
      await app.open(Routes.pregnancy);
      expect(find.text('Pregnancy dates'), findsOneWidget);
      await app.tap(find.text('Show the pregnancy dates'));
      expect(find.text('Pregnancy dates'), findsNothing);
      expect(app.container.read(summaryProvider)!.plain, isTrue);
      await app.tap(find.text('Cycle predictions'));
      expect(app.container.read(summaryProvider)!.plain, isFalse);
      expect(
        app.container.read(summaryProvider)!.model.forecast.pause?.code,
        'recent-pregnancy',
      );
    });

    testApp('the doctor summary leaves out averages until asked', (app) async {
      await end(app, PregnancyEnd.loss);
      await app.open(Routes.doctorReport);
      expect(find.text('Bleeding'), findsOneWidget);
      expect(find.text('Pain'), findsOneWidget);
      expect(find.text('Full report'), findsNothing);
      for (final word in ['average', 'Next period', 'regularity', 'phase']) {
        expect(find.textContaining('$word '), findsNothing, reason: word);
      }
      await app.tap(find.text('Earlier averages'));
      expect(find.text('Six-cycle average'), findsOneWidget);
      expect(find.textContaining('Next period'), findsNothing);
    });
  });

  test('the forecast stays off until three periods after turning it on', () {
    Forecast on(HealthProfile profile, List<String> starts) => Forecast(
      today: '2026-07-15',
      logs: periods(starts),
      profile: profile,
      regimens: const [],
    );
    const before = ['2026-01-05', '2026-02-02', '2026-03-02'];
    const after = ['2026-05-10', '2026-06-07', '2026-07-05'];
    final all = [...before, ...after];
    expect(on(_ended('2026-04-20'), all).pause?.code, 'pregnancy-ended');
    final resumed = _ended('2026-04-20', paused: false);
    expect(on(resumed, all).pause, isNull);
    expect(on(resumed, all.take(5).toList()).pause?.code, 'recent-pregnancy');
  });

  group('for one year', () {
    test('the pregnancy safety questions stay, also when tracking is on', () {
      for (final paused in [true, false]) {
        final profile = _ended('2026-01-10', paused: paused);
        String on(String date) => pregnancyStatusOn(date, profile, const []);
        expect(on('2026-01-10'), 'recent');
        expect(on('2027-01-10'), 'recent');
        expect(on('2027-01-11'), 'none');
        expect(on('2025-12-01'), 'confirmed');
      }
    });

    test('a new positive test counts, the old one does not', () {
      final profile = _ended('2026-01-10');
      DailyLog test(String date) =>
          DailyLog({'date': date, 'pregnancyTest': 'positive'});
      expect(
        pregnancyStatusOn('2026-02-01', profile, [test('2025-12-01')]),
        'recent',
      );
      expect(
        pregnancyStatusOn('2026-06-01', profile, [test('2026-05-30')]),
        'possible',
      );
    });

    test('the same signs are as urgent, and never say "pregnant"', () {
      const signs = [
        'pregnancyVaginalBleeding',
        'pregnancyPelvicPain',
        'pregnancyFainting',
        'pregnancyShoulderPain',
        'suddenSeverePelvicPain',
        'chestPain',
        'heavySoakingTwoHoursPlus',
      ];
      for (final first in signs) {
        for (final second in signs) {
          SafetyTriageResult result(String status) => evaluateSafetyTriage(
            buildSafetyTriageInput(
              SafetyCheckIn({first: true, second: true}),
              pregnancyStatus: status,
            ),
          );
          final after = result('recent');
          expect(after.urgency, result('confirmed').urgency);
          for (final reason in after.reasons) {
            final text = '${reason.toJson()}'.toLowerCase();
            expect(text, isNot(contains('are or may be pregnant')));
            expect(text, isNot(contains('possible pregnancy')));
            expect(text, isNot(contains('obstetric')));
          }
        }
      }
    });
  });

  test('a new pregnancy hides the old end', () {
    final profile = mergeHealthProfile(_ended('2026-01-10'), {
      'primaryGoal': 'pregnancy',
    }, '2026-06-01T00:00:00.000Z');
    expect(endedPregnancy(profile), isNull);
    expect(pregnancyStatusOn('2026-06-01', profile, const []), 'confirmed');
  });

  test('it is exported, imported and refused when damaged', () async {
    {
      final store = HealthStore(
        AppDatabase(NativeDatabase.memory()),
        MemoryVault(),
      );
      addTearDown(store.close);
      await store.putHealthProfile(_ended('2026-04-20').json);
      final file = parseExportFile(await exportFile(store));
      await store.putHealthProfile({
        'reproductive': {'pregnancyEnd': null},
      });
      await applyImport(store, file);
      expect(endedPregnancy(await store.healthProfile())!.date, '2026-04-20');

      ((file['healthProfile']! as Map)['reproductive'] as Map)['pregnancyEnd'] =
          {'kind': 'loss', 'date': 'soon'};
      await store.putHealthProfile({
        'reproductive': {'pregnancyEnd': null},
      });
      await applyImport(store, file);
      expect(endedPregnancy(await store.healthProfile()), isNull);
    }
  });
}
