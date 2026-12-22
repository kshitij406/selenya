import 'package:flutter/widgets.dart';
import 'package:path_parsing/path_parsing.dart';

import '../theme.dart';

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

/// SVG path data from the original's inline icons, in a 24×24 box unless noted.
abstract final class IconPaths {
  static const today =
      'M12 3.5c4.8 0 8.5 3.9 8.5 8.5s-3.7 8.5-8.5 8.5S3.5 16.7 3.5 12 7.2 3.5 12 3.5Zm0 3.2c-2.8 1.2-4.2 3-4.2 5.3s1.4 4.1 4.2 5.3c2.8-1.2 4.2-3 4.2-5.3S14.8 7.9 12 6.7Z';
  static const insights =
      'M5 5.5c2.6-.5 4.9.1 7 1.8 2.1-1.7 4.4-2.3 7-1.8v13c-2.6-.5-4.9.1-7 1.8-2.1-1.7-4.4-2.3-7-1.8v-13ZM12 7.3v13';
  static const trends =
      'M4 19.5V14m5.3 5.5V8.7m5.4 10.8V11m5.3 8.5V5M3 19.5h18';
  static const settings = 'M4 7h9m4 0h3M4 17h3m4 0h9M13 4v6M7 14v6';
  static const close = 'm7 7 10 10M17 7 7 17';
  static const calendar =
      'M7.5 5.5h9a4 4 0 0 1 4 4v7a4 4 0 0 1-4 4h-9a4 4 0 0 1-4-4v-7a4 4 0 0 1 4-4ZM7.5 3.5v4M16.5 3.5v4M3.5 10h17M8 14h.01M12 14h.01M16 14h.01M8 17.5h.01M12 17.5h.01';

  // Drawn in a 40×40 box.
  static const drop =
      'M20 6c4.7 6.3 9.3 11.3 9.3 17.2A9.3 9.3 0 0 1 20 32.5a9.3 9.3 0 0 1-9.3-9.3C10.7 17.3 15.3 12.3 20 6Z';
  static const pencil = 'm23.2 15.3 2.9 2.9-8.9 8.9-4.1 1.2 1.2-4.1 8.9-8.9Z';
  static const plus = 'M20 10v20M10 20h20';
  static const heart =
      'M20 31.5S8.5 25 8.5 16.8c0-4.6 5.7-7.4 9-4.1L20 15l2.5-2.3c3.3-3.3 9 .5 9 4.1C31.5 25 20 31.5 20 31.5Z';
}

/// A decorative line icon. Label the button that holds it, not the icon.
class LineIcon extends StatelessWidget {
  const LineIcon(
    this.data, {
    super.key,
    this.size = 22,
    this.strokeWidth = 1.55,
    this.box = 24,
    this.color,
  });
  final String data;
  final double size;

  /// Width of the square the path was drawn in.
  final double box;
  final double strokeWidth;

  /// Defaults to the surrounding [IconTheme].
  final Color? color;

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: Size.square(size),
    painter: _LineIconPainter(
      data,
      strokeWidth,
      box,
      color ?? IconTheme.of(context).color ?? AppColors.ink,
    ),
  );
}

class _LineIconPainter extends CustomPainter {
  _LineIconPainter(this.data, this.strokeWidth, this.box, this.color);
  final String data;
  final double box;
  final double strokeWidth;
  final Color color;
  static final Map<String, Path> _parsed = {};

  @override
  void paint(Canvas canvas, Size size) {
    final path = _parsed.putIfAbsent(data, () => _parsePath(data));
    canvas
      ..scale(size.width / box)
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

/// The Selenya logo in its light and dark page colours: a waxing moon holding a drop.
/// From docs/logo. Do not recolour, rotate or fade it, and leave clear space
/// of at least the drop's width around it.
class SelenyaMark extends StatelessWidget {
  const SelenyaMark({super.key, this.size = 32, this.label});
  final double size;

  /// Spoken name. Leave out where the mark is only decoration.
  final String? label;

  @override
  Widget build(BuildContext context) => Semantics(
    image: label != null,
    label: label,
    child: CustomPaint(size: Size.square(size), painter: _MarkPainter()),
  );
}

class _MarkPainter extends CustomPainter {
  _MarkPainter() : _dark = AppColors.brightness == Brightness.dark;
  final bool _dark;
  static final _moon = _parsePath(
    'M48.932 13.867A34 34 0 1 0 85.034 56.891A1.5 1.5 0 0 0 82.477 55.480'
    'A25.6 25.6 0 1 1 49.878 16.630A1.5 1.5 0 0 0 48.932 13.867Z',
  );
  static final _drop = _parsePath(
    'M63.747 22.863C69.248 29.904 73.465 34.128 73.465 41.787'
    'A10.9 10.9 0 0 1 51.665 41.787C51.665 34.128 55.882 29.904 61.383 22.863'
    'A1.5 1.5 0 0 1 63.747 22.863Z',
  );

  @override
  void paint(Canvas canvas, Size size) => canvas
    ..scale(size.width / 100)
    ..drawPath(
      _moon,
      Paint()
        ..color = _dark ? const Color(0xFFFFF1F4) : const Color(0xFF3A1230),
    )
    ..drawPath(
      _drop,
      Paint()
        ..color = _dark ? const Color(0xFFFF4468) : const Color(0xFFD9143F),
    );

  @override
  bool shouldRepaint(_MarkPainter old) => old._dark != _dark;
}

Path _parsePath(String data) {
  final proxy = _FlutterPath();
  writeSvgPathDataToPath(data, proxy);
  return proxy.path;
}
