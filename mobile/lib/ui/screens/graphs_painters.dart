// Drawings for the Trends tab, from the shapes in app/src/styles.
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:material_ui/material_ui.dart';

import '../theme.dart';

Paint _stroke(Color color, [double width = 1]) => Paint()
  ..style = PaintingStyle.stroke
  ..strokeWidth = width
  ..color = color;

void _drawDashed(
  Canvas canvas,
  Path path,
  Paint paint, {
  double dash = 3,
  double gap = 3,
}) {
  for (final metric in path.computeMetrics()) {
    for (var at = 0.0; at < metric.length; at += dash + gap) {
      canvas.drawPath(metric.extractPath(at, at + dash), paint);
    }
  }
}

Path _line(double from, double to, double y) => Path()
  ..moveTo(from, y)
  ..lineTo(to, y);

/// The two faint rings in the corner of a metric card.
class RingsPainter extends CustomPainter {
  const RingsPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final paint = _stroke(const Color(0x1A38292F));
    canvas.drawCircle(centre, size.width / 2 - 0.5, paint);
    _drawDashed(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: centre, radius: size.width / 2 - 18)),
      paint,
    );
  }

  @override
  bool shouldRepaint(RingsPainter old) => false;
}

/// Dashed lines at the top and middle of the cycle bars.
class BarGuidesPainter extends CustomPainter {
  const BarGuidesPainter(this.plotHeight);

  /// Height of the bar area, which sits at the bottom.
  final double plotHeight;

  @override
  void paint(Canvas canvas, Size size) {
    final top = size.height - plotHeight;
    for (final y in [top, top + plotHeight / 2]) {
      _drawDashed(
        canvas,
        _line(0, size.width, y),
        _stroke(const Color(0x14523941)),
      );
    }
  }

  @override
  bool shouldRepaint(BarGuidesPainter old) => old.plotHeight != plotHeight;
}

class FlowDropPainter extends CustomPainter {
  const FlowDropPainter(this.flow);
  final String flow;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final drop = RRect.fromRectAndCorners(
      rect,
      topLeft: const Radius.elliptical(9.8, 13),
      topRight: const Radius.elliptical(4.2, 6.7),
      bottomRight: const Radius.elliptical(8.7, 11.3),
      bottomLeft: const Radius.elliptical(5.3, 5),
    );
    canvas
      ..translate(rect.center.dx, rect.center.dy)
      ..rotate(42 * math.pi / 180)
      ..translate(-rect.center.dx, -rect.center.dy)
      ..drawRRect(
        drop,
        Paint()
          ..color = switch (flow) {
            'medium' => const Color(0xFFEC6F89),
            'heavy' => const Color(0xFFC84263),
            'clots' => const Color(0xFFBD3B60),
            _ => const Color(0xFFF29AAA),
          },
      );
    if (flow == 'clots') {
      canvas.drawCircle(
        Offset(size.width * 0.35, size.height * 0.38),
        3,
        Paint()..color = const Color(0xFF8D2F4D),
      );
    }
  }

  @override
  bool shouldRepaint(FlowDropPainter old) => old.flow != flow;
}

/// The two leaves beside the symptom list.
class BotanicalPainter extends CustomPainter {
  const BotanicalPainter();

  @override
  void paint(Canvas canvas, Size size) {
    const leaf = Rect.fromLTWH(-6.5, -11.5, 13, 23);
    final shape = RRect.fromRectAndCorners(
      leaf,
      topLeft: const Radius.elliptical(13, 23),
      bottomRight: const Radius.elliptical(13, 23),
    );
    for (final (x, mirror) in [(10.5, 1.0), (25.5, -1.0)]) {
      canvas
        ..save()
        ..translate(x, 16.5)
        ..scale(mirror, 1)
        ..rotate(-32 * math.pi / 180)
        ..drawRRect(shape, Paint()..color = AppColors.clay100)
        ..drawRRect(shape, _stroke(AppColors.clay200))
        ..restore();
    }
  }

  @override
  bool shouldRepaint(BotanicalPainter old) => false;
}

/// The small orbit beside an empty chart's text.
class OrbitPainter extends CustomPainter {
  const OrbitPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final centre = size.center(Offset.zero);
    final paint = _stroke(AppColors.rose300);
    canvas.drawCircle(centre, size.width / 2 - 0.5, paint);
    _drawDashed(
      canvas,
      Path()
        ..addOval(Rect.fromCircle(center: centre, radius: size.width / 2 - 9)),
      paint,
    );
    canvas.drawCircle(
      const Offset(22, 2),
      3,
      Paint()..color = AppColors.rose500,
    );
  }

  @override
  bool shouldRepaint(OrbitPainter old) => false;
}

class DashedBorderPainter extends CustomPainter {
  const DashedBorderPainter();

  @override
  void paint(Canvas canvas, Size size) => _drawDashed(
    canvas,
    Path()..addRRect(
      RRect.fromRectAndRadius(
        (Offset.zero & size).deflate(0.5),
        const Radius.circular(18),
      ),
    ),
    _stroke(AppColors.paper300),
  );

  @override
  bool shouldRepaint(DashedBorderPainter old) => false;
}

/// Temperature readings as a line, drawn in the original's 300×120 box.
class BbtPainter extends CustomPainter {
  const BbtPainter(this.values);
  final List<double> values;

  @override
  void paint(Canvas canvas, Size size) {
    final scale = math.min(size.width / 300, size.height / 120);
    canvas
      ..translate(
        (size.width - 300 * scale) / 2,
        (size.height - 120 * scale) / 2,
      )
      ..scale(scale);

    for (final y in [20.0, 61.0, 102.0]) {
      _drawDashed(
        canvas,
        _line(16, 284, y),
        _stroke(const Color(0x14523941)),
        gap: 4,
      );
    }

    final low = values.reduce(math.min) - 0.1;
    final high = values.reduce(math.max) + 0.1;
    final points = [
      for (final (index, value) in values.indexed)
        Offset(
          16 + index / (values.length - 1) * 268,
          102 - (value - low) / (high - low) * 82,
        ),
    ];
    final line = Path()..addPolygon(points, false);
    final area = Path()
      ..addPolygon([
        ...points,
        const Offset(284, 108),
        const Offset(16, 108),
      ], true);
    final bounds = area.getBounds();
    canvas
      ..drawPath(
        area,
        Paint()
          ..shader = ui.Gradient.linear(bounds.topCenter, bounds.bottomCenter, [
            AppColors.teal500.withValues(alpha: 0.24),
            AppColors.teal500.withValues(alpha: 0),
          ]),
      )
      ..drawPath(
        line.shift(const Offset(0, 4)),
        _stroke(const Color(0x1F2F8584), 2.4)
          ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3),
      )
      ..drawPath(
        line,
        _stroke(AppColors.teal600, 2.4)
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round,
      );

    for (final (index, point) in points.indexed) {
      final latest = index == points.length - 1;
      final radius = latest ? 4.5 : 2.8;
      canvas
        ..drawCircle(
          point,
          radius,
          Paint()..color = latest ? AppColors.teal500 : AppColors.paper50,
        )
        ..drawCircle(
          point,
          radius,
          latest
              ? _stroke(AppColors.paper50, 2.3)
              : _stroke(AppColors.teal500, 1.8),
        );
    }
  }

  @override
  bool shouldRepaint(BbtPainter old) => old.values != values;
}
