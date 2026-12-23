import 'package:material_ui/material_ui.dart';

import 'glyphs.dart';
import 'tokens.dart';

/// The tick of a choice. It draws itself when the choice is made, and is there
/// at once on a page that opens with it.
class DrawnTick extends StatelessWidget {
  const DrawnTick({
    super.key,
    required this.on,
    required this.size,
    required this.color,
  });
  final bool on;
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) => TweenAnimationBuilder(
    tween: Tween(end: on ? 1.0 : 0.0),
    duration: on ? Motion.time(context, Motion.quick) : Duration.zero,
    curve: Motion.easeOut,
    builder: (context, drawn, _) =>
        CustomPaint(size: Size.square(size), painter: _Tick(drawn, color)),
  );
}

class _Tick extends CustomPainter {
  const _Tick(this.drawn, this.color);
  final double drawn;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (drawn == 0) return;
    canvas.scale(size.width / 24);
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = Glyphs.check.strokeWidth
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    for (final line in glyphPath(Glyphs.check.stroke).computeMetrics()) {
      canvas.drawPath(line.extractPath(0, line.length * drawn), paint);
    }
  }

  @override
  bool shouldRepaint(_Tick old) => old.drawn != drawn || old.color != color;
}
