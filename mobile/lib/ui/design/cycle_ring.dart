// The ring: a groove with one petal per day of the cycle, and a bead on the
// selected day.
import 'dart:math' as math;

import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'glyphs.dart';
import 'haptics.dart';
import 'opening.dart';
import 'petal.dart';
import 'rolling_text.dart';
import 'tokens.dart';

/// Sizes of a ring 322 wide. Everything scales with the real width.
abstract final class RingSize {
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
    this.maxSize = widest,
    this.entrance,
    this.still = false,
    this.today,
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
  static const widest = 360.0;

  /// Runs once: the petals grow from the middle outwards, one after the other,
  /// and the bead travels from the top to [selected].
  final Animation<double>? entrance;

  /// Two taps go back to this day. Its index, if it is in the ring.
  final int? today;

  /// Only to look at: no day can be chosen.
  final bool still;

  @override
  State<CycleRing> createState() => _CycleRingState();
}

class _CycleRingState extends State<CycleRing> with TickerProviderStateMixin {
  /// Where the bead is, in days from the top. Between two days while moving.
  late final _bead = AnimationController.unbounded(
    vsync: this,
    value: widget.selected.toDouble(),
  );

  /// 1 while the bead rests, larger while it settles or is held.
  late final _size = AnimationController.unbounded(vsync: this, value: 1);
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

  /// A period was added to this day or taken away.
  late final _fill = AnimationController(
    vsync: this,
    duration: Motion.lively.settling,
    value: 1,
  );
  ({int index, DayMark before})? _filling;

  void _fillWhatChanged(List<DayMark> old) {
    if (old.length != widget.days.length || Motion.reduced(context)) return;
    bool logged(DayMark day) => day.tone == Tone.period && !day.estimate;
    final changed = [
      for (final (index, day) in widget.days.indexed)
        if (logged(day) != logged(old[index])) index,
    ];
    if (changed.length != 1) return;
    _filling = (index: changed.single, before: old[changed.single]);
    _fill.forward(from: 0);
  }

  /// The size goes back to 1 like something soft that was let go.
  void _drop() => _size.animateWith(
    SpringSimulation(
      Motion.quick.description,
      _size.value,
      1,
      0,
      snapToEnd: true,
    ),
  );

  @override
  void didUpdateWidget(CycleRing old) {
    super.didUpdateWidget(old);
    if (old.days != widget.days) _fillWhatChanged(old.days);
    if (_dragging || widget.selected == _day && old.slots == widget.slots) {
      return;
    }
    _day = widget.selected;
    _settle();
  }

  @override
  void dispose() {
    _fill.dispose();
    _size.dispose();
    _bead.dispose();
    super.dispose();
  }

  void _settle() {
    final target = _day.toDouble();
    if (Motion.reduced(context)) {
      _bead.value = target;
    } else {
      _bead.animateWith(
        SpringSimulation(
          Motion.lively.description,
          _bead.value,
          target,
          0,
          snapToEnd: true,
        ),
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
    // A fast drag skips days, and what lies between them counts too.
    final from = math.min(_day, day), to = math.max(_day, day);
    bool passes(int? mark) =>
        mark != null && mark != _day && mark >= from && mark <= to;
    passes(widget.today) || passes(_firstPeriodDay)
        ? Haptics.edge(context)
        : Haptics.tick(context);
    _day = day;
    widget.onSelected(day);
  }

  /// The first expected day of the next period, or day 1.
  int get _firstPeriodDay {
    final next = widget.days.indexWhere(
      (day) => day.tone == Tone.period && day.estimate,
    );
    return next < 0 ? 0 : next;
  }

  /// Two taps close together, on any part of the ring.
  DateTime? _tapped;
  bool _twice() {
    final now = clock.now(), before = _tapped;
    _tapped = now;
    final twice = before != null && now.difference(before) < kDoubleTapTimeout;
    if (twice) _tapped = null;
    return twice;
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
    if (_twice()) {
      if (widget.today case final today?) {
        _select(today);
        _settle();
        return;
      }
    }
    final from = (point - Offset(size / 2, size / 2)).distance;
    if (from < (RingSize.middle - RingSize.groove / 2) * size / RingSize.size) {
      return;
    }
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
    final scale = size / RingSize.size;
    final angle = _bead.value / widget.slots * 2 * math.pi;
    final bead =
        Offset(size / 2, size / 2) +
        Offset(math.sin(angle), -math.cos(angle)) * RingSize.middle * scale;
    final reach = math.max(Space.target / 2, RingSize.bead * scale);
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
    if (widget.still) {
      return Semantics(
        image: true,
        label: 'Your cycle, ${_say(widget.selected)}',
        child: _picture(palette, size),
      );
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
                  if (!Motion.reduced(context)) _size.value = 1.08;
                  _touched = details.localPosition;
                  _bead.stop();
                })
                ..onUpdate = ((details) {
                  _touched = null;
                  _drag(details.localPosition, size);
                })
                ..onEnd = ((_) {
                  _dragging = false;
                  _drop();
                  if (_touched case final point?) _tap(point, size);
                  _settle();
                })
                ..onCancel = () {
                  _dragging = false;
                  _drop();
                },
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

  Widget _picture(Palette palette, double size) => OpeningPlace.ring(
    child: RepaintBoundary(
      child: CustomPaint(
        size: Size.square(size),
        painter: RingPainter(
          days: widget.days,
          slots: widget.slots,
          bead: _bead,
          size: _size,
          entrance: widget.entrance,
          fill: _fill,
          filling: _filling,
          palette: palette,
          focused:
              _focused &&
              FocusManager.instance.highlightMode ==
                  FocusHighlightMode.traditional,
        ),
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
            spacing: Space.s12,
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

/// Keeps the ring in view while setup turns into Summary: it moves from its
/// place on one page to its place on the other.
class RingHero extends StatelessWidget {
  const RingHero({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) => HeroMode(
    enabled: !Motion.reduced(context),
    child: Hero(
      tag: 'ring',
      flightShuttleBuilder: (_, _, _, _, to) => Material(
        type: MaterialType.transparency,
        child: (to.widget as Hero).child,
      ),
      child: child,
    ),
  );
}

/// Paints the whole ring. Moving the bead repaints this and nothing else.
@visibleForTesting
class RingPainter extends CustomPainter {
  RingPainter({
    required this.days,
    required this.slots,
    required this.bead,
    required this.size,
    required this.palette,
    required this.focused,
    this.entrance,
    this.fill,
    this.filling,
  }) : super(repaint: Listenable.merge([bead, size, entrance, fill]));

  /// How far the day in [filling] is on its way from the mark it had before.
  final Animation<double>? fill;
  final ({int index, DayMark before})? filling;
  final List<DayMark> days;
  final int slots;
  final Animation<double> bead;
  final Animation<double> size;
  final Animation<double>? entrance;
  final Palette palette;
  final bool focused;

  @override
  void paint(Canvas canvas, Size area) {
    final p = palette;
    // 1 once the ring is the user's own.
    final entered = entrance?.value ?? 1;
    canvas
      ..translate(area.width / 2, area.height / 2)
      ..scale(area.width / RingSize.size);
    paintGroove(canvas, p.inset);

    final width = RingSize.petalWidth(slots);
    final petal = Rect.fromLTRB(
      -width / 2,
      -RingSize.petalOuter,
      width / 2,
      -RingSize.petalInner,
    );
    final turn = 2 * math.pi / slots;
    canvas.save();
    // Where the bead is, its petal stands out a little.
    final held = bead.value.round();
    for (final (index, day) in days.indexed) {
      final lift = index == held ? (size.value - 1).clamp(0.0, 0.1) * 40 : 0.0;
      final rect = petal.translate(0, -lift);
      final grown = _grown(index, entered);
      if (grown < 1) {
        if (grown > 0) _paintGrowing(canvas, rect, day, grown);
      } else if (filling case (index: final at, :final before)
          when at == index && fill!.value < 1) {
        _paintFilling(canvas, rect, before, day);
      } else {
        paintRingPetal(canvas, rect, day, p);
      }
      canvas.rotate(turn);
    }
    canvas.restore();

    if (focused) {
      canvas.drawCircle(
        Offset.zero,
        162,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 3
          ..color = p.ink,
      );
    }

    if (days.isEmpty) return;
    // The drop of the opening lands at the top first and becomes the bead.
    const landed = 0.4;
    final place =
        bead.value *
        Motion.easeOut.transform(
          ((entered - landed) / (1 - landed)).clamp(0.0, 1.0),
        );
    final angle = place * turn;
    final tone = days[place.round().clamp(0, days.length - 1)].tone;
    paintBead(
      canvas,
      Offset(math.sin(angle), -math.cos(angle)) * RingSize.middle,
      p,
      entered == 0
          ? p.period.fill
          : tone == null
          ? p.idle
          : p.tone(tone).fill,
      scale: size.value,
      opacity: (entered / landed).clamp(0.0, 1.0),
    );
  }

  /// How far a petal has come, from 0 to 1. Each starts a little after the one
  /// before it.
  double _grown(int index, double entered) {
    if (entered >= 1) return 1;
    const spread = 0.6;
    final start = index / slots * spread;
    return ((entered - start) / (1 - spread)).clamp(0.0, 1.0);
  }

  /// From its inner end outwards.
  void _paintGrowing(Canvas canvas, Rect rect, DayMark day, double grown) {
    final size = Motion.easeOut.transform(grown);
    canvas
      ..save()
      ..translate(0, rect.bottom)
      ..scale(0.6 + 0.4 * size, size)
      ..translate(0, -rect.bottom);
    paintRingPetal(canvas, rect, day, palette);
    canvas.restore();
  }

  /// A period rises from the inner end of its petal, and drains the same way.
  void _paintFilling(Canvas canvas, Rect rect, DayMark before, DayMark after) {
    final rises = after.tone == Tone.period && !after.estimate;
    final t = Motion.easeOut.transform(fill!.value);
    final full = rises ? t : 1 - t;
    paintRingPetal(canvas, rect, rises ? before : after, palette);
    canvas
      ..save()
      ..clipRect(
        Rect.fromLTRB(
          rect.left,
          rect.bottom - rect.height * full,
          rect.right,
          rect.bottom,
        ),
      );
    paintRingPetal(canvas, rect, rises ? after : before, palette);
    canvas.restore();
  }

  @override
  bool shouldRepaint(RingPainter old) =>
      old.filling != filling ||
      old.days != days ||
      old.entrance != entrance ||
      old.slots != slots ||
      old.palette != palette ||
      old.focused != focused;
}

/// The groove that the petals stand in, round the middle of [canvas].
void paintGroove(Canvas canvas, Color color) {
  Paint stroke(double width, Color color) => Paint()
    ..style = PaintingStyle.stroke
    ..strokeWidth = width
    ..color = color;
  canvas
    ..drawCircle(Offset.zero, RingSize.middle, stroke(RingSize.groove, color))
    ..drawCircle(Offset.zero, 158, stroke(2, const Color(0x122A0010)));
}

void paintBead(
  Canvas canvas,
  Offset at,
  Palette p,
  Color drop, {
  double scale = 1,
  double opacity = 1,
}) {
  final radius = RingSize.bead * scale;
  Color fade(Color color) => color.withValues(alpha: color.a * opacity);
  canvas
    ..drawCircle(
      at + const Offset(0, 5),
      radius,
      Paint()..color = fade(const Color(0x382A0010)),
    )
    ..drawCircle(at, radius, Paint()..color = fade(p.ink));
  final side = 31.2 * scale;
  paintGlyph(
    canvas,
    Glyphs.drop,
    Rect.fromLTWH(at.dx - side / 2, at.dy - side * 0.513, side, side),
    fade(drop),
  );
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
    final line = TypeScale.small;
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text(
          top,
          textAlign: TextAlign.center,
          style: line.copyWith(color: p.soft),
        ),
        // One line, also when large text puts it below the ring.
        FittedBox(
          fit: BoxFit.scaleDown,
          child: RollingText(value, style: TypeScale.number(44)),
        ),
        Text(
          unit,
          textAlign: TextAlign.center,
          style: line.copyWith(fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: Space.s4),
        // Keeps its line when empty, so the number stays in place.
        Text(
          note ?? '',
          textAlign: TextAlign.center,
          style: TypeScale.smallStrong.copyWith(
            color: tone == null ? p.soft : p.tone(tone!).text,
          ),
        ),
      ],
    );
  }
}
