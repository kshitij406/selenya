import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

double contrastOf(Color a, Color b) {
  final x = a.computeLuminance(), y = b.computeLuminance();
  return x > y ? (x + 0.05) / (y + 0.05) : (y + 0.05) / (x + 0.05);
}

Color? _fillOf(Widget widget) {
  Color? of(Decoration? decoration) => switch (decoration) {
    BoxDecoration(:final color) => color,
    ShapeDecoration(:final color) => color,
    _ => null,
  };
  return switch (widget) {
    ColoredBox(:final color) => color,
    DecoratedBox(:final decoration, position: DecorationPosition.background) =>
      of(decoration),
    Ink(:final decoration) => of(decoration),
    Material(:final color, type: != MaterialType.transparency) => color,
    _ => null,
  };
}

/// What is behind [element], with see-through layers mixed in.
Color _behind(Element element) {
  final layers = <Color>[];
  element.visitAncestorElements((ancestor) {
    final fill = _fillOf(ancestor.widget);
    if (fill == null || fill.a == 0) return true;
    layers.add(fill);
    return fill.a < 1;
  });
  return layers.reversed.fold(
    const Color(0xFFFFFFFF),
    (below, layer) => Color.alphaBlend(layer, below),
  );
}

/// Every text on screen whose colour is too close to what is behind it. Text
/// over a painter or a picture is compared with the nearest plain colour.
List<String> unreadableTexts(WidgetTester tester) {
  final low = <String>[];
  for (final element in find.byType(RichText).evaluate()) {
    final behind = _behind(element);
    (element.renderObject! as RenderParagraph).text.visitChildren((span) {
      if (span is! TextSpan || (span.text ?? '').trim().isEmpty) return true;
      final color = span.style?.color;
      if (color == null) return true;
      final contrast = contrastOf(Color.alphaBlend(color, behind), behind);
      if (contrast < 4.5) {
        low.add('"${span.text}" ${contrast.toStringAsFixed(2)}');
      }
      return true;
    });
  }
  return low;
}
