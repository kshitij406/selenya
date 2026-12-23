import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/design/calendar_screen.dart';
import 'package:selenya/ui/design/cycle_ring.dart';
import 'package:selenya/ui/design/cycles_screen.dart';
import 'package:selenya/ui/design/log_screen.dart';
import 'package:selenya/ui/design/petal.dart';
import 'package:selenya/ui/design/sample_screens.dart';
import 'package:selenya/ui/design/summary_modes.dart';
import 'package:selenya/ui/design/tokens.dart';
import 'package:selenya/ui/design/week_strip.dart';

import 'support.dart';

const _tall = Size(390, 2600);

const _ended = [SampleCase.loss, SampleCase.ended, SampleCase.notSaid];

Finder _dayPetal(String day) => find.descendant(
  of: find.byType(CalendarScreen),
  matching: find.widgetWithText(DayCapsule, day),
);

Future<void> _openTab(
  WidgetTester tester,
  SampleCase sample,
  String tab, {
  Size size = _tall,
}) async {
  await pumpScreen(tester, SampleHome(sample), size: size);
  await tapOn(tester, find.text(tab).last);
}

void main() {
  group('summary versions', () {
    testWidgets('pregnancy shows weeks and no cycle estimates', (tester) async {
      await pumpScreen(
        tester,
        const SampleHome(SampleCase.pregnancy),
        size: _tall,
      );
      final model = SampleCase.pregnancy.model();
      expect(model.days, isEmpty);
      expect(model.periodWindow, isNull);
      expect(model.fertileWindow, isNull);
      expect(find.byType(CycleRing), findsNothing);
      expect(find.byType(WeekBar), findsOneWidget);
      expect(find.text('What to expect at 22 weeks'), findsOneWidget);
      expect(find.textContaining('provisional estimate'), findsOneWidget);
    });

    testWidgets('trying to conceive answers with a fertile range', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const SampleHome(SampleCase.conceive),
        size: _tall,
      );
      expect(find.text('Fertile days'), findsWidgets);
      expect(find.text('Trying to conceive'), findsOneWidget);
      expect(find.text('Understand your fertile window'), findsOneWidget);
    });

    testWidgets('perimenopause has its own card and wider range', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const SampleHome(SampleCase.perimenopause),
        size: _tall,
      );
      final model = SampleCase.perimenopause.model();
      expect(model.model.prediction.uncertaintyDays, greaterThanOrEqualTo(6));
      expect(find.text('Your monthly symptom summary'), findsOneWidget);
      expect(find.text('Understand midlife changes'), findsOneWidget);
    });

    testWidgets('hormonal contraception hides only the fertile days', (
      tester,
    ) async {
      await pumpScreen(
        tester,
        const SampleHome(SampleCase.hormonal),
        size: _tall,
      );
      final model = SampleCase.hormonal.model();
      expect(model.fertileWindow, isNull);
      expect(model.periodWindow, isNotNull);
      expect(model.days.where((day) => day.tone == Tone.fertile), isEmpty);
      expect(find.text('Hidden'), findsOneWidget);
    });

    for (final sample in _ended) {
      testWidgets('${sample.label}: only plain cards', (tester) async {
        await pumpScreen(tester, SampleHome(sample), size: _tall);
        final model = sample.model();
        expect(model.days, isEmpty);
        expect(model.periodWindow, isNull);
        expect(model.fertileWindow, isNull);
        expect(model.cycleDayOf(sampleToday), isNull);
        for (final type in [
          CycleRing,
          WeekStrip,
          DayCapsule,
          FillPetal,
          LiquidButton,
          WeekBar,
        ]) {
          expect(find.byType(type), findsNothing);
        }
        expect(
          find.text(
            'Weekly updates, due dates and predictions are off until you turn them on. Your earlier entries are still saved.',
          ),
          findsOneWidget,
        );
        expect(find.textContaining(RegExp(r'\d+ (days|weeks)')), findsNothing);
        await tapOn(tester, find.text('Feeling unwell or unsafe?'));
        expect(find.text('Any of these right now?'), findsOneWidget);
      });

      testWidgets('${sample.label}: the word loss only if it was chosen', (
        tester,
      ) async {
        await pumpScreen(
          tester,
          SampleHome(sample),
          size: const Size(390, 6000),
        );
        final loss = find.textContaining(
          RegExp(r'\bloss\b', caseSensitive: false),
        );
        expect(
          find.text('We’re sorry for your loss.'),
          sample == SampleCase.loss ? findsOneWidget : findsNothing,
        );
        if (sample == SampleCase.loss) return;
        expect(loss, findsNothing);
        for (final tab in ['Calendar', 'Cycles']) {
          await tapOn(tester, find.text(tab).last);
          expect(loss, findsNothing);
        }
        await tapOn(tester, find.bySemanticsLabel('Log today'));
        expect(loss, findsNothing);
      });

      testWidgets('${sample.label}: Calendar and Cycles are neutral', (
        tester,
      ) async {
        await _openTab(tester, sample, 'Calendar');
        final colours = Palette.of(tester.element(_dayPetal('12')));
        expect(colours.period.fill, isNot(Palette.light.period.fill));
        final day = tester.widget<DayCapsule>(_dayPetal('12')).day;
        expect((day.tone, day.estimate), (Tone.period, false));
        await tapOn(tester, _dayPetal('12'));
        expect(find.text('Period logged'), findsOneWidget);
        expect(find.text('Feeling unwell or unsafe?'), findsOneWidget);
        expect(find.textContaining('stimate'), findsNothing);
        expect(find.text('Expected'), findsNothing);
        await tapOn(tester, find.text('Cycles').last);
        expect(find.text('Past bleeding'), findsOneWidget);
        expect(find.text('Feeling unwell or unsafe?'), findsOneWidget);
        for (final text in [
          'Cycle length',
          'History',
          'What repeats',
          'Cycle report',
          'Graphs',
        ]) {
          expect(find.text(text), findsNothing);
        }
        expect(find.textContaining('average'), findsNothing);
      });

      testWidgets('${sample.label}: Log has simple choices', (tester) async {
        await pumpScreen(
          tester,
          SampleHome(sample),
          size: const Size(390, 6000),
        );
        await tapOn(tester, find.bySemanticsLabel('Log today'));
        for (final type in [
          AmountPetal,
          StrengthPetal,
          FillPetal,
          FaceChoice,
        ]) {
          expect(find.byType(type), findsNothing);
        }
        await tapOn(tester, find.byKey(const ValueKey('Cramps')));
        expect(find.text('Any of these right now?'), findsNothing);
        await tapOn(tester, find.text('Strong'));
        expect(find.text('Any of these right now?'), findsOneWidget);
        await tester.pump(const Duration(seconds: 1));
        await tapOn(tester, find.text('Heavy'));
        await tapOn(tester, find.byKey(const ValueKey('Calm')));
        await tapOn(tester, find.text('Save'));
        await tapOn(tester, find.bySemanticsLabel('Close'));
        await tapOn(tester, find.text('Calendar').last);
        expect(find.text('Period logged'), findsOneWidget);
        expect(find.text('Cramps'), findsOneWidget);
        expect(find.text('Calm'), findsOneWidget);
      });
    }

    test('every plain tone is neutral and readable', () {
      for (final colours in [Palette.light.toPlain(), Palette.dark.toPlain()]) {
        for (final tone in Tone.values) {
          final c = colours.tone(tone);
          for (final colour in [c.fill, c.text, c.tint]) {
            expect(HSVColor.fromColor(colour).saturation, lessThan(0.25));
          }
          double ratio(Color a, Color b) {
            final (x, y) = (a.computeLuminance(), b.computeLuminance());
            return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
          }

          expect(ratio(c.text, colours.card), greaterThan(4.5));
          expect(ratio(c.text, c.tint), greaterThan(4.5));
          expect(ratio(c.onFill, c.fill), greaterThan(4.5));
          expect(ratio(c.fill, colours.card), greaterThan(3));
        }
      }
    });

    testWidgets('a partner reads words, not stored names', (tester) async {
      await pumpScreen(
        tester,
        ReadOnlyLogScreen(
          log: DailyLog(const {
            'date': '2026-07-15',
            'flow': 'heavy',
            'discharge': 'egg-white',
            'opk': 'positive',
            'pregnancyTest': 'faint',
            'bbt': 3655,
          }),
          label: 'Alex’s',
          onClose: () {},
        ),
      );
      for (final words in const [
        'Heavy',
        'Egg white',
        'Positive',
        'Faint line',
        'Temperature',
        '36.55°C',
      ]) {
        expect(find.text(words), findsOneWidget, reason: words);
      }
    });

    testWidgets('a partner can look but not log', (tester) async {
      await pumpScreen(
        tester,
        const SampleHome(SampleCase.partner),
        size: _tall,
      );
      expect(find.textContaining('read-only'), findsOneWidget);
      expect(find.byType(LiquidButton), findsNothing);
      expect(find.bySemanticsLabel('Log today'), findsNothing);
      await tapOn(tester, find.bySemanticsLabel('See today’s log'));
      expect(find.text('Save'), findsNothing);
      expect(find.textContaining('read-only'), findsOneWidget);
      await tapOn(tester, find.bySemanticsLabel('Close'));
      await tapOn(tester, find.text('Calendar').last);
      expect(
        find.bySemanticsLabel(RegExp('period (on|from) this day')),
        findsNothing,
      );
      expect(find.text('See this day'), findsOneWidget);
    });
  });

  group('calendar', () {
    testWidgets('opens on today and shows another day', (tester) async {
      await _openTab(tester, SampleCase.reference, 'Calendar');
      expect(find.text('December'), findsOneWidget);
      expect(find.text('Today, Tue 22 Dec'), findsOneWidget);
      expect(
        find.text('Day 12. May be fertile, estimate only'),
        findsOneWidget,
      );
      await tapOn(tester, _dayPetal('12'));
      expect(find.text('Day 2. Period logged'), findsOneWidget);
    });

    testWidgets('a chosen ordinary day keeps its number readable', (
      tester,
    ) async {
      await _openTab(tester, SampleCase.reference, 'Calendar');
      await tapOn(tester, _dayPetal('17'));
      final box = tester.widget<Container>(
        find
            .descendant(of: _dayPetal('17'), matching: find.byType(Container))
            .first,
      );
      final back = box.decoration! as BoxDecoration;
      expect(back.color, isNull);
      expect(back.boxShadow, isNull);
      expect(box.foregroundDecoration, isNotNull);
    });

    testWidgets('a period can be removed and put back with its flow', (
      tester,
    ) async {
      await _openTab(tester, SampleCase.reference, 'Calendar');
      await tapOn(tester, _dayPetal('12'));
      DayMark mark() => tester.widget<DayCapsule>(_dayPetal('12')).day;
      final before = mark();
      await tapOn(tester, find.bySemanticsLabel('Remove period from this day'));
      expect(mark().tone, isNot(Tone.period));
      await tapOn(tester, find.bySemanticsLabel('Log period on this day'));
      expect(mark(), before);
    });

    testWidgets('steps through months and picks one from the year', (
      tester,
    ) async {
      await _openTab(tester, SampleCase.reference, 'Calendar');
      await tapOn(tester, find.bySemanticsLabel('Next month'));
      expect(find.text('January'), findsOneWidget);
      expect(find.text('2027'), findsOneWidget);
      await tapOn(tester, find.text('January'));
      await tapOn(tester, find.bySemanticsLabel('Previous year'));
      await tapOn(tester, find.text('Nov'));
      expect(find.text('November'), findsOneWidget);
      await tapOn(tester, find.widgetWithText(PillButton, 'Today'));
      expect(find.text('December'), findsOneWidget);
    });

    testWidgets('no estimates in a pregnancy or after it', (tester) async {
      for (final sample in [SampleCase.pregnancy, ..._ended]) {
        final model = sample.model();
        for (var day = 1; day <= 31; day++) {
          final mark = model.markOf('2026-12-${'$day'.padLeft(2, '0')}');
          expect(
            mark.tone,
            mark.estimate ? isNull : anyOf(isNull, Tone.period),
          );
        }
        await _openTab(tester, sample, 'Calendar');
        expect(find.text('May be fertile'), findsNothing);
        expect(find.textContaining('Fertility estimates'), findsNothing);
      }
    });

    testWidgets('a day says date, state and estimate', (tester) async {
      final handle = tester.ensureSemantics();
      await _openTab(tester, SampleCase.reference, 'Calendar');
      expect(
        find.bySemanticsLabel(
          RegExp(r'^Tuesday,? 22 December, today, .*estimate'),
        ),
        findsOneWidget,
      );
      handle.dispose();
    });
  });

  group('cycles', () {
    testWidgets('shows length, history and what repeats', (tester) async {
      await _openTab(tester, SampleCase.varied, 'Cycles');
      expect(find.text('Last 6 cycles'), findsOneWidget);
      expect(find.text('From 27 to 31 days'), findsOneWidget);
      expect(find.text('Now, from 11 December'), findsOneWidget);
      expect(find.text('What repeats'), findsOneWidget);
      expect(find.textContaining('Association only'), findsWidgets);
    });

    testWidgets('says what is missing without a finished cycle', (
      tester,
    ) async {
      for (final sample in [SampleCase.empty, SampleCase.oneCycle]) {
        await _openTab(tester, sample, 'Cycles');
        expect(find.text('No completed cycle yet'), findsOneWidget);
        expect(find.textContaining('at least three entries'), findsOneWidget);
        expect(find.text('More about cycle length'), findsNothing);
      }
    });

    test('a pattern is never shown below the rules', () {
      expect(SampleCase.oneCycle.model().model.patterns, isEmpty);
    });
  });

  for (final sample in SampleCase.values) {
    for (final (width, scale) in [(390.0, 1.0), (320.0, 1.0), (320.0, 2.0)]) {
      testWidgets('${sample.label}: Calendar and Cycles fit $width at $scale', (
        tester,
      ) async {
        for (final brightness in Brightness.values) {
          await pumpScreen(
            tester,
            SampleHome(sample, textScale: scale == 1 ? null : scale),
            brightness: brightness,
            size: Size(width, 5000),
          );
          for (final tab in ['Calendar', 'Cycles']) {
            await tapOn(tester, find.text(tab).last);
            expect(tester.takeException(), isNull);
          }
          expect(find.byType(CyclesScreen), findsOneWidget);
        }
      });
    }
  }
}
