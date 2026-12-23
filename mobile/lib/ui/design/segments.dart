import 'package:material_ui/material_ui.dart';

import 'haptics.dart';
import 'tappable.dart';
import 'tokens.dart';

/// Two to four views of the same thing side by side. The chosen one is dark.
/// With large text the choices go below each other.
class Segments<T> extends StatelessWidget {
  const Segments({
    super.key,
    required this.values,
    required this.selected,
    required this.onSelect,
    this.label,
    this.onCard = false,
  });

  /// Each value with its words.
  final Map<T, String> values;
  final T selected;

  /// Null turns the whole control off.
  final ValueChanged<T>? onSelect;

  /// What is being chosen, for a screen reader.
  final String? label;

  /// Inside a card the groove is darker than the card.
  final bool onCard;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final large = TypeScale.isLarge(context);
    final parts = [
      for (final MapEntry(key: value, value: words) in values.entries)
        _part(context, p, value, words, large: large),
    ];
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: label,
      child: Container(
        padding: const EdgeInsets.all(Space.s4),
        decoration: BoxDecoration(
          color: onCard ? p.inset : p.card,
          borderRadius: BorderRadius.circular(Corner.round),
        ),
        child: large
            ? Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: parts,
              )
            : Row(children: [for (final part in parts) Expanded(child: part)]),
      ),
    );
  }

  Widget _part(
    BuildContext context,
    Palette p,
    T value,
    String words, {
    required bool large,
  }) {
    final on = value == selected;
    return Tappable(
      selected: on,
      focusRadius: Corner.round,
      onTap: onSelect == null
          ? null
          : () {
              if (!on) Haptics.tick(context);
              onSelect!(value);
            },
      child: Container(
        width: double.infinity,
        constraints: BoxConstraints(minHeight: Space.smallButton),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s8,
          vertical: Space.s8,
        ),
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: on ? p.ink : null,
          borderRadius: BorderRadius.circular(Corner.round),
        ),
        child: Text(
          words,
          textAlign: TextAlign.center,
          style: TypeScale.smallStrong.copyWith(
            color: on
                ? p.card
                : onSelect == null
                ? p.soft
                : p.ink,
          ),
        ),
      ),
    );
  }
}
