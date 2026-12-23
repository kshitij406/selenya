import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/design/opening.dart';
import 'package:selenya/ui/design/tokens.dart';

import 'support.dart';

/// The page behind is built first, and then it starts.
Future<void> _starts(WidgetTester tester) async {
  for (var i = 0; i < 4; i++) {
    await tester.pump();
  }
}

void main() {
  testWidgets('plays once, feels once and ends on time', (tester) async {
    final haptics = recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(_app(OpeningStyle.full, () => done++));
    await _starts(tester);
    expect(haptics, ['opening']);
    await tester.pump(const Duration(milliseconds: 800));
    expect(done, 0);
    await tester.pump(const Duration(milliseconds: 60));
    await tester.pump();
    expect(done, 1);
    expect(haptics, ['opening']);
  });

  test('takes 1.2 seconds', () {
    expect(
      Opening.length + Opening.handOver,
      const Duration(milliseconds: 1200),
    );
  });

  testWidgets('waits for the data and then plays', (tester) async {
    final haptics = recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(_app(null, () => done++));
    await tester.pump(const Duration(milliseconds: 300));
    expect(haptics, isEmpty);
    await tester.pumpWidget(_app(OpeningStyle.full, () => done++));
    await _starts(tester);
    expect(haptics, ['opening']);
    await tester.pump(const Duration(milliseconds: 900));
    await tester.pump();
    expect(done, 1);
  });

  testWidgets('slow loading holds the still logo and feels nothing', (
    tester,
  ) async {
    final haptics = recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(_app(null, () => done++));
    await tester.pump(Opening.patience);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 200));
    final painter =
        tester
                .widget<CustomPaint>(
                  find.byWidgetPredicate(
                    (widget) =>
                        widget is CustomPaint &&
                        widget.painter is OpeningPainter,
                  ),
                )
                .painter!
            as OpeningPainter;
    expect(painter.still.value, 1);
    await tester.pump(const Duration(seconds: 5));
    expect(done, 0);
    await tester.pumpWidget(_app(OpeningStyle.full, () => done++));
    await tester.pump();
    await tester.pump();
    expect(done, 1);
    expect(haptics, isEmpty);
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

  testWidgets('after a loss it fades and feels nothing', (tester) async {
    final haptics = recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(_app(OpeningStyle.plain, () => done++));
    await _starts(tester);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    expect(done, 1);
    expect(haptics, isEmpty);
  });

  testWidgets('with reduced motion it fades with one soft tap', (tester) async {
    final haptics = recordHaptics(tester);
    var done = 0;
    await tester.pumpWidget(
      _app(OpeningStyle.full, () => done++, reducedMotion: true),
    );
    await _starts(tester);
    await tester.pump(const Duration(milliseconds: 450));
    await tester.pump();
    expect(done, 1);
    expect(haptics, ['empty']);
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
