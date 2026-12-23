import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/design/fields.dart';
import 'package:selenya/ui/design/rows.dart';
import 'package:selenya/ui/design/tokens.dart';
import 'package:selenya/ui/screens/cycle_report_document.dart';
import 'package:selenya/ui/screens/doctor_report.dart';

import '../support/app.dart';
import '../support/contrast.dart';

Finder _switch(String title) => find.widgetWithText(SwitchRow, title);
Finder _button(String label) => find.widgetWithText(PillButton, label);
Finder _date(String title) => find.descendant(
  of: find.widgetWithText(DateRow, title),
  matching: find.text(title),
);

/// The value shown beside [label] in a report row.
Finder _row(String label, String value) => find.descendant(
  of: find
      .ancestor(of: find.text(label), matching: find.byType(MergeSemantics))
      .first,
  matching: find.text(value),
);

const _sensitive = {
  'date': '2026-07-10',
  'symptoms': ['Cramps'],
  'moods': ['Calm'],
  'intimacyEvents': ['high-drive'],
  'opk': 'positive',
  'pregnancyTest': 'negative',
};

Future<TestApp> _open(TestApp app, {double textScale = 1}) async {
  await app.start(textScale: textScale);
  await app.open(Routes.doctorReport);
  return app;
}

/// Opens the dates page from the date row and takes [choice] there.
Future<void> _range(TestApp app, String current, String choice) async {
  await app.tap(find.text(current));
  await app.tap(find.widgetWithText(CheckRow, choice));
}

void main() {
  testApp('an empty report says so', (app) async {
    await app.seed(settings: onboarded);
    await _open(app);

    expect(
      find.text('Generated Jul 15 · age 32 · from self-reported data'),
      findsOneWidget,
    );
    expect(
      find.text('Covering Jan 15 – Jul 15, 2026 (182 days)'),
      findsOneWidget,
    );
    expect(find.text('0 logged days in this window of 182'), findsOneWidget);
    expect(_row('Entries within range', 'No dated entries'), findsOneWidget);
    expect(_row('Cycle regularity', 'Not enough data'), findsOneWidget);
    expect(_row('Next period (estimate)', 'Not enough data'), findsOneWidget);
    expect(_row('Six-cycle average', 'Not enough data'), findsOneWidget);
    expect(find.text('None logged.'), findsOneWidget);
    expect(
      find.text('Not enough complete check-ins for a phase comparison.'),
      findsOneWidget,
    );

    await app.tap(find.bySemanticsLabel('Back'));
    expect(find.byType(DoctorReportScreen), findsNothing);
  });

  testApp('each range changes what the report covers', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await _open(app);

    expect(
      _row('Entries within range', 'May 6–Jul 5 · 15 days'),
      findsOneWidget,
    );
    expect(_row('Periods logged', '3'), findsOneWidget);
    expect(_row('Six-cycle average', '28 days (2 available)'), findsOneWidget);
    expect(_row('Average bleeding', '5 days'), findsOneWidget);
    expect(_row('Next period (estimate)', 'Jul 29 ±5 days'), findsOneWidget);

    await _range(app, 'Last 6 months', '30 days');
    expect(
      find.text(
        '5 logged days in this window of 30 · 10 entries outside it are not '
        'included · tracking began May 6',
      ),
      findsOneWidget,
    );
    expect(_row('Periods logged', '1'), findsOneWidget);
    // The forecast still uses the whole history.
    expect(_row('Next period (estimate)', 'Jul 29 ±5 days'), findsOneWidget);

    var current = 'Last 30 days';
    for (final (choice, shown, days) in [
      ('3 months', 'Last 3 months', 90),
      ('12 months', 'Last 12 months', 365),
      ('All time', 'All time', 71),
      ('6 months', 'Last 6 months', 182),
    ]) {
      await _range(app, current, choice);
      current = shown;
      expect(
        find.text(
          '15 logged days in this window of $days · tracking began May 6',
        ),
        findsOneWidget,
        reason: choice,
      );
    }
  });

  testApp('a custom range starts from the one on screen', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await _open(app);
    await _range(app, 'Last 6 months', '30 days');
    await _range(app, 'Last 30 days', 'Custom');
    expect(find.text('Jun 16, 2026'), findsOneWidget);
    expect(find.text('Jul 15, 2026'), findsOneWidget);

    await app.tap(_date('From'));
    await app.tap(find.text('20').hitTestable());
    await app.tap(find.text('OK'));
    expect(
      find.text('Covering Jun 20 – Jul 15, 2026 (26 days)'),
      findsOneWidget,
    );

    await app.tap(_date('To'));
    await app.tap(find.text('2').hitTestable());
    await app.tap(find.text('OK'));
    expect(
      find.text('Covering Jun 20 – Jul 2, 2026 (13 days)'),
      findsOneWidget,
    );

    await app.tap(find.bySemanticsLabel('Back'));
    expect(find.text('Custom dates'), findsOneWidget);
    expect(
      find.text('Covering Jun 20 – Jul 2, 2026 (13 days)'),
      findsOneWidget,
    );
  });

  testApp('sensitive sections stay out until ticked', (app) async {
    await app.seed(settings: onboarded, logs: [_sensitive]);
    await _open(app);

    expect(_row('Cramps', '1×'), findsOneWidget);
    for (final hidden in [
      'Calm',
      'High sex drive',
      'Ovulation test: positive',
    ]) {
      expect(find.text(hidden), findsNothing);
    }

    await app.tap(_switch('Mood'));
    expect(_row('Calm', '1 day'), findsOneWidget);
    await app.tap(_switch('Sex'));
    expect(_row('High sex drive', '1 day'), findsOneWidget);
    await app.tap(_switch('Tests'));
    expect(_row('Ovulation test: positive', '1 day'), findsOneWidget);
    expect(_row('Pregnancy test: negative', '1 day'), findsOneWidget);

    await app.tap(_switch('Mood'));
    expect(find.text('Calm'), findsNothing);

    await app.tap(_button('Print or save as PDF'));
    final report = app.reports.printed.single;
    expect(report.jobName, 'Selenya doctor report');
    final printed = reportLines(report);
    expect(printed, contains('Cramps: 1×'));
    expect(printed, contains('High sex drive: 1 day'));
    expect(printed, contains('Ovulation test: positive: 1 day'));
    expect(printed, isNot(contains('Calm: 1 day')));
    expect(printed.last, contains('not a medical device'));
  });

  testApp('stored ids are written as words', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        // Cycles of 25 and 30 days.
        for (final date in ['2026-04-11', '2026-05-06', '2026-06-05'])
          {'date': date, 'flow': 'medium'},
        {'date': '2026-07-03', 'flow': 'medium', 'pregnancyTest': 'faint'},
      ],
    );
    await app.tester.runAsync(
      () => app.store.putHealthProfile({
        'reproductive': {'contraception': 'unknown'},
      }),
    );
    await _open(app);
    expect(
      _row('Cycle regularity', 'Somewhat irregular (range 5 days)'),
      findsOneWidget,
    );
    expect(_row('Current contraception context', 'Unknown'), findsOneWidget);
    await app.tap(_switch('Tests'));
    expect(_row('Pregnancy test: faint line', '1 day'), findsOneWidget);
  });

  testApp('the full report shares the private cycle report', (app) async {
    await app.seed(settings: onboarded, logs: [...periodLogs, _sensitive]);
    await _open(app);
    await app.tap(_switch('Full report'));

    expect(find.text('Private cycle report'), findsOneWidget);
    expect(find.text('Cycle summary'), findsNothing);
    expect(find.text('Not used in the full report'), findsOneWidget);
    for (final title in ['Mood', 'Sex', 'Tests']) {
      expect(app.tester.widget<SwitchRow>(_switch(title)).onChanged, isNull);
    }

    await app.tap(_button('Print or save as PDF'));
    final sent = app.reports.printed.single;
    final logs = (await app.tester.runAsync(app.store.dailyLogs))!;
    expect(
      reportLines(sent),
      reportLines(
        cycleReportDocument(
          CycleReportData(
            logs,
            const [],
            '2026-07-15',
            createDefaultHealthProfile('2026-07-15T08:00:00.000Z'),
          ),
          '2026-07-15',
        ),
      ),
    );
    // What the line under the switch says.
    final text = reportLines(sent).join('\n');
    expect(text, contains('Calm'));
    expect(text, contains('Positive OPK logs: 1'));
    expect(text, isNot(contains('drive')));
    expect(text, isNot(contains('Pregnancy test')));

    await app.tap(_switch('Full report'));
    expect(find.text('Cycle summary'), findsOneWidget);
  });

  testApp('iPhone shares and prints, and says when it cannot', (app) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await app.seed(settings: onboarded, logs: periodLogs);
      await _open(app);
      await app.tap(_button('Share as PDF'));
      await app.tap(_button('Print'));
      expect(app.reports.shared.single.jobName, 'Selenya doctor report');
      expect(app.reports.printed, hasLength(1));
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testWidgets('a failed export says so in plain words', (tester) async {
    final app = _FailingApp(tester);
    try {
      await app.seed(settings: onboarded);
      await _open(app);
      await app.tap(_button('Print or save as PDF'));
      expect(
        find.text('The report export sheet could not open. Please try again.'),
        findsOneWidget,
      );
    } finally {
      await app.stop();
    }
  });

  testApp('partner view can read and share it', (app) async {
    await app.seed(
      settings: {...onboarded, 'partnerViewerMode': 'true'},
      logs: periodLogs,
    );
    await _open(app);
    await app.tap(_button('Print or save as PDF'));
    expect(app.reports.printed, hasLength(1));
  });

  testApp('long and irregular cycles fit', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        for (final date in ['2025-11-01', '2026-01-20', '2026-02-10'])
          {'date': date, 'flow': 'heavy'},
        {'date': '2026-06-30', 'flow': 'clots'},
      ],
    );
    await _open(app);
    await app.tap(_switch('Full report'));
    expect(app.tester.takeException(), isNull);
    expect(unreadableTexts(app.tester), isEmpty);
  });

  for (final brightness in Brightness.values) {
    testApp('the paper is white and readable in ${brightness.name} mode', (
      app,
    ) async {
      app.tester.platformDispatcher.platformBrightnessTestValue = brightness;
      addTearDown(
        app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
      );
      await app.seed(settings: onboarded, logs: [...periodLogs, _sensitive]);
      await _open(app);
      expect(
        find.ancestor(
          of: find.text('Cycle summary'),
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is Container &&
                widget.decoration is BoxDecoration &&
                (widget.decoration! as BoxDecoration).color ==
                    Palette.light.card,
          ),
        ),
        findsOneWidget,
      );
      expect(unreadableTexts(app.tester), isEmpty);
    });
  }

  testApp('the report fits at double text size', (app) async {
    await app.seed(settings: onboarded, logs: [...periodLogs, _sensitive]);
    await app.start(textScale: 2);
    app.tester.view.physicalSize = const Size(320, 700);
    await app.open(Routes.doctorReport);
    await app.tap(find.text('Last 6 months'));
    await app.tap(find.widgetWithText(CheckRow, 'Custom'));
    expect(app.tester.takeException(), isNull);
    expect(unreadableTexts(app.tester), isEmpty);
    await app.tap(find.bySemanticsLabel('Back'));
    await app.tap(_switch('Mood'));
    await app.tap(_switch('Sex'));
    await app.tap(_switch('Tests'));
    await app.tap(_switch('Full report'));
    expect(app.tester.takeException(), isNull);
    expect(unreadableTexts(app.tester), isEmpty);
  });
}

class _FailingApp extends TestApp {
  _FailingApp(super.tester);
  @override
  FakeReports get reports => _failing;
  final _failing = FakeReports(fails: true);
}
