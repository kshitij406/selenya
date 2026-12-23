import 'package:material_ui/material_ui.dart';

import 'haptics.dart';

/// Reads a chart under the finger: the place it is over is picked, with a tick
/// for each new one. The places are equally wide.
class ChartDrag extends StatelessWidget {
  const ChartDrag({
    super.key,
    required this.count,
    required this.selected,
    required this.onSelect,
    required this.child,
    this.taps = false,
  });

  /// Takes taps too, where [child] has none of its own.
  final bool taps;
  final int count;
  final int? selected;

  /// Null leaves the chart as a picture.
  final ValueChanged<int>? onSelect;
  final Widget child;

  @override
  Widget build(BuildContext context) => onSelect == null || count < 2
      ? child
      : LayoutBuilder(
          builder: (context, constraints) {
            void at(Offset place) {
              final index = (place.dx / constraints.maxWidth * count)
                  .floor()
                  .clamp(0, count - 1);
              if (index == selected) return;
              Haptics.tick(context);
              onSelect!(index);
            }

            return GestureDetector(
              excludeFromSemantics: true,
              behavior: HitTestBehavior.opaque,
              onTapUp: taps ? (tap) => at(tap.localPosition) : null,
              onHorizontalDragStart: (drag) => at(drag.localPosition),
              onHorizontalDragUpdate: (drag) => at(drag.localPosition),
              child: child,
            );
          },
        );
}
