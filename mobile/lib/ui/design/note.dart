import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Says what a button did, at the bottom of the page, for as long as it takes
/// to read. A screen reader hears it too. Needs a Scaffold.
void showNote(BuildContext context, String text) {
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
        duration: Duration(milliseconds: 2500 + words * 350),
      ),
    );
}
