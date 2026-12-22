import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/ui/components/basics.dart';
import 'package:selenya/ui/screens/doctor_report.dart';

import '../support/app.dart';

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is Pressable && widget.label == label,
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
    expect(_row('Next period (estimate)', '—'), findsOneWidget);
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
    expect(_row('Average bleeding', '5 logged days'), findsOneWidget);
    expect(_row('Next period (estimate)', 'Jul 29 ±5d'), findsOneWidget);

    await app.tap(_button('30 days'));
    expect(
      find.text(
        '5 logged days in this window of 30 · 10 entries outside it are not '
        'included · tracking began May 6',
      ),
      findsOneWidget,
    );
    expect(_row('Periods logged', '1'), findsOneWidget);
    // The forecast still uses the whole history.
    expect(_row('Next period (estimate)', 'Jul 29 ±5d'), findsOneWidget);

    for (final (chip, days) in [
      ('3 months', 90),
      ('12 months', 365),
      ('All time', 71),
      ('6 months', 182),
    ]) {
      await app.tap(_button(chip));
      expect(
        find.text(
          '15 logged days in this window of $days · tracking began May 6',
        ),
        findsOneWidget,
        reason: chip,
      );
    }
  });

  testApp('a custom range starts from the one on screen', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await _open(app);
    await app.tap(_button('30 days'));
    await app.tap(_button('Custom'));
    expect(_button('From, 6/16/2026'), findsOneWidget);
    expect(_button('To, 7/15/2026'), findsOneWidget);

    await app.tap(_button('From, 6/16/2026'));
    await app.tap(find.text('20').hitTestable());
    await app.tap(find.text('OK'));
    expect(
      find.text('Covering Jun 20 – Jul 15, 2026 (26 days)'),
      findsOneWidget,
    );

    await app.tap(_button('To, 7/15/2026'));
    await app.tap(find.text('2').hitTestable());
    await app.tap(find.text('OK'));
    expect(
      find.text('Covering Jun 20 – Jul 2, 2026 (13 days)'),
      findsOneWidget,
    );
  });

  testApp('sensitive sections stay out until ticked', (app) async {
    await app.seed(settings: onboarded, logs: [_sensitive]);
    await _open(app);

    expect(_row('Cramps', '1×'), findsOneWidget);
    for (final hidden in ['Calm', 'high drive', 'OPK: positive']) {
      expect(find.text(hidden), findsNothing);
    }

    await app.tap(_button('Mood and mental-health entries'));
    expect(_row('Calm', '1 days'), findsOneWidget);
    await app.tap(_button('Sexual and intimacy entries'));
    expect(_row('high drive', '1 days'), findsOneWidget);
    await app.tap(_button('Pregnancy and ovulation test entries'));
    expect(_row('OPK: positive', '1 days'), findsOneWidget);
    expect(_row('Pregnancy test: negative', '1 days'), findsOneWidget);

    await app.tap(_button('Mood and mental-health entries'));
    expect(find.text('Calm'), findsNothing);

    await app.tap(_button('Export report'));
    final printed = reportLines(app.reports.printed.single);
    expect(printed, contains('Cramps: 1×'));
    expect(printed, contains('high drive: 1 days'));
    expect(printed, contains('OPK: positive: 1 days'));
    expect(printed, isNot(contains('Calm: 1 days')));
    expect(printed.last, contains('not a medical device'));
  });

  testApp('the report fits at double text size', (app) async {
    await app.seed(settings: onboarded, logs: [...periodLogs, _sensitive]);
    await _open(app, textScale: 2);
    await app.tap(_button('Custom'));
    await app.tap(_button('Mood and mental-health entries'));
    await app.tap(_button('Sexual and intimacy entries'));
    await app.tap(_button('Pregnancy and ovulation test entries'));
    expect(app.tester.takeException(), isNull);
  });
}
