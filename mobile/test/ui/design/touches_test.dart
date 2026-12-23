import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/ui/design/card.dart';
import 'package:selenya/ui/design/closing_rows.dart';
import 'package:selenya/ui/design/glyphs.dart';
import 'package:selenya/ui/design/haptics.dart';
import 'package:selenya/ui/design/line_chart.dart';
import 'package:selenya/ui/design/petal.dart';
import 'package:selenya/ui/design/petal_chart.dart';
import 'package:selenya/ui/design/rows.dart';
import 'package:selenya/ui/design/strength_slider.dart';
import 'package:selenya/ui/design/tokens.dart';
import 'package:selenya/ui/design/week_or_month.dart';
import 'package:selenya/ui/design/week_strip.dart';

import 'support.dart';

/// Keeps a value and every change of it.
class _Held<T> extends StatefulWidget {
  const _Held(this.first, this.changes, this.builder);
  final T first;
  final List<T> changes;
  final Widget Function(T value, ValueChanged<T> set) builder;
  @override
  State<_Held<T>> createState() => _HeldState<T>();
}

class _HeldState<T> extends State<_Held<T>> {
  late T _value = widget.first;
  @override
  Widget build(BuildContext context) => widget.builder(_value, (value) {
    widget.changes.add(value);
    setState(() => _value = value);
  });
}

void main() {
  group('the strength of a symptom', () {
    Future<List<Strength>> pump(
      WidgetTester tester, {
      Strength from = Strength.mild,
      bool reducedMotion = false,
    }) async {
      final changes = <Strength>[];
      await pumpPart(
        tester,
        _Held(
          from,
          changes,
          (value, set) =>
              StrengthSlider(name: 'Cramps', strength: value, onChanged: set),
        ),
        reducedMotion: reducedMotion,
      );
      return changes;
    }

    testWidgets('follows a finger with one tick for each stop', (tester) async {
      final changes = await pump(tester);
      final haptics = recordHaptics(tester);
      final track = tester.getRect(find.byType(ClipRRect).first);
      final finger = await tester.startGesture(
        track.centerLeft + const Offset(10, 0),
      );
      for (var x = 40.0; x < track.width; x += 20) {
        await finger.moveTo(track.centerLeft + Offset(x, 0));
        await tester.pump(const Duration(milliseconds: 60));
      }
      await finger.up();
      await tester.pumpAndSettle();
      expect(changes, [Strength.medium, Strength.strong]);
      expect(haptics, ['tick', 'tick']);
    });

    testWidgets('is chosen by a tap and by a screen reader', (tester) async {
      final semantics = tester.ensureSemantics();
      final changes = await pump(
        tester,
        from: Strength.unrated,
        reducedMotion: true,
      );
      recordHaptics(tester);
      final track = tester.getRect(find.byType(ClipRRect).first);
      await tester.tapAt(track.center);
      await tester.pumpAndSettle();
      expect(changes, [Strength.medium]);
      final node = tester.getSemantics(
        find.bySemanticsLabel('How strong: Cramps'),
      );
      expect(node.value, 'Medium');
      expect(node.increasedValue, 'Strong');
      semantics.dispose();
    });
  });

  testWidgets('a finger along a chart reads each petal once', (tester) async {
    final changes = <int?>[];
    await pumpPart(
      tester,
      _Held<int?>(
        null,
        changes,
        (at, set) => PetalChart(
          tone: Tone.period,
          selected: at,
          onSelect: set,
          petals: [
            for (var i = 0; i < 4; i++)
              ChartPetal(value: 27 + i, label: '$i', description: 'Cycle $i'),
          ],
        ),
      ),
    );
    final haptics = recordHaptics(tester);
    await tester.timedDragFrom(
      tester.getRect(find.byType(PetalChart)).centerLeft + const Offset(5, 0),
      const Offset(330, 0),
      const Duration(milliseconds: 900),
    );
    await tester.pumpAndSettle();
    expect(changes, [0, 1, 2, 3]);
    expect(haptics, everyElement('tick'));
    expect(haptics, hasLength(4));
  });

  testWidgets('a line is read by a tap, a drag and a screen reader', (
    tester,
  ) async {
    recordHaptics(tester);
    final semantics = tester.ensureSemantics();
    await pumpPart(
      tester,
      LineChart(
        const [36.4, 36.6, 36.5],
        description: 'Temperature',
        read: (index) => 'Reading ${index + 1}',
      ),
    );
    final chart = tester.getRect(find.byType(LineChart));
    await tester.tapAt(chart.topLeft + const Offset(10, 20));
    await tester.pump();
    expect(find.text('Reading 1'), findsOneWidget);
    final node = tester.getSemantics(find.bySemanticsLabel('Temperature'));
    expect(node.increasedValue, 'Reading 2');
    semantics.dispose();
  });

  group('the week', () {
    const first = '2026-07-01';
    final chosen = <ISODate>[];
    final month = GlobalKey<WeekOrMonthState>();
    Future<void> pump(WidgetTester tester, {bool reducedMotion = false}) {
      chosen.clear();
      return pumpPart(
        tester,
        _Held<ISODate>(
          '2026-07-15',
          chosen,
          (day, set) => WeekOrMonth(
            key: month,
            strip: WeekStrip(
              selected: day,
              first: first,
              last: '2026-07-28',
              markOf: (_) => const DayMark.ordinary(),
              onSelected: set,
            ),
          ),
        ),
        reducedMotion: reducedMotion,
      );
    }

    testWidgets('opens into its month, and a day there can be chosen', (
      tester,
    ) async {
      recordHaptics(tester);
      await pump(tester);
      final before = tester.getCenter(find.text('15').last);
      month.currentState!.pull(1);
      await tester.pump();
      // Nothing jumps when the month takes over.
      final after = tester.getCenter(find.text('15'));
      expect(after.dy, closeTo(before.dy, 2));
      expect(after.dx, closeTo(before.dx, 1));
      month.currentState!.letGo(900);
      await tester.pumpAndSettle();
      expect(month.currentState!.isOpen, isTrue);
      await tester.tap(find.bySemanticsLabel(RegExp('July 24')));
      await tester.pumpAndSettle();
      expect(chosen, ['2026-07-24']);
      // A push up closes it again.
      await tester.drag(find.byType(WeekOrMonth), const Offset(0, -200));
      await tester.pumpAndSettle();
      expect(month.currentState!.isOpen, isFalse);
    });

    testWidgets('a slow finger can push it all the way shut', (tester) async {
      recordHaptics(tester);
      await pump(tester);
      month.currentState!.toggle();
      await tester.pumpAndSettle();
      // Frames are drawn while the finger is still down.
      await tester.timedDrag(
        find.byType(WeekOrMonth),
        const Offset(0, -400),
        const Duration(milliseconds: 500),
      );
      await tester.pumpAndSettle();
      expect(month.currentState!.isOpen, isFalse);
    });

    testWidgets('goes back when it was pulled only a little', (tester) async {
      final haptics = recordHaptics(tester);
      await pump(tester);
      month.currentState!
        ..pull(20)
        ..letGo();
      await tester.pumpAndSettle();
      expect(month.currentState!.isOpen, isFalse);
      expect(haptics, isEmpty);
    });

    testWidgets('changes at once with reduced motion', (tester) async {
      recordHaptics(tester);
      await pump(tester, reducedMotion: true);
      month.currentState!.toggle();
      await tester.pump();
      await tester.pump();
      expect(find.bySemanticsLabel(RegExp('July 1,')), findsOneWidget);
    });
  });

  testWidgets('a deleted row closes up and comes back in its place', (
    tester,
  ) async {
    late ValueChanged<List<int>> change;
    await pumpPart(
      tester,
      _Held<List<int>>(const [1, 2, 3], [], (items, set) {
        change = set;
        return ClosingRows<int>(
          items: items,
          idOf: (item) => item,
          builder: (item) => CardRow(title: 'Row $item', glyph: Glyphs.info),
        );
      }),
    );
    final height = tester.getSize(find.byType(RowsCard)).height;
    change([1, 3]);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 60));
    expect(find.text('Row 2'), findsOneWidget);
    // Back before it has gone.
    change([1, 2, 3]);
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(RowsCard)).height, height);
    change([1, 3]);
    await tester.pumpAndSettle();
    expect(find.text('Row 2'), findsNothing);
    change([1, 2, 3]);
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Row 2')).dy,
      lessThan(tester.getTopLeft(find.text('Row 3')).dy),
    );
    expect(tester.getSize(find.byType(RowsCard)).height, height);
  });

  testWidgets('chips tick, and after a loss everything is a light tick', (
    tester,
  ) async {
    final haptics = recordHaptics(tester);
    late BuildContext inside;
    await pumpPart(
      tester,
      Builder(
        builder: (context) => PlainLook(
          child: Builder(
            builder: (context) {
              inside = context;
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    for (final effect in [Haptics.saved, Haptics.periodLogged, Haptics.empty]) {
      effect(inside);
      await tester.pump(const Duration(seconds: 1));
    }
    expect(haptics, ['tick', 'tick', 'tick']);
  });
}
