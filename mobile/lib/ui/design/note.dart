import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Says what a button did, at the bottom of the page, for as long as it takes
/// to read. A screen reader hears it too. Needs a Scaffold.
///
/// With [onUndo] it offers to take the action back, for 6 seconds.
void showNote(BuildContext context, String text, {VoidCallback? onUndo}) {
  final p = Palette.of(context);
  final words = text.split(' ').length;
  ScaffoldMessenger.of(context)
    ..clearSnackBars()
    ..showSnackBar(
      SnackBar(
        content: Text(text, style: TypeScale.small.copyWith(color: p.card)),
        backgroundColor: p.ink,
        behavior: SnackBarBehavior.floating,
        elevation: 0,
        margin: const EdgeInsets.all(Space.side),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s16,
        ),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Corner.card),
        ),
        action: onUndo == null
            ? null
            : SnackBarAction(
                label: 'Undo',
                textColor: p.card,
                onPressed: onUndo,
              ),
        // One with a button would stay for good otherwise.
        persist: false,
        duration: onUndo == null
            ? Duration(milliseconds: 2500 + words * 350)
            : const Duration(seconds: 6),
      ),
    );
}
