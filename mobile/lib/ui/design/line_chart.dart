import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Readings over time as dots on a line, the oldest first. The latest is
/// larger. Neutral, because a temperature alone says nothing about fertility.
class LineChart extends StatelessWidget {
  const LineChart(
    this.values, {
    super.key,
    required this.description,
    this.height = 110,
  });
  final List<double> values;

  /// The first, last, lowest and highest value in words, for a screen reader.
  final String description;
  final double height;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      image: true,
      label: description,
      child: CustomPaint(
        size: Size(double.infinity, height),
        painter: _LinePainter(values, line: p.idle, dot: p.soft, last: p.ink),
      ),
    );
  }
}

class _LinePainter extends CustomPainter {
  const _LinePainter(
    this.values, {
    required this.line,
    required this.dot,
    required this.last,
  });
  final List<double> values;
  final Color line;
  final Color dot;
  final Color last;

  static const _edge = 9.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    final top = values.reduce(math.max);
    final bottom = values.reduce(math.min);
    // A small spread stays small, so noise does not look like a change.
    final spread = math.max(top - bottom, 0.4);
    final middle = (top + bottom) / 2;
    final points = [
      for (final (index, value) in values.indexed)
        Offset(
          values.length == 1
              ? size.width / 2
              : _edge + (size.width - 2 * _edge) * index / (values.length - 1),
          size.height / 2 -
              (value - middle) / spread * (size.height - 2 * _edge),
        ),
    ];
    canvas.drawPath(
      Path()..addPolygon(points, false),
      Paint()
        ..color = line
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    for (final (index, point) in points.indexed) {
      final latest = index == points.length - 1;
      canvas.drawCircle(
        point,
        latest
            ? 7.5
            : values.length > 16
            ? 3.5
            : 5,
        Paint()..color = latest ? last : dot,
      );
    }
  }

  @override
  bool shouldRepaint(_LinePainter old) =>
      old.values != values || old.last != last;
}
