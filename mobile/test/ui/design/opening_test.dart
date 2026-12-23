import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/design/opening.dart';
import 'package:selenya/ui/design/tokens.dart';

import 'support.dart';

void main() {
  final find0 = find.byWidgetPredicate(
    (widget) => widget is CustomPaint && widget.painter is OpeningPainter,
  );

  testWidgets('plays once, feels once and ends after a second', (tester) async {
    final haptics = recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(_app(OpeningStyle.full, () => done++));
    await tester.pump();
    expect(haptics, ['opening']);
    await tester.pump(const Duration(milliseconds: 1000));
    expect(done, 0);
    await tester.pump(const Duration(milliseconds: 40));
    await tester.pump();
    expect(done, 1);
    expect(haptics, ['opening']);
  });

  testWidgets('waits for the data and then plays', (tester) async {
    final haptics = recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(_app(null, () => done++));
    await tester.pump(const Duration(seconds: 5));
    expect(haptics, isEmpty);
    expect(done, 0);
    await tester.pumpWidget(_app(OpeningStyle.full, () => done++));
    await tester.pump();
    expect(haptics, ['opening']);
    await tester.pump(const Duration(milliseconds: 1100));
    await tester.pump();
    expect(done, 1);
  });

  testWidgets('a tap ends it at once', (tester) async {
    recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(_app(OpeningStyle.full, () => done++));
    await tester.pump(const Duration(milliseconds: 200));
    await tester.tapAt(const Offset(200, 300));
    await tester.pump();
    await tester.pump();
    expect(done, 1);
  });

  testWidgets('a tap while loading leaves the opening out', (tester) async {
    final haptics = recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(_app(null, () => done++));
    await tester.tapAt(const Offset(200, 300));
    await tester.pump(const Duration(milliseconds: 100));
    expect(done, 0);
    await tester.pumpWidget(_app(OpeningStyle.full, () => done++));
    await tester.pump();
    await tester.pump();
    expect(haptics, isEmpty);
    expect(done, 1);
  });

  testWidgets('plain and reduced motion play and feel nothing', (tester) async {
    for (final (style, reduced) in [
      (OpeningStyle.plain, false),
      (OpeningStyle.full, true),
    ]) {
      final haptics = recordHaptics(tester);
      var done = 0;
      await tester.pumpWidget(const SizedBox());
      await tester.pumpWidget(
        _app(style, () => done++, reducedMotion: reduced),
      );
      await tester.pump();
      await tester.pump();
      expect(haptics, isEmpty);
      expect(done, 1);
    }
  });

  testWidgets('no text can be read while it plays', (tester) async {
    recordHaptics(tester);
    await tester.pumpWidget(_app(OpeningStyle.full, () {}));
    await tester.pump(const Duration(milliseconds: 700));
    expect(find0, findsOneWidget);
    for (final text in tester.widgetList<RichText>(find.byType(RichText))) {
      final shown = find.ancestor(
        of: find.byWidget(text),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is Opacity && widget.opacity == 0 ||
              widget is Visibility && !widget.visible,
        ),
      );
      expect(shown, findsWidgets, reason: text.text.toPlainText());
    }
    await tester.pumpAndSettle();
  });
}

Widget _app(
  OpeningStyle? style,
  VoidCallback onDone, {
  bool reducedMotion = false,
}) => MaterialApp(
  theme: designTheme(Brightness.light),
  home: Builder(
    builder: (context) => MediaQuery(
      data: MediaQuery.of(context).copyWith(disableAnimations: reducedMotion),
      child: Opening(style: style, onDone: (_) => onDone()),
    ),
  ),
);
