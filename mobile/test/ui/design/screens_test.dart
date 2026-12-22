import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/design/cycle_ring.dart';
import 'package:selenya/ui/design/log_screen.dart';
import 'package:selenya/ui/design/petal.dart';
import 'package:selenya/ui/design/sample_screens.dart';
import 'package:selenya/ui/design/summary_model.dart';
import 'package:selenya/ui/design/tokens.dart';

import '../../support/ui.dart' show usePhone;
import 'support.dart';

SummaryModel _model(SampleCase sample) => SummaryModel(
  today: sampleToday,
  logs: sample.logs,
  profile: createDefaultHealthProfile('2026-12-22T08:00:00.000Z'),
);

String _date(String date) => date;

Future<void> _pump(
  WidgetTester tester,
  Widget screen, {
  Brightness brightness = Brightness.light,
  Size size = const Size(390, 844),
}) async {
  await tester.runAsync(loadDesignFonts);
  usePhone(tester, size: size);
  await tester.pumpWidget(
    MaterialApp(
      theme: designTheme(brightness),
      locale: const Locale('en', 'GB'),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: const [Locale('en', 'GB')],
      home: screen,
    ),
  );
  await tester.pumpAndSettle();
}

/// Opens Log on [log]. The result holds what was saved last.
Future<List<DailyLog>> _pumpLog(
  WidgetTester tester,
  Map<String, Object?> log, {
  Future<void> Function(DailyLog)? onSave,
}) async {
  final saved = <DailyLog>[];
  await _pump(
    tester,
    LogScreen(
      log: DailyLog({'date': sampleToday, ...log}),
      today: sampleToday,
      cycleDay: 12,
      onSave: onSave ?? (log) async => saved.add(log),
      onClose: () {},
    ),
    size: const Size(390, 6000),
  );
  return saved;
}

Future<void> _tap(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await tester.pumpAndSettle();
}

StrengthPetal _petal(WidgetTester tester, String name) =>
    tester.widget(find.byKey(ValueKey(name)));

void main() {
  group('summary model', () {
    test('a regular cycle always gives a range', () {
      final model = _model(SampleCase.reference);
      expect(model.answer(model.todayIndex, _date), (
        top: 'Period in',
        value: '16–20',
        unit: 'days',
        note: DayNote.fertile,
      ));
      expect(model.days.length, 32);
      expect(model.highlights.first.pattern.signal, 'Fatigue');
      expect(model.highlights.first.perDay.length, 29);
    });

    test('no data and a long gap give no days', () {
      for (final sample in [SampleCase.empty, SampleCase.paused]) {
        final model = _model(sample);
        expect(model.days, isEmpty);
        expect(model.periodWindow, isNull);
      }
      expect(_model(SampleCase.empty).lastPeriod, isNull);
      expect(_model(SampleCase.paused).lastPeriod?.start, '2026-08-20');
    });

    test('one cycle shows only the days so far', () {
      final model = _model(SampleCase.oneCycle);
      expect(model.days.length, 12);
      expect(model.slots, 35);
      expect(model.days.where((day) => day.estimate), isEmpty);
      expect(model.answer(11, _date).value, '12');
    });

    test('a late period says how far past the estimate', () {
      final model = _model(SampleCase.late);
      final answer = model.answer(model.todayIndex, _date);
      expect(model.daysLate, greaterThan(0));
      expect(answer.unit, 'past the estimate');
      expect(answer.note, DayNote.none);
    });

    test('a long irregular cycle draws no estimates', () {
      final model = _model(SampleCase.irregular);
      expect(model.days.length, 48);
      expect(model.periodWindow, isNotNull);
      expect(model.days.where((day) => day.estimate), isEmpty);
      expect(model.markOf('2026-12-24').tone, isNull);
      expect(model.answer(47, _date).value, '48');
    });

    test('spotting is discharge and not a period day', () {
      final model = SummaryModel(
        today: sampleToday,
        logs: [
          DailyLog({'date': sampleToday, 'discharge': 'spotting'}),
        ],
        profile: createDefaultHealthProfile('2026-12-22T08:00:00.000Z'),
      );
      expect(model.cycleStart, isNull);
      expect(model.markOf(sampleToday), const DayMark.ordinary());
    });
  });

  group('summary screen', () {
    for (final sample in SampleCase.values) {
      for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 2.0)]) {
        testWidgets('${sample.label} fits $width wide at $scale', (
          tester,
        ) async {
          for (final brightness in Brightness.values) {
            await _pump(
              tester,
              SampleHome(sample, textScale: scale),
              brightness: brightness,
              size: Size(width, 700),
            );
            expect(tester.takeException(), isNull);
            await tester.drag(
              find.byType(SingleChildScrollView).first,
              const Offset(0, -3000),
            );
            await tester.pumpAndSettle();
            expect(tester.takeException(), isNull);
          }
        });
      }
    }

    testWidgets('logging moves the bead to day 1 and undo brings it back', (
      tester,
    ) async {
      await _pump(tester, const SampleHome(SampleCase.reference));
      double bead() =>
          (tester
                  .widgetList<CustomPaint>(find.byType(CustomPaint))
                  .map((paint) => paint.painter)
                  .whereType<RingPainter>()
                  .single)
              .bead
              .value;
      expect(bead(), 11);
      await _tap(tester, find.byType(LiquidButton));
      expect(find.text('logged today'), findsOneWidget);
      expect(bead(), closeTo(0, 0.01));
      await _tap(tester, find.byType(LiquidButton));
      expect(find.text('16–20'), findsOneWidget);
      expect(bead(), closeTo(11, 0.01));
    });

    testWidgets('a day of the week can be chosen', (tester) async {
      await _pump(tester, const SampleHome(SampleCase.reference));
      await _tap(tester, find.text('24'));
      expect(find.text('of your cycle'), findsOneWidget);
      expect(find.text('Thu 24 Dec'), findsOneWidget);
    });

    testWidgets('what Log saves shows on Summary', (tester) async {
      await _pump(tester, const SampleHome(SampleCase.empty));
      await _tap(tester, find.bySemanticsLabel('Log today'));
      await _tap(tester, find.text('Heavy'));
      await _tap(tester, find.text('Save'));
      expect(find.text('Saved'), findsOneWidget);
      await _tap(tester, find.bySemanticsLabel('Close'));
      expect(find.text('Period logged'), findsOneWidget);
    });
  });

  group('log screen', () {
    testWidgets('a symptom goes up, then off', (tester) async {
      final saved = await _pumpLog(tester, {});
      for (final (strength, severity) in [
        (Strength.mild, 'mild'),
        (Strength.medium, 'moderate'),
        (Strength.strong, 'severe'),
      ]) {
        await _tap(tester, find.byKey(const ValueKey('Cramps')));
        expect(_petal(tester, 'Cramps').strength, strength);
        await _tap(tester, find.textContaining(RegExp(r'^Saved?$')));
        expect(saved.last.symptoms, ['Cramps']);
        expect(saved.last.symptomRatings, {
          'Cramps': {'severity': severity},
        });
      }
      await _tap(tester, find.byKey(const ValueKey('Cramps')));
      await _tap(tester, find.text('Save'));
      expect(dailyLogHasEntry(saved.last), isFalse);
    });

    testWidgets('no strength shows as logged and is saved unchanged', (
      tester,
    ) async {
      final log = {
        'symptoms': ['Bloating', 'Cramps'],
        'symptomRatings': {
          'Bloating': {'impairment': 'noticeable'},
        },
      };
      final saved = await _pumpLog(tester, log);
      expect(_petal(tester, 'Bloating').strength, Strength.unrated);
      expect(find.text('Logged'), findsNWidgets(2));
      await _tap(tester, find.text('Save'));
      expect(saved.last.json, {'date': sampleToday, ...log});
      await _tap(tester, find.byKey(const ValueKey('Bloating')));
      await _tap(tester, find.text('Save'));
      expect(saved.last.symptomRatings, {
        'Bloating': {'impairment': 'noticeable', 'severity': 'mild'},
      });
    });

    testWidgets('clots replace the level and show no amount', (tester) async {
      final saved = await _pumpLog(tester, {'flow': 'heavy'});
      final clots = tester.widget<AmountPetal>(
        find.widgetWithText(AmountPetal, 'Clots'),
      );
      expect(clots.level, 0);
      expect(clots.glyph, isNotNull);
      await _tap(tester, find.text('Clots'));
      await _tap(tester, find.text('Save'));
      expect(saved.last.flow, 'clots');
      await _tap(tester, find.text('Clots'));
      await _tap(tester, find.text('Save'));
      expect(saved.last.flow, isNull);
    });

    testWidgets('spotting stays a kind of discharge', (tester) async {
      final saved = await _pumpLog(tester, {'discharge': 'creamy'});
      await _tap(tester, find.text('Spotting'));
      await _tap(tester, find.text('Save'));
      expect(saved.last.json, {'date': sampleToday, 'discharge': 'spotting'});
    });

    testWidgets('fields it does not know are kept', (tester) async {
      final saved = await _pumpLog(tester, {
        'futureField': 7,
        'symptoms': ['Old name'],
      });
      expect(find.text('Old\nname'), findsOneWidget);
      await _tap(tester, find.text('Happy'));
      await _tap(tester, find.text('Save'));
      expect(saved.last.json, {
        'date': sampleToday,
        'futureField': 7,
        'symptoms': ['Old name'],
        'moods': ['Happy'],
      });
    });

    testWidgets('a safety answer shows its message', (tester) async {
      await _pumpLog(tester, {});
      expect(find.textContaining('non-diagnostic safety'), findsNothing);
      await _tap(tester, find.text('Thoughts of self-harm'));
      expect(find.textContaining('non-diagnostic safety'), findsOneWidget);
    });

    testWidgets('search finds a symptom and a test', (tester) async {
      await _pumpLog(tester, {});
      await tester.enterText(find.byType(TextField).first, 'brain');
      await tester.pumpAndSettle();
      expect(find.text('Brain\nfog'), findsOneWidget);
      expect(find.text('Discharge'), findsNothing);
      await tester.enterText(find.byType(TextField).first, 'opk');
      await tester.pumpAndSettle();
      expect(find.text('Ovulation test'), findsOneWidget);
    });

    testWidgets('a failed save says so and can be tried again', (tester) async {
      var fail = true;
      await _pumpLog(
        tester,
        {'flow': 'light'},
        onSave: (_) async {
          if (fail) throw StateError('full');
        },
      );
      await _tap(tester, find.text('Save'));
      expect(find.text('Not saved'), findsOneWidget);
      fail = false;
      await _tap(tester, find.text('Save'));
      expect(find.text('Not saved'), findsNothing);
      expect(find.text('Saved'), findsOneWidget);
    });

    for (final (width, scale) in [(320.0, 1.0), (320.0, 2.0), (390.0, 2.0)]) {
      testWidgets('fits $width wide at $scale', (tester) async {
        await _pump(
          tester,
          SampleHome(SampleCase.reference, textScale: scale),
          size: Size(width, 9000),
        );
        await _tap(tester, find.bySemanticsLabel('Log today'));
        await _tap(tester, find.text('All symptoms'));
        await _tap(tester, find.text('All moods'));
        await _tap(tester, find.text('Routine effect'));
        expect(tester.takeException(), isNull);
      });
    }
  });
}
