import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../ui/design/support.dart';

Finder _day(int day) =>
    find.bySemanticsLabel(RegExp('^(marked, )?[A-Z][a-z]+, July $day,'));

void main() {
  Future<List<String>> flows(TestApp app) async {
    // Saving several days takes longer than one wait.
    for (var i = 0; i < 4; i++) {
      await app.settle();
    }
    final logs = await app.tester.runAsync(app.store.dailyLogs);
    return [
      for (final log in logs!)
        if (log.flow != null) log.date,
    ];
  }

  Future<List<String>> start(TestApp app) async {
    final haptics = recordHaptics(app.tester);
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.tap(find.text('Calendar'));
    haptics.clear();
    return haptics;
  }

  testApp('press and drag marks days, Save logs them, Undo takes them back', (
    app,
  ) async {
    final haptics = await start(app);
    final before = await flows(app);
    final finger = await app.tester.startGesture(app.tester.getCenter(_day(8)));
    await app.tester.pump(const Duration(milliseconds: 350));
    for (final day in [9, 10, 11]) {
      await finger.moveTo(app.tester.getCenter(_day(day)));
      await app.tester.pump(const Duration(milliseconds: 60));
    }
    await finger.up();
    await app.settle();
    expect(find.text('4 days'), findsOneWidget);
    expect(haptics, ['tick', 'tick', 'tick', 'tick']);
    // Nothing is stored before Save.
    expect(await flows(app), before);

    await app.tap(find.text('Save period'));
    expect(find.text('Period logged on 4 days'), findsOneWidget);
    expect((await flows(app)).where((date) => !before.contains(date)), [
      '2026-07-08',
      '2026-07-09',
      '2026-07-10',
      '2026-07-11',
    ]);
    await app.tap(find.text('Undo'));
    expect(await flows(app), before);
  });

  testApp('the same by tapping, and Cancel keeps nothing', (app) async {
    await start(app);
    final before = await flows(app);
    await app.tap(_day(8));
    await app.tap(find.text('Mark a period'));
    await app.tap(_day(9));
    expect(find.text('2 days'), findsOneWidget);
    await app.tap(find.text('Cancel'));
    expect(find.text('Save period'), findsNothing);
    expect(await flows(app), before);
  });

  testApp('days to come cannot be marked, and a tap opens the day', (
    app,
  ) async {
    await start(app);
    await app.tap(find.text('Mark a period'));
    await app.tap(_day(20));
    expect(find.text('Drag or tap to the last day'), findsOneWidget);
    await app.tap(find.text('Cancel'));
    await app.tap(_day(7));
    expect(find.text('Tue, Jul 7'), findsOneWidget);
  });
}
