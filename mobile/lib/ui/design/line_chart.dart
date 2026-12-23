import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'chart_drag.dart';
import 'haptics.dart';
import 'tokens.dart';

/// Readings over time as dots on a line, the oldest first. The latest is
/// larger. Neutral, because a temperature alone says nothing about fertility.
///
/// With [read] a finger along the line, or a tap, picks a reading and says it
/// below.
class LineChart extends StatefulWidget {
  const LineChart(
    this.values, {
    super.key,
    required this.description,
    this.height = 110,
    this.read,
    this.below,
  });
  final List<double> values;

  /// The first, last, lowest and highest value in words, for a screen reader.
  final String description;
  final double height;

  /// One reading in words, such as "36.50 °C, 3 June".
  final String Function(int index)? read;

  /// Right under the line, such as its first and last day.
  final Widget? below;

  @override
  State<LineChart> createState() => _LineChartState();
}

class _LineChartState extends State<LineChart> {
  int? _picked;

  @override
  void didUpdateWidget(LineChart old) {
    super.didUpdateWidget(old);
    if (old.values.length != widget.values.length) _picked = null;
  }

  void _pick(int index) {
    if (index == _picked) return;
    setState(() => _picked = index);
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final read = widget.values.length < 2 ? null : widget.read;
    final picked = _picked;
    final chart = CustomPaint(
      size: Size(double.infinity, widget.height),
      painter: _LinePainter(
        widget.values,
        line: p.idle,
        dot: p.soft,
        last: p.ink,
        picked: picked,
      ),
    );
    if (read == null) {
      final picture = Semantics(
        image: true,
        label: widget.description,
        child: chart,
      );
      return widget.below == null
          ? picture
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s8,
              children: [picture, widget.below!],
            );
    }
    final last = widget.values.length - 1;
    final at = picked ?? last;
    void step(int index) {
      Haptics.tick(context);
      _pick(index);
    }

    return Semantics(
      container: true,
      slider: true,
      label: widget.description,
      value: read(at),
      increasedValue: at < last ? read(at + 1) : null,
      decreasedValue: at > 0 ? read(at - 1) : null,
      onIncrease: at < last ? () => step(at + 1) : null,
      onDecrease: at > 0 ? () => step(at - 1) : null,
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          ChartDrag(
            count: last + 1,
            selected: picked,
            taps: true,
            onSelect: _pick,
            child: chart,
          ),
          ?widget.below,
          Text(
            picked == null ? 'Drag along the line to read a day' : read(picked),
            textAlign: TextAlign.center,
            style: TypeScale.small.copyWith(
              color: picked == null ? p.soft : p.ink,
            ),
          ),
        ],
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
    this.picked,
  });
  final int? picked;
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
      final latest = index == (picked ?? points.length - 1);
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
      old.values != values || old.last != last || old.picked != picked;
}
