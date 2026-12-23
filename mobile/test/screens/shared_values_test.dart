// Every screen uses the shared spacing, corners and text of ui/design/tokens.
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/design/card.dart';
import 'package:selenya/ui/design/glyphs.dart';
import 'package:selenya/ui/design/tappable.dart';
import 'package:selenya/ui/design/tokens.dart';

import '../support/app.dart';
import 'every_screen.dart';

String _style(TextStyle style) =>
    '${style.fontSize}/${(style.fontSize! * (style.height ?? 0)).round()} '
    '${(style.letterSpacing ?? double.nan).toStringAsFixed(2)}';

/// What is wrong on the screen that is on show.
List<String> _faults(WidgetTester tester) {
  final faults = <String>{};
  final width = tester.view.physicalSize.width / tester.view.devicePixelRatio;
  final styles = {
    for (final style in TypeScale.all) _style(style),
    for (final size in TypeScale.numbers.keys) _style(TypeScale.number(size)),
  };
  for (final text in tester.renderObjectList<RenderParagraph>(
    find.byType(RichText),
  )) {
    text.text.visitChildren((span) {
      if (span is TextSpan && (span.text ?? '').trim().isNotEmpty) {
        final style = span.style!;
        if (!styles.contains(_style(style))) {
          faults.add('text ${_style(style)}: "${span.text}"');
        }
      }
      return true;
    });
  }

  for (final card in find.byType(DesignCard).evaluate()) {
    final box = card.renderObject! as RenderBox;
    if (!box.attached || box.size.isEmpty) continue;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    final name = (card.widget as DesignCard).title ?? 'without a title';
    final paired =
        card.findAncestorWidgetOfExactType<CardPair>() != null &&
        rect.width < width / 2;
    if (rect.left != Space.side && !(paired && rect.left > width / 2) ||
        rect.right != width - Space.side &&
            !(paired && rect.right < width / 2)) {
      faults.add('card "$name" from ${rect.left} to ${width - rect.right}');
    }
    // What can be seen, not the empty room of a row.
    var top = double.infinity, left = double.infinity, right = 0.0;
    var bottom = 0.0;
    void visit(Element element) {
      final widget = element.widget;
      if (widget is RichText ||
          widget is GlyphIcon ||
          widget is TextField ||
          widget is RawImage ||
          widget is DecoratedBox && widget.decoration is! BoxDecoration ||
          widget is DecoratedBox &&
              (widget.decoration as BoxDecoration).color != null ||
          widget is CustomPaint && widget.painter != null) {
        final part = element.renderObject! as RenderBox;
        if (part.attached && part.hasSize && !part.size.isEmpty) {
          final seen = MatrixUtils.transformRect(
            part.getTransformTo(box),
            Offset.zero & part.size,
          );
          if (seen.top < top) top = seen.top;
          if (seen.left < left) left = seen.left;
          if (seen.right > right) right = seen.right;
          if (seen.bottom > bottom) bottom = seen.bottom;
        }
      }
      element.visitChildren(visit);
    }

    // The first one is the card itself.
    var first = true;
    void inside(Element element) {
      if (first && element.widget is DecoratedBox) {
        first = false;
        element.visitChildren(visit);
      } else {
        element.visitChildren(inside);
      }
    }

    card.visitChildren(inside);
    // A date in the middle of its column: the column is what lines up.
    for (final button
        in find
            .descendant(
              of: find.byWidget(card.widget),
              matching: find.byType(Tappable),
            )
            .evaluate()) {
      final part = button.renderObject! as RenderBox;
      final at = part.localToGlobal(Offset.zero, ancestor: box);
      if (at.dx < left) left = at.dx;
    }
    if (left.isInfinite) continue;
    // A row of one line, or a chip with its room for the finger on Android,
    // is a point or two taller than what shows.
    bool near(double value) => (value - Space.card).abs() < 2.01;
    if (!near(top) || !near(left) || right > rect.width - Space.card + 0.5) {
      faults.add(
        'inside of card "$name": top ${top.toStringAsFixed(1)}, '
        'left ${left.toStringAsFixed(1)}, '
        'right ${(rect.width - right).toStringAsFixed(1)}',
      );
    }
    if (!paired && !near(rect.height - bottom)) {
      faults.add(
        'inside of card "$name": bottom '
        '${(rect.height - bottom).toStringAsFixed(1)}',
      );
    }
  }
  return [...faults];
}

void main() {
  for (final platform in [TargetPlatform.android, TargetPlatform.iOS]) {
    group('on ${platform.name}', () {
      void check(String name, Future<void> Function(TestApp app, See see) go) =>
          testApp(name, (app) async {
            debugDefaultTargetPlatformOverride = platform;
            try {
              final faults = <String>[];
              await go(app, (screen) async {
                for (final fault in _faults(app.tester)) {
                  faults.add('$screen: $fault');
                }
              });
              expect(faults, isEmpty, reason: faults.join('\n'));
            } finally {
              debugDefaultTargetPlatformOverride = null;
            }
          });
      check('every screen uses the shared values', (app, see) async {
        await app.seed(settings: onboarded, logs: richLogs);
        await app.start();
        await visitEveryScreen(app, see);
      });
      for (final MapEntry(key: name, value: seed) in variants.entries) {
        check('$name uses the shared values', (app, see) async {
          await app.seed(settings: seed.settings, logs: seed.logs);
          await app.start();
          await visitVariants(app, name, see);
        });
      }
    });
  }

  test('no file has its own distance, corner, text size or spring', () {
    final spacing = RegExp(r'(?<![\w.])\d+(\.\d+)?(?![\w.])');
    final allowed = {for (final value in Space.all) value, 1, 1.5, 2, 3};
    final faults = <String>[];
    for (final file in Directory('lib/ui').listSync(recursive: true)) {
      if (file is! File || !file.path.endsWith('.dart')) continue;
      if (file.path.endsWith('tokens.dart')) continue;
      final source = file.readAsStringSync();
      void look(RegExp pattern, bool Function(String) wrong) {
        for (final match in pattern.allMatches(source)) {
          if (wrong(match[1]!)) {
            final line = '\n'.allMatches(source.substring(0, match.start));
            faults.add('${file.path}:${line.length + 1}: ${match[0]}');
          }
        }
      }

      bool odd(String text) => spacing
          .allMatches(text)
          .any((number) => !allowed.contains(double.parse(number[0]!)));
      look(RegExp(r'EdgeInsets\.\w+\(([^()]*)\)'), odd);
      look(RegExp(r'\b(?:spacing|runSpacing): ([\d.]+)'), odd);
      look(RegExp(r'SizedBox\((?:height|width): ([\d.]+)\)'), odd);
      look(RegExp(r'BorderRadius\.circular\((\d[\d.]*)\)'), (_) => true);
      look(RegExp(r'\b(?:fontSize|letterSpacing): (\S+)'), (_) => true);
      look(RegExp(r'(SpringDescription)\('), (_) => true);
    }
    expect(faults, isEmpty, reason: faults.join('\n'));
  });
}
