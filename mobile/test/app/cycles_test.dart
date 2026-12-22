import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/cycle_report.dart';
import 'package:selenya/ui/screens/doctor_report.dart';
import 'package:selenya/ui/screens/graphs.dart';

import '../support/app.dart';

Future<void> _openCycles(
  TestApp app, {
  Map<String, String> settings = onboarded,
  List<JsonMap> logs = const [],
}) async {
  await app.seed(settings: settings, logs: logs);
  await app.start();
  await app.tap(find.bySemanticsLabel('Cycles'));
}

void main() {
  testApp('Cycles shows no numbers before a cycle is complete', (app) async {
    await _openCycles(app);
    expect(find.text('No completed cycle yet'), findsOneWidget);
    expect(find.textContaining('on average'), findsNothing);
    expect(find.text('History'), findsNothing);
  });

  testApp('Cycles shows stored lengths and history', (app) async {
    await _openCycles(app, logs: periodLogs);
    expect(find.text('Last 2 cycles'), findsOneWidget);
    expect(find.textContaining('days on average'), findsOneWidget);
    expect(find.text('Every one 28 days'), findsOneWidget);
    expect(find.text('Now, from July 1'), findsOneWidget);
    expect(find.text('Day 15'), findsOneWidget);
    expect(find.text('May 6'), findsOneWidget);
  });

  testApp('Cycles follows what is logged on Summary', (app) async {
    await _openCycles(app, logs: periodLogs);
    await app.tap(find.bySemanticsLabel('Summary'));
    await app.tap(find.text('Log period'));
    await app.tap(find.bySemanticsLabel('Cycles'));
    // The new start ends the cycle that began on July 1.
    expect(find.text('Last 3 cycles'), findsOneWidget);
    expect(find.text('Now, from July 15'), findsOneWidget);
  });

  for (final (row, page) in [
    ('Graphs', GraphsScreen),
    ('Cycle report', CycleReportScreen),
    ('Doctor summary', DoctorReportScreen),
  ]) {
    testApp('$row opens from Cycles and goes back', (app) async {
      await _openCycles(app, logs: periodLogs);
      await app.tap(find.text(row));
      expect(find.byType(page), findsOneWidget);
      app.container.read(routerProvider).pop();
      await app.settle();
      expect(find.text('Last 2 cycles'), findsOneWidget);
    });
  }

  testApp('a partner can read Cycles', (app) async {
    await _openCycles(
      app,
      settings: {...onboarded, SK.partnerViewerMode: 'true'},
      logs: periodLogs,
    );
    expect(find.text('Last 2 cycles'), findsOneWidget);
  });
}
