// Petals side by side that compare amounts, such as the length of cycles.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tappable.dart';
import 'tokens.dart';

@immutable
class ChartPetal {
  const ChartPetal({
    required this.value,
    required this.label,
    required this.description,
    this.estimate = false,
  });
  final num value;

  /// Under the petal, such as "Jun".
  final String label;

  /// Both in words, for a screen reader: "June, 31 days".
  final String description;

  /// Hollow, because it was not logged.
  final bool estimate;
}

/// A row of petals. A tap picks one, and a second tap lets it go.
///
/// The petals start at zero only with [fromZero]. Without it small differences
/// are easier to see, so always give the numbers in words too.
class PetalChart extends StatelessWidget {
  const PetalChart({
    super.key,
    required this.petals,
    required this.tone,
    this.selected,
    this.onSelect,
    this.band,
    this.fromZero = false,
    this.height = 133,
  });

  /// The oldest first.
  final List<ChartPetal> petals;
  final Tone tone;
  final int? selected;
  final ValueChanged<int?>? onSelect;

  /// Lowest and highest usual value, drawn behind the petals.
  final (num, num)? band;
  final bool fromZero;

  /// Of the tallest petal.
  final double height;

  static const _low = 0.55;

  @override
  Widget build(BuildContext context) {
    if (petals.isEmpty) return const SizedBox.shrink();
    final p = Palette.of(context);
    final colors = p.tone(tone);
    final values = [for (final petal in petals) petal.value];
    final top = math.max(values.reduce(math.max), band?.$2 ?? 0);
    final bottom = math.min(values.reduce(math.min), band?.$1 ?? top);
    // A small spread stays small, so one day never looks like a big change.
    final spread = math.max(top - bottom, 4);
    double tall(num value) => fromZero
        ? height * (top == 0 ? 0 : value / top)
        : height * (_low + (1 - _low) * (1 - (top - value) / spread));
    final many = petals.length > 8;
    final width = many
        ? 16.0
        : petals.length > 4
        ? 30.0
        : 46.0;
    return Stack(
      children: [
        if (band case (final low, final high))
          Positioned(
            left: 0,
            right: 0,
            top: height - tall(high),
            // A band without a height would not be seen.
            height: math.max(8, tall(high) - tall(low)),
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: p.inset,
                borderRadius: BorderRadius.circular(14),
              ),
            ),
          ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, petal) in petals.indexed)
              Expanded(
                child: Tappable(
                  label: petal.description,
                  selected: onSelect == null ? null : index == selected,
                  focusRadius: 14,
                  onTap: onSelect == null
                      ? null
                      : () => onSelect!(index == selected ? null : index),
                  child: Column(
                    spacing: 7,
                    children: [
                      SizedBox(
                        height: height,
                        child: Align(
                          alignment: Alignment.bottomCenter,
                          child: AnimatedContainer(
                            duration: Motion.of(context, Motion.level),
                            curve: Motion.easeOut,
                            width: width,
                            height: math.max(width, tall(petal.value)),
                            decoration: BoxDecoration(
                              color:
                                  petal.estimate ||
                                      selected != null && selected != index
                                  ? colors.tint
                                  : colors.fill,
                              border: petal.estimate
                                  ? Border.all(color: colors.fill, width: 2)
                                  : null,
                              borderRadius: BorderRadius.circular(width / 2),
                            ),
                          ),
                        ),
                      ),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          petal.label,
                          maxLines: 1,
                          style: TypeScale.caption.copyWith(
                            fontSize: many ? 12 : 14,
                            fontWeight: index == selected
                                ? FontWeight.w700
                                : FontWeight.w500,
                            color: index == selected ? p.ink : p.soft,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

/// What the band behind the petals means.
class BandLegend extends StatelessWidget {
  const BandLegend(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Row(
      spacing: 8,
      children: [
        Container(
          width: 26,
          height: 14,
          decoration: BoxDecoration(
            color: p.inset,
            borderRadius: BorderRadius.circular(7),
          ),
        ),
        Expanded(
          child: Text(text, style: TypeScale.small.copyWith(color: p.soft)),
        ),
      ],
    );
  }
}
