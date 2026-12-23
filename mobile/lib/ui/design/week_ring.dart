// The ring of a pregnancy: one petal for each of 40 weeks.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'glyphs.dart';
import 'opening.dart';
import 'tokens.dart';

/// Petals of the weeks that are complete are solid. The bead stays on the week
/// that has begun, and nothing moves.
class WeekRing extends StatelessWidget {
  const WeekRing({
    super.key,
    required this.weeks,
    required this.centre,
    this.maxSize = 360,
    this.entrance,
  });

  /// Completed weeks. More than 40 fills the ring.
  final int weeks;

  /// The answer in the middle. Goes below the ring when the text is large.
  final Widget centre;
  final double maxSize;

  /// Fills the weeks one after the other, once.
  final Animation<double>? entrance;

  static const total = 40;

  @override
  Widget build(BuildContext context) {
    final below = TypeScale.isLarge(context);
    return LayoutBuilder(
      builder: (context, constraints) {
        final size = math.min(constraints.maxWidth, maxSize);
        final ring = Semantics(
          image: true,
          label: '$weeks of $total weeks',
          child: OpeningPlace.ring(
            child: CustomPaint(
              size: Size.square(size),
              painter: _WeekPainter(weeks, Palette.of(context), entrance),
            ),
          ),
        );
        if (below) {
          return Column(spacing: Space.s12, children: [ring, centre]);
        }
        return Center(
          heightFactor: 1,
          child: Stack(
            alignment: Alignment.center,
            children: [
              ring,
              SizedBox(
                width: size * 0.52,
                height: size * 0.5,
                child: FittedBox(fit: BoxFit.scaleDown, child: centre),
              ),
            ],
          ),
        );
      },
    );
  }
}

/// "12", "weeks, 2 days", "Due 4 July".
class WeekRingCentre extends StatelessWidget {
  const WeekRingCentre({
    super.key,
    required this.value,
    required this.unit,
    required this.note,
  });
  final String value;
  final String unit;
  final String note;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      Text(value, style: TypeScale.number(44)),
      Text(unit, textAlign: TextAlign.center, style: TypeScale.heading),
      const SizedBox(height: Space.s4),
      Text(
        note,
        textAlign: TextAlign.center,
        style: TypeScale.small.copyWith(color: Palette.of(context).soft),
      ),
    ],
  );
}

class _WeekPainter extends CustomPainter {
  _WeekPainter(this.weeks, this.p, this.entrance) : super(repaint: entrance);
  final int weeks;
  final Animation<double>? entrance;
  final Palette p;

  @override
  void paint(Canvas canvas, Size size) {
    const turn = 2 * math.pi / WeekRing.total;
    final shown = weeks * Motion.easeOut.transform(entrance?.value ?? 1);
    final petal = RRect.fromRectAndRadius(
      const Rect.fromLTWH(-6.5, -152, 13, 46),
      const Radius.circular(6.5),
    );
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / 322)
      ..drawCircle(
        Offset.zero,
        129,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = 60
          ..color = p.inset,
      )
      ..save();
    for (var week = 0; week < WeekRing.total; week++) {
      canvas
        ..drawRRect(
          petal,
          Paint()
            ..color = Color.lerp(
              p.idle.withValues(alpha: 0.7),
              p.period.fill,
              (shown - week).clamp(0.0, 1.0),
            )!,
        )
        ..rotate(turn);
    }
    canvas.restore();
    final angle = math.min(shown, WeekRing.total - 1) * turn;
    final at = Offset(math.sin(angle), -math.cos(angle)) * 129;
    canvas
      ..drawCircle(
        at + const Offset(0, 5),
        26,
        Paint()..color = const Color(0x332A0010),
      )
      ..drawCircle(at, 26, Paint()..color = p.ink);
    paintGlyph(
      canvas,
      Glyphs.heart,
      Rect.fromLTWH(at.dx - 13, at.dy - 12.5, 26, 26),
      p.period.fill,
    );
  }

  @override
  bool shouldRepaint(_WeekPainter old) =>
      old.weeks != weeks || old.p != p || old.entrance != entrance;
}
