import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/design/cycle_ring.dart';
import 'package:selenya/ui/design/gallery.dart' show sampleCycle;
import 'package:selenya/ui/design/petal.dart';
import 'package:selenya/ui/design/tokens.dart';

import 'support.dart';

class _Host extends StatefulWidget {
  const _Host(this.days, {this.slots, this.start = 0, this.today});
  final int? today;
  final List<DayMark> days;
  final int? slots;
  final int start;
  @override
  State<_Host> createState() => _HostState();
}

class _HostState extends State<_Host> {
  late var selected = widget.start;
  @override
  Widget build(BuildContext context) => CycleRing(
    days: widget.days,
    slots: widget.slots,
    selected: selected,
    today: widget.today,
    onSelected: (day) => setState(() => selected = day),
    dateOf: (day) => 'date ${day + 1}',
    centre: const RingCentre(
      top: 'Period in',
      value: '16–20',
      unit: 'days',
      note: 'Estimate',
    ),
  );
}

int _selected(WidgetTester tester) =>
    tester.state<_HostState>(find.byType(_Host)).selected;

final Finder _paint = find.byWidgetPredicate(
  (widget) => widget is CustomPaint && widget.painter is RingPainter,
);

/// The middle of the petal of [day], on the screen.
Offset _petal(WidgetTester tester, double day, int slots) {
  final box = tester.getRect(_paint);
  final angle = day / slots * 2 * math.pi;
  return box.center +
      Offset(math.sin(angle), -math.cos(angle)) * (127 / 322 * box.width);
}

/// Colours straight across the petal of [day], a third in from its inner end.
Future<List<Color>> _across(WidgetTester tester, int day, int slots) async {
  final boundary = tester.renderObject<RenderRepaintBoundary>(
    find.ancestor(of: _paint, matching: find.byType(RepaintBoundary)).first,
  );
  final side = boundary.size.width;
  const zoom = 4.0;
  final data = await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: zoom);
    return image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
  });
  final angle = day / slots * 2 * math.pi;
  final out = Offset(math.sin(angle), -math.cos(angle));
  final sideways = Offset(math.cos(angle), math.sin(angle));
  final unit = side / 322;
  final half = math.min(21, 2 * math.pi * 100 / slots * 0.866) / 2;
  return [
    for (var i = -8; i <= 8; i++)
      () {
        final at =
            (Offset(side / 2, side / 2) +
                out * 120 * unit +
                sideways * (half * 0.8 * i / 8) * unit) *
            zoom;
        final row = (side * zoom).round();
        final offset = (at.dy.floor() * row + at.dx.floor()) * 4;
        return Color.fromARGB(
          data!.getUint8(offset + 3),
          data.getUint8(offset),
          data.getUint8(offset + 1),
          data.getUint8(offset + 2),
        );
      }(),
  ];
}

void main() {
  testWidgets('two taps go back to today, and passing it is felt', (
    tester,
  ) async {
    final haptics = recordHaptics(tester);
    await pumpPart(tester, _Host(sampleCycle(28), start: 3, today: 12));
    await tester.tapAt(_petal(tester, 20, 28));
    await tester.pumpAndSettle();
    expect(_selected(tester), 20);
    expect(haptics, ['edge']);
    await tester.pump(const Duration(seconds: 1));
    // Anywhere on the ring, also on another day.
    await tester.tapAt(_petal(tester, 5, 28));
    await tester.pump(const Duration(milliseconds: 60));
    await tester.tapAt(_petal(tester, 5, 28));
    await tester.pumpAndSettle();
    expect(_selected(tester), 12);
  });

  for (final length in [20, 28, 35, 60]) {
    for (final brightness in Brightness.values) {
      testWidgets('$length days, ${brightness.name}: a tap on any petal picks '
          'its day', (tester) async {
        await pumpPart(
          tester,
          _Host(sampleCycle(length)),
          brightness: brightness,
        );
        for (var day = length - 1; day >= 0; day--) {
          await tester.tapAt(_petal(tester, day.toDouble(), length));
          await tester.pump();
          expect(_selected(tester), day);
        }
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull);
      });
    }

    testWidgets('$length days: petals do not touch each other', (tester) async {
      await pumpPart(tester, _Host(sampleCycle(length), start: length ~/ 2));
      final groove = Palette.light.inset;
      final boundary = tester.renderObject<RenderRepaintBoundary>(
        find.ancestor(of: _paint, matching: find.byType(RepaintBoundary)).first,
      );
      final data = await tester.runAsync(() async {
        final image = await boundary.toImage(pixelRatio: 4);
        return image.toByteData(format: ui.ImageByteFormat.rawStraightRgba);
      });
      final side = boundary.size.width;
      // Between the first two petals, 112 from the centre.
      final angle = 0.5 / length * 2 * math.pi;
      final at =
          (Offset(side / 2, side / 2) +
              Offset(math.sin(angle), -math.cos(angle)) * 112 * side / 322) *
          4;
      final offset = (at.dy.floor() * (side * 4).round() + at.dx.floor()) * 4;
      expect(
        [for (var i = 0; i < 3; i++) data!.getUint8(offset + i)],
        [
          for (final part in [groove.r, groove.g, groove.b])
            (part * 255).round(),
        ],
      );
    });

    testWidgets('$length days: a logged day is solid and an estimate is not', (
      tester,
    ) async {
      final days = [
        const DayMark.period(),
        for (var i = 1; i < length - 2; i++) const DayMark.ordinary(),
        const DayMark.fertile(),
        const DayMark.expectedPeriod(),
      ];
      await pumpPart(tester, _Host(days, start: length ~/ 2));
      final logged = await _across(tester, 0, length);
      final fertile = await _across(tester, length - 2, length);
      final expected = await _across(tester, length - 1, length);
      expect(logged.toSet(), {Palette.light.period.fill});
      for (final (colors, tone) in [
        (fertile, Palette.light.fertile),
        (expected, Palette.light.period),
      ]) {
        expect(colors, isNot(contains(tone.fill)));
        expect(colors.toSet().length, greaterThan(2), reason: 'ribs');
      }
    });
  }

  testWidgets('the bead follows a drag and settles on a whole day', (
    tester,
  ) async {
    final haptics = recordHaptics(tester);
    await pumpPart(tester, _Host(sampleCycle(28), start: 7));
    final drag = await tester.startGesture(_petal(tester, 7, 28));
    for (var day = 7.0; day <= 10.4; day += 0.2) {
      await drag.moveTo(_petal(tester, day, 28));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(_selected(tester), 10);
    expect(haptics, hasLength(3));
    await drag.up();
    await tester.pumpAndSettle();
    final painter = tester.widget<CustomPaint>(_paint).painter! as RingPainter;
    expect(painter.bead.value, 10);
  });

  testWidgets('the bead stops at the first and the last day', (tester) async {
    await pumpPart(tester, _Host(sampleCycle(28), start: 26));
    final drag = await tester.startGesture(_petal(tester, 26, 28));
    for (var day = 26.0; day <= 31; day += 0.5) {
      await drag.moveTo(_petal(tester, day, 28));
      await tester.pump();
    }
    expect(_selected(tester), 27);
    await drag.up();
    await tester.pumpAndSettle();
    expect(_selected(tester), 27);
  });

  testWidgets('dragging the bead does not scroll, dragging a petal does', (
    tester,
  ) async {
    // A quarter of 28 days puts the bead at the right, moving up and down.
    await pumpPart(
      tester,
      Column(
        children: [
          _Host(sampleCycle(28), start: 7),
          const SizedBox(height: 2000),
        ],
      ),
    );
    final scroll = tester.state<ScrollableState>(find.byType(Scrollable));
    await tester.dragFrom(_petal(tester, 7, 28), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, 0);
    expect(_selected(tester), lessThan(7));

    final day = _selected(tester);
    await tester.dragFrom(_petal(tester, 14, 28), const Offset(0, -60));
    await tester.pumpAndSettle();
    expect(scroll.position.pixels, greaterThan(0));
    expect(_selected(tester), day);
  });

  testWidgets(
    'a screen reader hears date, state and estimate, and can adjust',
    (tester) async {
      final semantics = tester.ensureSemantics();
      await pumpPart(tester, _Host(sampleCycle(28), start: 22));
      final ring = find.semantics.byLabel('Day of your cycle');
      expect(
        ring,
        isSemantics(
          isSlider: true,
          value: 'date 23, no estimate',
          increasedValue: 'date 24, period may start, estimate',
        ),
      );
      tester.semantics.increase(ring);
      await tester.pumpAndSettle();
      expect(_selected(tester), 23);
      expect(ring, isSemantics(value: 'date 24, period may start, estimate'));
      tester.semantics.decrease(ring);
      await tester.pumpAndSettle();
      expect(_selected(tester), 22);
      semantics.dispose();
    },
  );

  testWidgets('arrow keys change the day', (tester) async {
    await pumpPart(tester, _Host(sampleCycle(28), start: 4));
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowRight);
    await tester.pumpAndSettle();
    expect(_selected(tester), 5);
  });

  testWidgets('an unknown length leaves the rest of the groove empty', (
    tester,
  ) async {
    await pumpPart(
      tester,
      _Host(sampleCycle(60).take(12).toList(), slots: 35, start: 11),
    );
    expect((await _across(tester, 20, 35)).toSet(), {Palette.light.inset});
    await tester.tapAt(_petal(tester, 20, 35));
    await tester.pumpAndSettle();
    expect(_selected(tester), 11);
  });

  testWidgets('with reduced motion the bead is there at once', (tester) async {
    await pumpPart(tester, _Host(sampleCycle(28)), reducedMotion: true);
    await tester.tapAt(_petal(tester, 9, 28));
    await tester.pump();
    expect(
      (tester.widget<CustomPaint>(_paint).painter! as RingPainter).bead.value,
      9,
    );
  });

  testWidgets('large text puts the answer below the ring, full size', (
    tester,
  ) async {
    await pumpPart(tester, _Host(sampleCycle(28)), textScale: 2);
    expect(
      tester.getTopLeft(find.byType(RingCentre)).dy,
      greaterThanOrEqualTo(tester.getBottomLeft(_paint).dy),
    );
    expect(tester.takeException(), isNull);
  });
}
