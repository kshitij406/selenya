import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/assistant_context.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/limits.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/onboarding_model.dart';

import '../support/app.dart';

/// Faults of the original that this app does not repeat.
void main() {
  group('impossible numbers', () {
    test('only new ones are refused', () {
      final old = DailyLog({'date': '2026-07-15', 'bbt': 9900, 'steps': 10});
      expect(newNumberErrors(old, old), isEmpty);
      expect(newNumberErrors(old, old.copyWith({'steps': 20})), isEmpty);
      expect(newNumberErrors(old, old.copyWith({'bbt': 3660})), isEmpty);
      expect(newNumberErrors(old, old.copyWith({'bbt': null})), isEmpty);
      expect(newNumberErrors(old, old.copyWith({'bbt': 9800})).keys, ['bbt']);
    });

    test('in setup', () {
      expect(limitTextError('heightCm', ''), isNull);
      expect(limitTextError('heightCm', '165,5'), isNull);
      expect(limitTextError('heightCm', '.'), isNotNull);
      expect(limitTextError('heightCm', '16.5'), isNotNull);
      final draft = ObDraft()
        ..typicalCycleLength = '0'
        ..weightKg = '999';
      expect(draft.cycleNumbersError, contains('15 to 180'));
      expect(draft.measurementsError, contains('20 to 500'));
    });

    testApp('an old value stays, a new one is refused', (app) async {
      await app.seed(
        settings: onboarded,
        logs: [
          {'date': '2026-07-15', 'bbt': 9900, 'notes': 'old'},
        ],
      );
      await app.start();
      await app.openLog();
      final bbt = find.widgetWithText(TextFormField, '99.00');
      expect(find.textContaining('Please check. BBT'), findsOneWidget);
      // Something else can be changed without touching it.
      await app.tester.enterText(
        find.widgetWithText(TextFormField, 'old'),
        'newer',
      );
      await app.tap(find.text('Save'));
      Future<DailyLog> stored() async =>
          (await app.tester.runAsync(() => app.store.dailyLog('2026-07-15')))!;
      expect((await stored()).json, containsPair('bbt', 9900));
      expect((await stored()).notes, 'newer');

      // Also when the page stays open after saving.
      await app.tester.enterText(bbt, '98.6');
      await app.settle();
      await app.tap(find.text('Save'));
      expect(find.text('Not saved yet'), findsOneWidget);
      expect(find.textContaining('BBT must be from'), findsNWidgets(2));
      expect((await stored()).bbt, 9900);
      await app.tester.enterText(
        find.widgetWithText(TextFormField, '98.6'),
        '36.6',
      );
      await app.settle();
      await app.tap(find.text('Save'));
      expect((await stored()).bbt, 3660);
    });
  });

  test('the assistant gets sex, never a drive level', () {
    Object? shared(JsonMap log) {
      final context = buildApprovedAssistantContext(
        AssistantContextSource(
          logs: [
            DailyLog({'date': '2026-07-10', 'opk': 'negative', ...log}),
          ],
          periodStarts: const [],
          goal: 'ttc',
          today: '2026-07-15',
          prediction: predict(
            const EngineInput(
              periodStarts: [],
              ovulations: [],
              today: '2026-07-15',
            ),
          ),
        ),
        const AssistantConsent(fertility: true),
      );
      final fertility = context['fertilityAndPregnancy']! as Map;
      return ((fertility['recentObservations'] as List).single
          as Map)['intimacy'];
    }

    expect(shared({'sex': 'high-drive'}), isNull);
    expect(shared({'sex': 'protected'}), ['protected']);
    expect(
      shared({
        'sex': 'low-drive',
        'intimacyEvents': ['low-drive', 'unprotected', 'oral'],
      }),
      ['unprotected'],
    );
  });

  test('the setup summary knows the pregnancy date', () {
    final draft = ObDraft()..goal = 'pregnancy';
    expect(draft.forecastSummary, contains('waiting for a date'));
    draft
      ..datingMethod = 'clinician-edd'
      ..datingDate = '2026-12-01';
    expect(draft.forecastSummary, contains('assigned due date'));
    expect((ObDraft()..birthYear = '2010').offersAssistant(2026), isFalse);
    expect((ObDraft()..birthYear = '1990').offersAssistant(2026), isTrue);
  });

  testApp('estimates that are paused are not shown', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.tester.runAsync(
      () => app.store.putHealthProfile({
        'reproductive': {'contraception': 'implant'},
      }),
    );
    await app.start();
    expect(find.text('Hidden'), findsOneWidget);
    expect(find.text('Hormonal contraception'), findsOneWidget);
    expect(find.text('–'), findsNothing);
  });

  testApp('the doctor report follows the contraception history', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.tester.runAsync(() async {
      await app.store.putHealthProfile({
        'reproductive': {'contraception': 'none'},
      });
      await app.store.addContraceptionRegimen({
        'method': 'implant',
        'startDate': '2026-03-02',
      });
    });
    await app.start();
    await app.open(Routes.doctorReport);
    expect(find.text('Implant since Mar 2'), findsOneWidget);
    expect(find.textContaining('comes from the dated history'), findsOneWidget);
    expect(find.textContaining('no start date was recorded'), findsNothing);
  });

  testApp('deleting a contraception entry asks first', (app) async {
    await app.seed(settings: onboarded);
    await app.tester.runAsync(
      () => app.store.addContraceptionRegimen({
        'method': 'implant',
        'startDate': '2026-03-02',
      }),
    );
    await app.start();
    await app.open(Routes.contraception);
    await app.tap(find.text('End or delete'));
    await app.tap(find.text('Delete'));
    expect(find.text('Delete this entry?'), findsOneWidget);
    await app.tap(find.text('Cancel'));
    expect(
      (await app.tester.runAsync(app.store.contraceptionRegimens))!,
      hasLength(1),
    );
    await app.tap(find.text('Delete'));
    await app.tap(find.text('Delete').last);
    expect(
      find.text('No current method or medicine recorded.'),
      findsOneWidget,
    );
  });

  testApp('nothing can be changed in a partner view', (app) async {
    await app.seed(
      settings: {
        ...onboarded,
        SK.goal: 'pregnancy',
        SK.pregnancyLMP: '2026-04-01',
        SK.partnerViewerMode: 'true',
      },
    );
    await app.tester.runAsync(
      () => app.store.addContraceptionRegimen({
        'method': 'implant',
        'startDate': '2026-03-02',
      }),
    );
    await app.start();
    const readOnly = 'can only be read here';
    await app.open(Routes.contraception);
    expect(find.textContaining(readOnly), findsOneWidget);
    for (final button in ['End or delete', 'End', 'Delete', 'Add']) {
      expect(find.text(button), findsNothing);
    }
    expect(find.bySemanticsLabel('Add a method'), findsNothing);
    await app.open(Routes.trackers);
    expect(find.text('Save'), findsNothing);
    app.container.read(routerProvider).go(Routes.calendar);
    await app.settle();
    expect(find.bySemanticsLabel('Log period on this day'), findsNothing);
    expect(find.text('See this day'), findsOneWidget);
    await app.open(Routes.pregnancy);
    await app.tap(find.text('To do'));
    expect(find.textContaining(readOnly), findsWidgets);
  });

  testApp('a PIN keeps pages out of the app switcher', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    expect(app.device.hidden, isFalse);
    await app.open(Routes.privacy);
    expect(find.textContaining('also blocks screenshots'), findsOneWidget);
    await app.tap(find.text('PIN'));
    await app.tap(find.text('Continue'));
    await app.tester.enterText(find.byType(TextField).last, '1234');
    await app.tap(find.text('Set PIN'));
    expect(app.device.hidden, isTrue);
    await app.tap(find.text('PIN'));
    expect(app.device.hidden, isFalse);
  });

  testApp('a new user is not told what changed', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    expect(find.text('Selenya has been rebuilt'), findsNothing);
  });
}
