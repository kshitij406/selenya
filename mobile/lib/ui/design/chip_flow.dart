// Chips in rows that end at both sides of the card.
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Puts chips after each other and starts a new row when one is full. The
/// chips of a row share what is left of it, so both sides line up. A last row
/// that would have to grow too much stands in the middle instead.
class ChipFlow extends StatelessWidget {
  const ChipFlow({super.key, required this.children});
  final List<Widget> children;

  /// Whether a button here takes the width it is given.
  static bool fills(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Fills>() != null;

  @override
  Widget build(BuildContext context) =>
      _Fills(child: _Flow(children: children));
}

class _Fills extends InheritedWidget {
  const _Fills({required super.child});
  @override
  bool updateShouldNotify(_Fills old) => false;
}

class _Flow extends MultiChildRenderObjectWidget {
  const _Flow({required super.children});
  @override
  _RenderFlow createRenderObject(BuildContext context) => _RenderFlow();
}

class _Place extends ContainerBoxParentData<RenderBox> {}

class _RenderFlow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _Place>,
        RenderBoxContainerDefaultsMixin<RenderBox, _Place> {
  static const _gap = Space.s8;

  /// The most that a last row may grow.
  static const _most = 1.35;

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _Place) child.parentData = _Place();
  }

  /// Rows of chips, each with its width and where it starts.
  List<List<(RenderBox, double, double)>> _rows(double max) {
    final rows = <List<(RenderBox, double)>>[];
    var used = double.infinity;
    for (final child in getChildrenAsList()) {
      final width = math.min(
        max,
        child.getMaxIntrinsicWidth(double.infinity).ceilToDouble(),
      );
      if (used + _gap + width > max) {
        rows.add([]);
        used = -_gap;
      }
      rows.last.add((child, width));
      used += _gap + width;
    }
    // One under the other they are all as wide as the card.
    final stacked = rows.length > 1 && rows.every((row) => row.length == 1);
    return [
      for (final (index, row) in rows.indexed)
        () {
          final gaps = _gap * (row.length - 1);
          final wide = row.fold(0.0, (sum, chip) => sum + chip.$2);
          final left = max - gaps - wide;
          final grows =
              stacked ||
              index < rows.length - 1 ||
              (max - gaps) / wide <= _most;
          final more = grows ? left / row.length : 0.0;
          var x = grows ? 0.0 : left / 2;
          return [
            for (final (child, width) in row)
              () {
                final place = (child, x, width + more);
                x += width + more + _gap;
                return place;
              }(),
          ];
        }(),
    ];
  }

  double _height(double max) {
    var y = 0.0;
    for (final row in _rows(max)) {
      y +=
          (y == 0 ? 0 : _gap) +
          row.fold(
            0.0,
            (most, chip) => math.max(
              most,
              chip.$1
                  .getDryLayout(BoxConstraints.tightFor(width: chip.$3))
                  .height,
            ),
          );
    }
    return y;
  }

  double get _widest => getChildrenAsList().fold(
    0,
    (most, child) =>
        math.max(most, child.getMaxIntrinsicWidth(double.infinity)),
  );

  @override
  double computeMinIntrinsicWidth(double height) => _widest;
  @override
  double computeMaxIntrinsicWidth(double height) => getChildrenAsList().fold(
    -_gap,
    (sum, child) => sum + _gap + child.getMaxIntrinsicWidth(double.infinity),
  );
  @override
  double computeMinIntrinsicHeight(double width) => _height(width);
  @override
  double computeMaxIntrinsicHeight(double width) => _height(width);

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(constraints.maxWidth, _height(constraints.maxWidth)),
  );

  @override
  void performLayout() {
    final max = constraints.maxWidth;
    var y = 0.0;
    for (final row in _rows(max)) {
      var tall = 0.0;
      for (final (child, _, width) in row) {
        child.layout(
          BoxConstraints.tightFor(width: width),
          parentUsesSize: true,
        );
        tall = math.max(tall, child.size.height);
      }
      for (final (child, x, _) in row) {
        (child.parentData! as _Place).offset = Offset(
          x,
          y + (tall - child.size.height) / 2,
        );
      }
      y += tall + _gap;
    }
    size = constraints.constrain(Size(max, math.max(0, y - _gap)));
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);
  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
