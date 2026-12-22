import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

class _FlutterPath extends PathProxy {
  final path = Path();
  @override
  void close() => path.close();
  @override
  void cubicTo(double a, double b, double c, double d, double e, double f) =>
      path.cubicTo(a, b, c, d, e, f);
  @override
  void lineTo(double x, double y) => path.lineTo(x, y);
  @override
  void moveTo(double x, double y) => path.moveTo(x, y);
}

/// SVG path data in a 24×24 box, as the original's inline icons.
abstract final class IconPaths {
  static const today =
      'M12 3.5c4.8 0 8.5 3.9 8.5 8.5s-3.7 8.5-8.5 8.5S3.5 16.7 3.5 12 7.2 3.5 12 3.5Zm0 3.2c-2.8 1.2-4.2 3-4.2 5.3s1.4 4.1 4.2 5.3c2.8-1.2 4.2-3 4.2-5.3S14.8 7.9 12 6.7Z';
  static const insights =
      'M5 5.5c2.6-.5 4.9.1 7 1.8 2.1-1.7 4.4-2.3 7-1.8v13c-2.6-.5-4.9.1-7 1.8-2.1-1.7-4.4-2.3-7-1.8v-13ZM12 7.3v13';
  static const trends =
      'M4 19.5V14m5.3 5.5V8.7m5.4 10.8V11m5.3 8.5V5M3 19.5h18';
  static const settings = 'M4 7h9m4 0h3M4 17h3m4 0h9M13 4v6M7 14v6';
  static const close = 'm7 7 10 10M17 7 7 17';
}

/// A decorative line icon. Label the button that holds it, not the icon.
class LineIcon extends StatelessWidget {
  const LineIcon(
    this.data, {
    super.key,
    this.size = 22,
    this.strokeWidth = 1.55,
    this.color,
  });
  final String data;
  final double size;
  final double strokeWidth;

  /// Defaults to the surrounding [IconTheme].
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _LineIconPainter(
      data,
      strokeWidth,
      color ?? IconTheme.of(context).color ?? const Color(0xFF38292F),
    ),
  );
}

class _LineIconPainter extends CustomPainter {
  _LineIconPainter(this.data, this.strokeWidth, this.color);
  final String data;
  final double strokeWidth;
  final Color color;
  static final Map<String, Path> _parsed = {};

  @override
  void paint(Canvas canvas, Size size) {
    final path = _parsed.putIfAbsent(data, () {
      final proxy = _FlutterPath();
      writeSvgPathDataToPath(data, proxy);
      return proxy.path;
    });
    canvas
      ..scale(size.width / 24)
      ..drawPath(
        path,
        Paint()
          ..style = PaintingStyle.stroke
          ..strokeWidth = strokeWidth
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round
          ..color = color,
      );
  }

  @override
  bool shouldRepaint(_LineIconPainter old) =>
      old.data != data || old.color != color || old.strokeWidth != strokeWidth;
}

/// The brand mark: a ring of eight moon phases around a centre dot.
class SelenyaMark extends StatelessWidget {
  const SelenyaMark({
    super.key,
    this.size = 32,
    this.color = const Color(0xFFD64B68),
    this.label,
  });
  final double size;
  final Color color;

  /// Spoken name. Leave out where the mark is only decoration.
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    image: label != null,
    label: label,
    child: CustomPaint(size: Size.square(size), painter: _MarkPainter(color)),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter(this.color);
  final Color color;

  /// Lit width of each dot; the fifth, at the bottom of the ring, is full.
  static const _phases = [0.95, 2.92, 4.7, 6.73, 9.4];

  @override
  void paint(Canvas canvas, Size size) {
    const radius = 4.7;
    final fill = Paint()..color = color;
    final outline = Paint()
      ..color = color.withValues(alpha: color.a * 0.35)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 0.6;
    canvas
      ..scale(size.width / 64)
      ..translate(32, 32)
      ..drawCircle(Offset.zero, 3.3, fill);
    for (var i = 0; i < 8; i++) {
      canvas
        ..save()
        ..rotate(i * math.pi / 4)
        ..translate(0, -21)
        ..drawCircle(Offset.zero, radius, outline)
        ..clipRect(
          Rect.fromLTWH(
            -radius,
            -radius,
            _phases[i <= 4 ? i : 8 - i],
            radius * 2,
          ),
        )
        ..drawCircle(Offset.zero, radius, fill)
        ..restore();
    }
  }

  @override
  bool shouldRepaint(_MarkPainter old) => old.color != color;
}
