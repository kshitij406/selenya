import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/design/card.dart';
import 'package:selenya/ui/design/grow_route.dart';
import 'package:selenya/ui/design/info.dart';
import 'package:selenya/ui/design/sheet_route.dart';
import 'package:selenya/ui/design/tappable.dart';

import 'support.dart';

/// Has something typed, to see that it stays while the page moves.
class _Page extends StatefulWidget {
  const _Page({this.asks = false});
  final bool asks;
  @override
  State<_Page> createState() => _PageState();
}

class _PageState extends State<_Page> {
  static var made = 0;
  static var asked = 0;

  @override
  void initState() {
    super.initState();
    made++;
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: DesignPage(
      header: SheetHandle(
        onClose: () async {
          widget.asks ? asked++ : Navigator.of(context).pop();
        },
        asks: widget.asks,
        child: const SizedBox(height: 44, child: Center(child: Text('Top'))),
      ),
      children: const [TextField(), SizedBox(height: 1500), Text('End')],
    ),
  );
}

Future<void> _open(
  WidgetTester tester,
  Route<void> Function() route, {
  bool reducedMotion = false,
}) async {
  _PageState.made = 0;
  _PageState.asked = 0;
  await pumpPart(
    tester,
    Builder(
      builder: (context) => Tappable(
        onTap: () => Navigator.of(context).push(route()),
        child: const SizedBox(height: 60, child: Text('Open')),
      ),
    ),
    reducedMotion: reducedMotion,
  );
  await tester.tap(find.text('Open'));
  await tester.pump();
}

double _top(WidgetTester tester) => tester.getTopLeft(find.byType(_Page)).dy;

void main() {
  group('a sheet', () {
    SheetRoute<void> sheet({bool asks = false}) =>
        SheetRoute(builder: (_) => _Page(asks: asks));

    testWidgets('opens at the lower height and goes up and down by a finger', (
      tester,
    ) async {
      final haptics = recordHaptics(tester);
      await _open(tester, sheet);
      await tester.pumpAndSettle();
      final low = 844 * (1 - SheetRoute.half);
      expect(_top(tester), closeTo(low, 1));
      expect(haptics, isEmpty);
      await tester.drag(find.text('Top'), const Offset(0, -250));
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(0, 1));
      expect(haptics, ['empty']);
      await tester.timedDrag(
        find.text('Top'),
        const Offset(0, 280),
        const Duration(seconds: 1),
      );
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(low, 1));
      await tester.fling(find.text('Top'), const Offset(0, 200), 2000);
      await tester.pumpAndSettle();
      expect(find.byType(_Page), findsNothing);
      expect(_PageState.made, 1);
    });

    testWidgets('changes height by a tap, and by reading on', (tester) async {
      recordHaptics(tester);
      await _open(tester, sheet);
      await tester.pumpAndSettle();
      final bar = find.bySemanticsLabel('Change the height of this page');
      await tester.tap(bar);
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(0, 1));
      await tester.tap(bar);
      await tester.pumpAndSettle();
      expect(_top(tester), greaterThan(300));
      // Beside the buttons is a larger place for the same tap.
      await tester.drag(find.byType(TextField), const Offset(0, -80));
      await tester.pumpAndSettle();
      expect(_top(tester), closeTo(0, 1));
    });

    testWidgets('can be caught while it opens, and asks before closing', (
      tester,
    ) async {
      recordHaptics(tester);
      await _open(tester, () => sheet(asks: true));
      await tester.pump(const Duration(milliseconds: 250));
      await tester.fling(find.text('Top'), const Offset(0, 100), 2500);
      await tester.pumpAndSettle();
      expect(_PageState.asked, 1);
      expect(find.byType(_Page), findsOneWidget);
      expect(_top(tester), closeTo(844 * (1 - SheetRoute.half), 1));
      expect(_PageState.made, 1);
    });

    testWidgets('is a page that fades in with reduced motion', (tester) async {
      recordHaptics(tester);
      await _open(tester, sheet, reducedMotion: true);
      await tester.pumpAndSettle();
      expect(_top(tester), 0);
    });
  });

  testWidgets('a page grows out of what was tapped and keeps its state', (
    tester,
  ) async {
    await _open(tester, () => GrowRoute<void>(builder: (_) => const _Page()));
    await tester.pump(const Duration(milliseconds: 60));
    final page = tester.getRect(find.byType(_Page));
    expect(page.width, inExclusiveRange(40, 390));
    await tester.pumpAndSettle();
    expect(
      tester.getRect(find.byType(_Page)),
      const Offset(0, 0) & const Size(390, 844),
    );
    // Back on the way.
    tester.state<NavigatorState>(find.byType(Navigator)).pop();
    await tester.pumpAndSettle();
    expect(find.byType(_Page), findsNothing);
    expect(_PageState.made, 1);
  });

  testWidgets('an explanation goes away with a flick', (tester) async {
    recordHaptics(tester);
    await pumpPart(tester, const InfoButton(Info('Why', 'Because.')));
    await tester.tap(find.byType(InfoButton));
    await tester.pumpAndSettle();
    await tester.drag(find.text('Because.'), const Offset(0, 40));
    await tester.pumpAndSettle();
    expect(find.text('Because.'), findsOneWidget);
    await tester.fling(find.text('Because.'), const Offset(0, 120), 1500);
    await tester.pumpAndSettle();
    expect(find.text('Because.'), findsNothing);
  });
}
