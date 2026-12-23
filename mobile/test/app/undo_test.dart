import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/daily_log.dart';

import '../support/app.dart';
import '../ui/design/support.dart';

void main() {
  Future<DailyLog?> today(TestApp app) =>
      app.tester.runAsync<DailyLog?>(() => app.store.dailyLog('2026-07-15'));

  Future<void> start(TestApp app, {Map<String, Object?>? log}) async {
    recordHaptics(app.tester);
    await app.seed(settings: onboarded, logs: [...periodLogs, ?log]);
    await app.start();
  }

  testApp('a logged period can be undone for 6 seconds', (app) async {
    await start(app);
    await app.tap(find.text('Log period'));
    expect((await today(app))?.flow, 'medium');
    await app.tester.pump(const Duration(seconds: 1));
    await app.tap(find.text('Undo'));
    expect(await today(app), isNull);
    expect(find.text('Log period'), findsOneWidget);
  });

  testApp('Undo goes away by itself', (app) async {
    await start(app);
    await app.tap(find.text('Log period'));
    expect(find.text('Undo'), findsOneWidget);
    await app.tester.pump(const Duration(seconds: 7));
    await app.tester.pump(const Duration(seconds: 1));
    await app.tester.pump(const Duration(seconds: 1));
    expect(find.text('Undo'), findsNothing);
    expect((await today(app))?.flow, 'medium');
  });

  testApp('undoing a removal brings back all of the day', (app) async {
    final log = {
      'date': '2026-07-15',
      'updatedAt': '2026-07-15T08:00:00.000Z',
      'flow': 'heavy',
      'symptoms': ['Cramps'],
    };
    await start(app, log: log);
    await app.tap(find.text('Period logged'));
    expect((await today(app))?.flow, isNull);
    await app.tap(find.text('Undo'));
    expect((await today(app))?.flow, 'heavy');
    expect((await today(app))?.symptoms, ['Cramps']);
  });
}
