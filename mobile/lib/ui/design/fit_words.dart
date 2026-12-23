import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

/// Text over several lines whose longest word always fits. With very large
/// text on a small phone it shrinks a little instead of breaking a word.
/// Measures its room, so it may not stand inside an intrinsic size.
class FitWords extends StatelessWidget {
  const FitWords(this.text, {super.key, this.style, this.textAlign});
  final String text;
  final TextStyle? style;
  final TextAlign? textAlign;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, constraints) {
      final whole = DefaultTextStyle.of(context).style.merge(style);
      final scaler = MediaQuery.textScalerOf(context);
      var widest = 0.0;
      for (final word in text.split(RegExp(r'\s+'))) {
        final painter = TextPainter(
          text: TextSpan(text: word, style: whole),
          textDirection: Directionality.of(context),
          textScaler: scaler,
        )..layout();
        widest = math.max(widest, painter.width);
        painter.dispose();
      }
      final room = constraints.maxWidth - 1;
      return Text(
        text,
        textAlign: textAlign,
        style: style,
        textScaler: widest <= room
            ? null
            : TextScaler.linear(
                scaler.scale(whole.fontSize!) / whole.fontSize! * room / widest,
              ),
      );
    },
  );
}
