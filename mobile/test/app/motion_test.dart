import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/calendar_screen.dart';
import 'package:selenya/ui/design/cycle_ring.dart';
import 'package:selenya/ui/design/haptics.dart';
import 'package:selenya/ui/design/log_screen.dart';
import 'package:selenya/ui/design/motion.dart';
import 'package:selenya/ui/design/petal.dart';

import '../support/app.dart';
import '../ui/design/support.dart';

Finder _mood(String name) => find.widgetWithText(FaceChoice, name);

void main() {
  setUp(GrowOnce.forget);

  testApp('Log asks before unsaved entries are lost, each way out', (
    app,
  ) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.openLog();
    await app.tap(find.text('Medium').first);
    const question = 'Close without saving?';
    final top = app.tester.getTopLeft(find.byType(LogScreen)).dy;

    await app.tap(find.bySemanticsLabel('Close'));
    expect(find.text(question), findsOneWidget);
    await app.tap(find.text('Cancel'));
    expect(find.byType(LogScreen), findsOneWidget);

    await app.tester.binding.handlePopRoute();
    await app.settle();
    expect(find.text(question), findsOneWidget);
    await app.tap(find.text('Cancel'));

    await app.tester.drag(find.text('Today'), const Offset(0, 500));
    await app.settle();
    await app.settle();
    expect(find.text(question), findsOneWidget);
    // The page is back in its place behind the question.
    expect(app.tester.getTopLeft(find.byType(LogScreen)).dy, closeTo(top, 1));
    await app.tap(find.text('Close without saving'));
    await app.settle();
    expect(find.byType(LogScreen), findsNothing);
    final logs = await app.tester.runAsync(app.store.dailyLogs);
    expect(logs!.where((log) => log.date == '2026-07-15'), isEmpty);
  });

  testApp('Log can be pulled down when nothing is unsaved', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.openLog();
    final top = app.tester.getTopLeft(find.byType(LogScreen)).dy;
    // A little is not enough.
    await app.tester.drag(find.text('Today'), const Offset(0, 90));
    await app.settle();
    await app.settle();
    expect(app.tester.getTopLeft(find.byType(LogScreen)).dy, closeTo(top, 1));
    await app.tester.drag(find.text('Today'), const Offset(0, 500));
    await app.settle();
    await app.settle();
    expect(find.byType(LogScreen), findsNothing);
  });

  testApp('months follow the finger', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.tap(find.text('Calendar'));
    expect(find.text('July'), findsOneWidget);
    await app.tester.fling(find.byType(PageView), const Offset(-250, 0), 900);
    await app.settle();
    await app.settle();
    expect(find.text('August'), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Previous month'));
    await app.settle();
    expect(find.text('July'), findsOneWidget);
  });

  testApp('each control gives its own effect once', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    final haptics = recordHaptics(app.tester);
    Future<List<String>> felt(Finder finder) async {
      haptics.clear();
      // The clock of the haptics is the test's own.
      await app.tester.pump(const Duration(seconds: 1));
      await app.tap(finder);
      return [...haptics];
    }

    expect(await felt(find.text('Log period')), ['press', 'periodLogged']);
    expect(await felt(find.text('Period logged')), ['press', 'empty']);
    expect(await felt(find.text('Calendar')), ['tick']);
    expect(await felt(find.text('Summary').last), ['tick']);
    await app.openLog();
    expect(await felt(_mood('Calm')), ['fill1']);
    expect(await felt(_mood('Calm')), ['empty']);
    await app.tap(_mood('Calm'));
    expect(await felt(find.text('Save')), ['press', 'saved']);
  });

  testApp('Haptics can be made light or turned off, on this phone', (
    app,
  ) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    recordHaptics(app.tester);
    await app.tap(find.bySemanticsLabel('Settings'));
    await app.tap(find.text('Haptics'));
    await app.tap(find.text('Off'));
    expect(Haptics.level, HapticLevel.off);
    final settings = await app.tester.runAsync(app.store.settings);
    expect(settings![SK.haptics], 'off');
    await app.tap(find.text('Light'));
    expect(Haptics.level, HapticLevel.light);
    await app.tap(find.text('Full'));
    expect(Haptics.level, HapticLevel.full);
  });

  testApp('the safety questions stay silent', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.openLog();
    final haptics = recordHaptics(app.tester);
    await app.tap(find.text('Feeling unwell or unsafe?'));
    await app.tap(find.text('Thoughts of self-harm'));
    expect(haptics, isEmpty);
  });

  testApp('only today’s petal fills when a period is logged', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    RingPainter ring() => app.tester
        .widgetList<CustomPaint>(
          find.descendant(
            of: find.byType(CycleRing),
            matching: find.byType(CustomPaint),
          ),
        )
        .map((paint) => paint.painter)
        .whereType<RingPainter>()
        .single;
    expect(ring().filling, isNull);
    await app.tap(find.text('Log period'));
    // The length of the cycle changed with it, or one petal filled.
    expect(ring().filling?.index, anyOf(isNull, 14));
    expect(find.byType(CalendarScreen), findsNothing);
  });

  testWidgets('bars grow once in a session', (tester) async {
    final grown = <double>[];
    Widget bars() => MaterialApp(
      home: GrowOnce(
        id: 'bars',
        builder: (_, at) {
          grown.add(at(0));
          return const SizedBox();
        },
      ),
    );
    await tester.pumpWidget(bars());
    await tester.pumpAndSettle();
    expect(grown.first, 0);
    expect(grown.last, 1);
    await tester.pumpWidget(const SizedBox());
    grown.clear();
    await tester.pumpWidget(bars());
    await tester.pumpAndSettle();
    expect(grown.toSet(), {1.0});
  });
}
