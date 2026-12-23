import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/ui/design/petal.dart';
import 'package:selenya/ui/design/rolling_text.dart';
import 'package:selenya/ui/design/week_strip.dart';

import 'support.dart';

void main() {
  group('RollingText', () {
    Widget text(String value) =>
        RollingText(value, style: const TextStyle(fontSize: 20));

    testWidgets('rolls, can change on the way, and ends as plain text', (
      tester,
    ) async {
      await pumpPart(tester, text('9–19'));
      expect(find.text('9–19'), findsOneWidget);
      await pumpFrame(tester, text('8–18'));
      expect(find.text('8–18'), findsNothing);
      expect(find.bySemanticsLabel('8–18'), findsOneWidget);
      await pumpFrame(tester, text('17–5'));
      await tester.pumpAndSettle();
      expect(find.text('17–5'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('changes at once with reduced motion', (tester) async {
      await pumpPart(tester, text('9'), reducedMotion: true);
      await pumpFrame(tester, text('8'));
      expect(find.text('8'), findsOneWidget);
    });
  });

  group('WeekStrip', () {
    for (final reduced in [false, true]) {
      testWidgets('a swipe goes on a week, reduced motion $reduced', (
        tester,
      ) async {
        final haptics = recordHaptics(tester);
        await pumpPart(
          tester,
          const _Strip(start: '2026-07-10'),
          reducedMotion: reduced,
        );
        await tester.drag(find.byType(WeekStrip), const Offset(-300, 0));
        await tester.pumpAndSettle();
        expect(_chosen(tester), '2026-07-17');
        expect(haptics, ['tick']);
        // No further than the last day.
        await tester.drag(find.byType(WeekStrip), const Offset(-300, 0));
        await tester.pumpAndSettle();
        expect(_chosen(tester), '2026-07-20');
      });
    }

    testWidgets('a tap chooses a day, but none outside the cycle', (
      tester,
    ) async {
      await pumpPart(tester, const _Strip(start: '2026-07-17'));
      await tester.tap(find.bySemanticsLabel(RegExp('^July 15')));
      await tester.pumpAndSettle();
      expect(_chosen(tester), '2026-07-15');
      final strip = tester.state<_StripState>(find.byType(_Strip))
        ..choose('2026-07-20');
      await tester.pumpAndSettle();
      expect(strip.selected, '2026-07-20');
      await tester.tap(find.bySemanticsLabel(RegExp('^July 22')));
      await tester.pumpAndSettle();
      expect(_chosen(tester), '2026-07-20');
    });
  });
}

String _chosen(WidgetTester tester) =>
    tester.state<_StripState>(find.byType(_Strip)).selected;

/// Changes the part that is shown and lets it run for a moment.
Future<void> pumpFrame(WidgetTester tester, Widget part) async {
  await tester.pumpWidget(
    MaterialApp(
      home: Scaffold(
        body: SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
          child: part,
        ),
      ),
    ),
  );
  await tester.pump(const Duration(milliseconds: 60));
}

class _Strip extends StatefulWidget {
  const _Strip({required this.start});
  final ISODate start;
  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  late var selected = widget.start;
  void choose(ISODate date) => setState(() => selected = date);

  @override
  Widget build(BuildContext context) => WeekStrip(
    selected: selected,
    first: '2026-07-01',
    last: '2026-07-20',
    markOf: (_) => const DayMark.ordinary(),
    onSelected: choose,
  );
}
