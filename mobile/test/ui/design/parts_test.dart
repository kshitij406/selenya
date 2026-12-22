import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/taxonomy.dart' as taxonomy;
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/design/card.dart';
import 'package:selenya/ui/design/floating_tab_bar.dart';
import 'package:selenya/ui/design/gallery.dart';
import 'package:selenya/ui/design/glyphs.dart';
import 'package:selenya/ui/design/petal.dart';
import 'package:selenya/ui/design/tokens.dart';

import '../../support/ui.dart' show usePhone;
import 'support.dart';

double _contrast(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

BoxDecoration _box(WidgetTester tester, DayMark mark) =>
    tester
            .widget<Container>(
              find.descendant(
                of: find.byWidgetPredicate(
                  (widget) => widget is DayCapsule && widget.day == mark,
                ),
                matching: find.byType(Container),
              ),
            )
            .decoration!
        as BoxDecoration;

void main() {
  for (final p in [Palette.light, Palette.dark]) {
    test('${p.brightness.name}: text has a contrast of at least 4.5', () {
      final pairs = {
        for (final back in [p.page, p.card, p.inset]) ...{
          'ink on $back': (p.ink, back),
          'soft on $back': (p.soft, back),
        },
        'soft on the fade': (p.soft, p.fade),
        for (final tone in Tone.values) ...{
          '${tone.name} text on card': (p.tone(tone).text, p.card),
          '${tone.name} text on tint': (p.tone(tone).text, p.tone(tone).tint),
        },
        'ink on period tint': (p.ink, p.period.tint),
        'ink on fertile tint': (p.ink, p.fertile.tint),
        'text on period fill': (p.period.onFill, p.period.fill),
        'active tab': (p.period.text, p.inset),
      };
      final low = {
        for (final MapEntry(:key, value: (a, b)) in pairs.entries)
          if (_contrast(a, b) < 4.5) key: _contrast(a, b),
      };
      expect(low, isEmpty);
    });

    test('${p.brightness.name}: icons and outlines have at least 3', () {
      for (final tone in Tone.values) {
        final colors = p.tone(tone);
        expect(_contrast(colors.onFill, colors.fill), greaterThan(3));
      }
      for (final tone in [Tone.period, Tone.fertile]) {
        expect(_contrast(p.tone(tone).fill, p.card), greaterThan(3));
      }
    });
  }

  test('every symptom and mood in the log has an icon', () {
    expect(Glyphs.symptoms.keys, unorderedEquals(taxonomy.symptoms));
    expect(Glyphs.moods.keys, unorderedEquals(taxonomy.moods));
  });

  test('the app does not contain the test screen', () {
    final users = [
      for (final file in Directory('lib').listSync(recursive: true))
        if (file is File &&
            file.path.endsWith('.dart') &&
            RegExp(r'''import .*gallery(_main)?\.dart''')
                .hasMatch(file.readAsStringSync()))
          file.uri.pathSegments.last,
    ];
    expect(users, ['gallery_main.dart']);
  });

  testWidgets('digits all have the same width', (tester) async {
    await pumpPart(
      tester,
      Column(
        children: [
          for (var i = 0; i < 10; i++)
            Text('$i$i$i', style: TypeScale.number(43)),
        ],
      ),
    );
    expect({
      for (var i = 0; i < 10; i++)
        tester.getSize(find.text('$i$i$i')).width.toStringAsFixed(2),
    }, hasLength(1));
  });

  testWidgets('small petals: logged is filled, an estimate is outlined', (
    tester,
  ) async {
    const estimates = [DayMark.fertile(), DayMark.expectedPeriod()];
    await pumpPart(
      tester,
      const Row(
        children: [
          DayCapsule(DayMark.period()),
          DayCapsule(DayMark.fertile()),
          DayCapsule(DayMark.expectedPeriod()),
        ],
      ),
    );
    final logged = _box(tester, const DayMark.period());
    expect(logged.color, Palette.light.period.fill);
    expect(logged.border, isNull);
    for (final mark in estimates) {
      final tone = Palette.light.tone(mark.tone!);
      final box = _box(tester, mark);
      expect(box.color, tone.tint);
      expect(box.border!.top.color, tone.fill);
      expect(mark.description, contains('estimate'));
    }
    expect(const DayMark.period().description, isNot(contains('estimate')));
  });

  testWidgets('a symptom goes mild, medium, strong, off', (tester) async {
    final haptics = recordHaptics(tester);
    final semantics = tester.ensureSemantics();
    var strength = Strength.off;
    await pumpPart(
      tester,
      StatefulBuilder(
        builder: (_, setState) => StrengthPetal(
          label: 'Cramps',
          glyph: Glyphs.cramps,
          strength: strength,
          onChanged: (value) => setState(() => strength = value),
        ),
      ),
    );
    for (final (expected, said) in [
      (Strength.mild, 'Mild'),
      (Strength.medium, 'Medium'),
      (Strength.strong, 'Strong'),
      (Strength.off, 'Not logged'),
    ]) {
      await tester.tap(find.byType(StrengthPetal));
      await tester.pumpAndSettle();
      expect(strength, expected);
      expect(
        find.semantics.byLabel('Cramps'),
        isSemantics(isButton: true, value: said),
      );
    }
    expect(haptics, [
      'lightImpact',
      'mediumImpact',
      'heavyImpact',
      'selectionClick',
    ]);
    semantics.dispose();
  });

  testWidgets('Log period fills, says so and can be undone', (tester) async {
    final haptics = recordHaptics(tester);
    var filled = false;
    await pumpPart(
      tester,
      StatefulBuilder(
        builder: (_, setState) => LiquidButton(
          filled: filled,
          label: 'Log period',
          filledLabel: 'Period logged',
          onTap: () => setState(() => filled = !filled),
        ),
      ),
    );
    await tester.tap(find.text('Log period'));
    await tester.pump();
    expect(filled, isTrue, reason: 'saved before the animation');
    expect(haptics, ['lightImpact']);
    await tester.pumpAndSettle();
    expect(haptics, ['lightImpact', 'heavyImpact']);
    await tester.tap(find.text('Period logged'));
    await tester.pumpAndSettle();
    expect(filled, isFalse);
    expect(find.text('Log period'), findsOneWidget);
  });

  testWidgets('undoing in the middle of the fill plays no success', (
    tester,
  ) async {
    final haptics = recordHaptics(tester);
    Widget button(bool filled) => LiquidButton(
      filled: filled,
      label: 'Log period',
      filledLabel: 'Period logged',
      onTap: () {},
    );
    final filled = ValueNotifier(false);
    addTearDown(filled.dispose);
    await pumpPart(
      tester,
      ValueListenableBuilder(
        valueListenable: filled,
        builder: (_, value, _) => button(value),
      ),
    );
    filled.value = true;
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    filled.value = false;
    await tester.pumpAndSettle();
    expect(haptics, ['selectionClick']);
  });

  testWidgets('the tab bar tells which tab is open and has a log button', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    final tapped = <Object>[];
    await pumpPart(
      tester,
      FloatingTabBar(
        active: MainTab.calendar,
        onSelect: tapped.add,
        onLog: () => tapped.add('log'),
      ),
    );
    expect(
      find.semantics.byLabel('Calendar'),
      isSemantics(isButton: true, isSelected: true),
    );
    await tester.tap(find.text('Cycles'));
    await tester.tap(find.bySemanticsLabel('Log today'));
    expect(tapped, [MainTab.cycles, 'log']);
    expect(find.byType(BackdropFilter), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('the tab bar can be solid', (tester) async {
    await pumpPart(
      tester,
      FloatingTabBar(
        active: MainTab.summary,
        onSelect: (_) {},
        onLog: () {},
        blur: false,
      ),
    );
    expect(find.byType(BackdropFilter), findsNothing);
  });

  for (final size in const [Size(320, 9000), Size(412, 9000)]) {
    for (final scale in [1.0, 2.0]) {
      for (final mode in [ThemeMode.light, ThemeMode.dark]) {
        testWidgets('the test screen fits ${size.width} wide at $scale text, '
            '${mode.name}', (tester) async {
          await tester.runAsync(loadDesignFonts);
          usePhone(tester, size: size);
          tester.platformDispatcher.textScaleFactorTestValue = scale;
          addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
          final semantics = tester.ensureSemantics();
          await tester.pumpWidget(GalleryApp(mode: mode));
          await tester.pumpAndSettle();
          expect(tester.takeException(), isNull);
          // Seven days side by side cannot each be 48 wide on 320.
          if (size.width > 400) {
            await expectLater(
              tester,
              meetsGuideline(androidTapTargetGuideline),
            );
          }
          await expectLater(tester, meetsGuideline(labeledTapTargetGuideline));
          semantics.dispose();
        });
      }
    }
  }

  testWidgets('five petals keep their touch size on a 320 wide phone', (
    tester,
  ) async {
    final semantics = tester.ensureSemantics();
    await pumpPart(
      tester,
      ChoiceGrid(
        columns: 5,
        children: [
          for (final label in ['None', 'Spotting', 'Light', 'Medium', 'Heavy'])
            AmountPetal(
              label: label,
              level: 0.5,
              selected: false,
              onTap: () {},
            ),
        ],
      ),
      size: const Size(320, 700),
    );
    expect(
      tester.getTopLeft(find.text('None')).dy,
      tester.getTopLeft(find.text('Heavy')).dy,
    );
    await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    semantics.dispose();
  });

  testWidgets('two small cards go below each other at large text', (
    tester,
  ) async {
    const pair = CardPair(
      DesignCard(title: 'One', child: Text('a')),
      DesignCard(title: 'Two', child: Text('b')),
    );
    await pumpPart(tester, pair);
    expect(
      tester.getTopLeft(find.text('a')).dy,
      tester.getTopLeft(find.text('b')).dy,
    );
    await pumpPart(tester, pair, textScale: 2);
    expect(
      tester.getTopLeft(find.text('b')).dy,
      greaterThan(tester.getTopLeft(find.text('a')).dy),
    );
  });
}
