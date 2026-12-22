// The ring: a groove with one petal per day of the cycle, and a bead on the
// selected day.
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glyphs.dart';
import 'haptics.dart';
import 'petal.dart';
import 'tokens.dart';

/// Sizes of a ring 322 wide. Everything scales with the real width.
abstract final class _Ring {
  static const size = 322.0;
  static const middle = 127.0;
  static const groove = 64.0;
  static const petalInner = 100.0;
  static const petalOuter = 154.0;
  static const bead = 29.0;

  /// Widest petal, so a short cycle does not turn into blocks.
  static const maxPetal = 21.0;

  /// Fills 87% of the room at the inner end, whatever the number of days.
  static double petalWidth(int slots) =>
      math.min(maxPetal, 2 * math.pi * petalInner / slots * 0.866);
}

class CycleRing extends StatefulWidget {
  const CycleRing({
    super.key,
    required this.days,
    required this.selected,
    required this.onSelected,
    required this.dateOf,
    required this.centre,
    int? slots,
    this.maxSize = 360,
  }) : slots = slots ?? days.length,
       assert(selected >= 0 && (days.length == 0 || selected < days.length)),
       assert(slots == null || slots >= days.length);

  /// The days that are known, from the first day of the cycle. None leaves an
  /// empty groove without a bead.
  final List<DayMark> days;

  /// Places in the ring. More than [days] leaves the rest of the groove empty,
  /// for a cycle whose length is not known.
  final int slots;

  /// Index into [days].
  final int selected;
  final ValueChanged<int> onSelected;

  /// The date of a day in words, such as "8 January".
  final String Function(int index) dateOf;

  /// The answer in the middle. Goes below the ring when the text is large.
  final Widget centre;
  final double maxSize;

  @override
  State<CycleRing> createState() => _CycleRingState();
}

class _CycleRingState extends State<CycleRing>
    with SingleTickerProviderStateMixin {
  /// Where the bead is, in days from the top. Between two days while moving.
  late final _bead = AnimationController.unbounded(
    vsync: this,
    value: widget.selected.toDouble(),
  );
  late int _day;
  bool _dragging = false;

  /// Where the bead was touched, until the finger moves. The bead covers the
  /// petals beside it, so a touch that never moves is a tap on one of those.
  Offset? _touched;
  bool _focused = false;

  @override
  void initState() {
    super.initState();
    // Not a lazy value: the first change must find the day before it.
    _day = widget.selected;
  }

  @override
  void didUpdateWidget(CycleRing old) {
    super.didUpdateWidget(old);
    if (_dragging || widget.selected == _day && old.slots == widget.slots) {
      return;
    }
    _day = widget.selected;
    _settle();
  }

  @override
  void dispose() {
    _bead.dispose();
    super.dispose();
  }

  void _settle() {
    final target = _day.toDouble();
    if (Motion.reduced(context)) {
      _bead.value = target;
    } else {
      _bead.animateWith(
        SpringSimulation(Motion.snap, _bead.value, target, 0, snapToEnd: true),
      );
    }
  }

  /// The place in the ring under [point], from 0 up to the number of slots.
  double _placeAt(Offset point, double size) {
    final from = point - Offset(size / 2, size / 2);
    final turn = math.atan2(from.dx, -from.dy) / (2 * math.pi);
    return (turn < 0 ? turn + 1 : turn) * widget.slots;
  }

  void _select(int day) {
    if (day == _day) return;
    final last = widget.days.length - 1;
    final before = widget.days[_day], now = widget.days[day];
    final edge =
        day == 0 ||
        day == last ||
        before.tone != now.tone ||
        before.estimate != now.estimate;
    edge ? Haptics.edge() : Haptics.tick();
    _day = day;
    widget.onSelected(day);
  }

  void _drag(Offset point, double size) {
    final last = widget.days.length - 1;
    var place = _placeAt(point, size);
    // The first and the last day are neighbours on the ring but not in time,
    // so the bead stops there instead of passing over the top.
    if ((place - _bead.value).abs() > widget.slots / 2) {
      place = _bead.value > widget.slots / 2 ? last.toDouble() : 0;
    }
    _bead.value = place.clamp(0, last).toDouble();
    _select(_bead.value.round());
  }

  void _tap(Offset point, double size) {
    if (widget.days.isEmpty) return;
    final from = (point - Offset(size / 2, size / 2)).distance;
    if (from < (_Ring.middle - _Ring.groove / 2) * size / _Ring.size) return;
    final day = _placeAt(point, size).round() % widget.slots;
    if (day >= widget.days.length) return;
    _select(day);
    _settle();
  }

  void _step(int by) {
    final day = _day + by;
    if (day < 0 || day >= widget.days.length) return;
    _select(day);
    _settle();
  }

  bool _onBead(Offset point, double size) {
    if (widget.days.isEmpty) return false;
    final scale = size / _Ring.size;
    final angle = _bead.value / widget.slots * 2 * math.pi;
    final bead =
        Offset(size / 2, size / 2) +
        Offset(math.sin(angle), -math.cos(angle)) * _Ring.middle * scale;
    final reach = math.max(Space.target / 2, _Ring.bead * scale);
    return (point - bead).distance <= reach;
  }

  KeyEventResult _onKey(FocusNode _, KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    final by = switch (event.logicalKey) {
      LogicalKeyboardKey.arrowRight => 1,
      LogicalKeyboardKey.arrowLeft => -1,
      _ => 0,
    };
    if (by == 0) return KeyEventResult.ignored;
    _step(by);
    return KeyEventResult.handled;
  }

  String _say(int day) =>
      '${widget.dateOf(day)}, ${widget.days[day].description}';

  Widget _ring(Palette palette, double size) {
    if (widget.days.isEmpty) {
      return ExcludeSemantics(child: _picture(palette, size));
    }
    final day = widget.selected, last = widget.days.length - 1;
    return Semantics(
      container: true,
      slider: true,
      label: 'Day of your cycle',
      value: _say(day),
      increasedValue: day < last ? _say(day + 1) : null,
      decreasedValue: day > 0 ? _say(day - 1) : null,
      onIncrease: day < last ? () => _step(1) : null,
      onDecrease: day > 0 ? () => _step(-1) : null,
      child: Focus(
        onKeyEvent: _onKey,
        onFocusChange: (value) => setState(() => _focused = value),
        child: RawGestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          gestures: {
            // Only the bead takes a drag, and at once. Anywhere else on the
            // ring the page scrolls and a tap picks the day.
            _BeadDrag: GestureRecognizerFactoryWithHandlers<_BeadDrag>(
              _BeadDrag.new,
              (drag) => drag
                ..grabs = ((point) => _onBead(point, size))
                ..dragStartBehavior = DragStartBehavior.down
                ..onStart = ((details) {
                  _dragging = true;
                  _touched = details.localPosition;
                  _bead.stop();
                })
                ..onUpdate = ((details) {
                  _touched = null;
                  _drag(details.localPosition, size);
                })
                ..onEnd = ((_) {
                  _dragging = false;
                  if (_touched case final point?) _tap(point, size);
                  _settle();
                })
                ..onCancel = () => _dragging = false,
            ),
            TapGestureRecognizer:
                GestureRecognizerFactoryWithHandlers<TapGestureRecognizer>(
                  TapGestureRecognizer.new,
                  (tap) =>
                      tap.onTapUp = (details) =>
                          _tap(details.localPosition, size),
                ),
          },
          child: _picture(palette, size),
        ),
      ),
    );
  }

  Widget _picture(Palette palette, double size) => RepaintBoundary(
    child: CustomPaint(
      size: Size.square(size),
      painter: RingPainter(
        days: widget.days,
        slots: widget.slots,
        bead: _bead,
        palette: palette,
        focused:
            _focused &&
            FocusManager.instance.highlightMode ==
                FocusHighlightMode.traditional,
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final below = TypeScale.isLarge(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, widget.maxSize);
        final ring = _ring(palette, size);
        if (below) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            spacing: 12,
            children: [ring, widget.centre],
          );
        }
        return Center(
          heightFactor: 1,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ring,
              IgnorePointer(
                child: SizedBox(
                  width: size * 0.5,
                  height: size * 0.46,
                  child: FittedBox(fit: BoxFit.scaleDown, child: widget.centre),
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A drag that starts on the bead wins over scrolling at once.
class _BeadDrag extends PanGestureRecognizer {
  late bool Function(Offset point) grabs;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    if (!grabs(event.localPosition)) return;
    super.addAllowedPointer(event);
    resolve(GestureDisposition.accepted);
  }
}

/// Paints the whole ring. Moving the bead repaints this and nothing else.
@visibleForTesting
class RingPainter extends CustomPainter {
  RingPainter({
    required this.days,
    required this.slots,
    required this.bead,
    required this.palette,
    required this.focused,
  }) : super(repaint: bead);
  final List<DayMark> days;
  final int slots;
  final Animation<double> bead;
  final Palette palette;
  final bool focused;

  @override
  void paint(Canvas canvas, Size size) {
    final p = palette;
    const shade = Color(0x122A0010);
    Paint stroke(double width, Color color) => Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = width
      ..color = color;
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / _Ring.size)
      ..drawCircle(Offset.zero, _Ring.middle, stroke(_Ring.groove, p.inset))
      ..drawCircle(Offset.zero, 158, stroke(2, shade));

    final width = _Ring.petalWidth(slots);
    final petal = Rect.fromLTRB(
      -width / 2,
      -_Ring.petalOuter,
      width / 2,
      -_Ring.petalInner,
    );
    final turn = 2 * math.pi / slots;
    canvas.save();
    for (final day in days) {
      paintRingPetal(canvas, petal, day, p);
      canvas.rotate(turn);
    }
    canvas.restore();

    if (focused) canvas.drawCircle(Offset.zero, 162, stroke(3, p.ink));

    if (days.isEmpty) return;
    final angle = bead.value * turn;
    final at = Offset(math.sin(angle), -math.cos(angle)) * _Ring.middle;
    final tone = days[bead.value.round().clamp(0, days.length - 1)].tone;
    canvas
      ..drawCircle(
        at + const Offset(0, 5),
        _Ring.bead,
        Paint()..color = const Color(0x382A0010),
      )
      ..drawCircle(at, _Ring.bead, Paint()..color = p.ink);
    paintGlyph(
      canvas,
      Glyphs.drop,
      Rect.fromLTWH(at.dx - 15.6, at.dy - 16, 31.2, 31.2),
      tone == null ? p.idle : p.tone(tone).fill,
    );
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.days != days ||
      old.slots != slots ||
      old.palette != palette ||
      old.focused != focused;
}

/// The answer in the middle of the ring: "Period in", "16–20", "days".
class RingCentre extends StatelessWidget {
  const RingCentre({
    super.key,
    required this.top,
    required this.value,
    required this.unit,
    this.note,
    this.tone,
  });
  final String top;
  final String value;
  final String unit;

  /// A last line in the colour of [tone], such as "Estimate".
  final String? note;
  final Tone? tone;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final line = TypeScale.body.copyWith(fontSize: 16, height: 20 / 16);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          top,
          textAlign: TextAlign.center,
          style: line.copyWith(fontWeight: FontWeight.w500, color: p.soft),
        ),
        Text(
          value,
          textAlign: TextAlign.center,
          style: TypeScale.number(43, weight: FontWeight.w800),
        ),
        Text(
          unit,
          textAlign: TextAlign.center,
          style: line.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 4),
        // Keeps its line when empty, so the number stays in place.
        Text(
          note ?? '',
          textAlign: TextAlign.center,
          style: TypeScale.small.copyWith(
            fontWeight: FontWeight.w600,
            color: tone == null ? p.soft : p.tone(tone!).text,
          ),
        ),
      ],
    );
  }
}
