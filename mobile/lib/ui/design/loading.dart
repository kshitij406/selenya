import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'mark.dart';
import 'tokens.dart';

/// The quiet full-page wait state.
class LoadingPage extends StatelessWidget {
  const LoadingPage({super.key, required this.label, this.visible = false});
  final String label;

  /// Shows [label] as well. Otherwise only screen readers get it.
  final bool visible;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Semantics(
      label: visible ? null : label,
      child: PageBackground(
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            spacing: Space.s16,
            children: [
              const SelenyaMark(size: 64),
              if (visible)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: Space.s32),
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    // There is no Material above this page to do it.
                    style: TypeScale.body.copyWith(
                      color: p.soft,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
