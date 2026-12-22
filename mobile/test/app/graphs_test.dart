import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/ui/screens/doctor_report.dart';

import '../support/app.dart';

/// Eight completed cycles ending with a period on 1 July, with temperatures,
/// ovulation tests and complete check-ins.
List<JsonMap> _history() {
  var start = '2026-07-01';
  final logs = <String, JsonMap>{};
  JsonMap day(String date) => logs[date] ??= {'date': date};
  day(start)['flow'] = 'heavy';
  for (final (index, length) in [25, 26, 27, 28, 29, 30, 40, 40].indexed) {
    start = addDays(start, -length);
    day(start)['flow'] = index == 0 ? 'clots' : 'light';
    if (index < 3) {
      day(start).addAll({
        'symptoms': ['Cramps'],
        'checkInComplete': true,
      });
    }
  }
  day('2026-07-10')['bbt'] = 3620;
  day('2026-07-11').addAll({'bbt': 3630, 'opk': 'positive'});
  day('2026-07-12')['bbt'] = 3641;
  return logs.values.toList();
}

Future<void> _openTrends(TestApp app) => app.open(Routes.graphs);

void main() {
  testApp('with nothing logged every chart explains itself', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await _openTrends(app);
    for (final text in [
      'Your patterns',
      'Your rhythm will appear here',
      'Flow history will appear here',
      'No patterns yet',
      'No comparable phase summary yet',
      'Three readings unlock the line',
      '0 episodes',
      '0 complete',
      '0% complete',
      '0 complete check-ins · 0 days with any entry',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.text('—'), findsNWidgets(2));
  });

  testApp('three periods give averages, episodes and symptoms', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        for (final log in periodLogs)
          {
            ...log,
            if ('${log['date']}'.endsWith('-03')) 'moods': ['Calm'],
          },
      ],
    );
    await app.start();
    await _openTrends(app);
    expect(find.text('28 days', findRichText: true), findsOneWidget);
    expect(find.text('0 days', findRichText: true), findsOneWidget);
    expect(find.bySemanticsLabel('May 6 cycle: 28 days'), findsOneWidget);
    expect(find.bySemanticsLabel('Jun 3 cycle: 28 days'), findsOneWidget);
    expect(
      find.text(
        'More completed cycles are needed for a direction. Uses the latest 2 '
        'completed cycles. Direction is a descriptive straight-line slope, not '
        'a forecast or diagnosis.',
      ),
      findsOneWidget,
    );
    expect(find.text('3 episodes'), findsOneWidget);
    expect(find.text('5d'), findsNWidgets(3));
    expect(find.text('Calm'), findsOneWidget);
    expect(find.text('2×'), findsOneWidget);
    expect(
      find.text('0 complete check-ins · 15 days with any entry'),
      findsOneWidget,
    );
  });

  testApp('the window switch changes the cycles described', (app) async {
    await app.seed(settings: onboarded, logs: _history());
    await app.start();
    await _openTrends(app);
    final bars = find.bySemanticsLabel(RegExp(r' cycle: \d+ days$'));
    expect(bars, findsNWidgets(6));
    expect(find.text('27.5 days', findRichText: true), findsOneWidget);
    expect(find.text('5 days', findRichText: true), findsOneWidget);
    expect(
      find.textContaining('Lengths have moved shorter by about 1.0 days'),
      findsOneWidget,
    );

    await app.tap(find.text('12'));
    expect(bars, findsNWidgets(8));
    expect(find.text('30.6 days', findRichText: true), findsOneWidget);
    expect(find.text('15 days', findRichText: true), findsOneWidget);
    expect(
      find.textContaining('Lengths have moved shorter by about 2.2 days'),
      findsOneWidget,
    );

    await app.tap(find.text('6'));
    expect(bars, findsNWidgets(6));
  });

  testApp('complete check-ins and temperatures are summarised', (app) async {
    await app.seed(settings: onboarded, logs: _history());
    await app.start();
    await _openTrends(app);
    expect(find.text('Menstrual'), findsOneWidget);
    expect(find.text('3/3'), findsOneWidget);
    expect(find.text('2 complete'), findsOneWidget);
    expect(find.text('36.41°'), findsOneWidget);
    expect(
      find.bySemanticsLabel(
        'Basal temperature readings from 36.20 to 36.41 degrees Celsius',
      ),
      findsOneWidget,
    );
    expect(find.text('Jul 10'), findsOneWidget);
    expect(find.text('Jul 12'), findsOneWidget);
    expect(
      find.bySemanticsLabel(RegExp('Positive OPK logs\n.*\n1')),
      findsOneWidget,
    );
    expect(find.text('2% complete'), findsOneWidget);
  });

  testApp('the summary card opens the doctor report', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await _openTrends(app);
    await app.tap(
      find.bySemanticsLabel(RegExp('Create a doctor-ready summary')),
    );
    expect(find.byType(DoctorReportScreen), findsOneWidget);
  });

  testApp('the page fits at double text size', (app) async {
    await app.seed(settings: onboarded, logs: _history());
    await app.start(textScale: 2);
    await _openTrends(app);
    await app.tap(find.text('12'));
    expect(app.tester.takeException(), isNull);
  });

  testApp('the empty page fits at double text size', (app) async {
    await app.seed(settings: onboarded);
    await app.start(textScale: 2);
    await _openTrends(app);
    expect(app.tester.takeException(), isNull);
  });
}
