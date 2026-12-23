import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/cycle_length.dart';
import 'package:selenya/ui/screens/bleeding.dart';
import 'package:selenya/ui/screens/completeness.dart';
import 'package:selenya/ui/screens/doctor_report.dart';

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

  testApp('Cycles opens Cycle length', (app) async {
    await _openCycles(app, logs: periodLogs);
    await app.tap(find.text('More about cycle length'));
    expect(find.byType(CycleLengthScreen), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Back'));
    expect(find.text('Last 2 cycles'), findsOneWidget);
  });

  testApp('Cycles follows what is logged on Summary', (app) async {
    // 15 days after July 1. A shorter gap is not counted as a cycle.
    app.now = DateTime(2026, 7, 16, 10);
    await _openCycles(app, logs: periodLogs);
    await app.tap(find.bySemanticsLabel('Summary'));
    await app.tap(find.text('Log period'));
    await app.tap(find.bySemanticsLabel('Cycles'));
    // The new start ends the cycle that began on July 1.
    expect(find.text('Last 3 cycles'), findsOneWidget);
    expect(find.text('Now, from July 16'), findsOneWidget);
  });

  testApp('a long gap in logging is not counted as a cycle', (app) async {
    await _openCycles(
      app,
      logs: [
        {'date': '2020-02-29', 'flow': 'light'},
        ...periodLogs,
      ],
    );
    expect(find.text('Last 2 cycles'), findsOneWidget);
    expect(find.text('Every one 28 days'), findsOneWidget);
    expect(find.text('February 29'), findsNothing);

    // The old entry can still be reached on Calendar.
    await app.tap(find.bySemanticsLabel('Calendar'));
    await app.tap(find.text('July'));
    for (var year = 2026; year > 2020; year--) {
      await app.tap(find.bySemanticsLabel('Previous year'));
    }
    await app.tap(find.text('Feb'));
    await app.tap(find.bySemanticsLabel(RegExp('February 29')));
    expect(find.textContaining('Period logged'), findsOneWidget);
  });

  testApp('history keeps the last period in a pregnancy', (app) async {
    await _openCycles(
      app,
      settings: {
        ...onboarded,
        SK.goal: 'pregnancy',
        SK.pregnancyLMP: '2026-07-01',
      },
      logs: periodLogs,
    );
    expect(find.text('July 1'), findsOneWidget);
    expect(find.text('Last period'), findsOneWidget);
    expect(find.textContaining('Now, from'), findsNothing);
  });

  for (final (row, page) in [
    ('Bleeding', BleedingScreen),
    ('Data completeness', CompletenessScreen),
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
