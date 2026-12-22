import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/contraception.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/services/native_services.dart';
import 'package:selenya/ui/components/basics.dart';
import 'package:selenya/ui/screens/cycle_report.dart';

import '../support/app.dart';
import '../support/ui.dart';

/// Cramps on the first days of each period, with later symptom-free check-ins.
final _checkIns = [
  for (final month in ['05-06', '06-03', '07-01'])
    for (final offset in [0, 1, 2, 9, 10, 11])
      {
        'date': DateTime.parse('2026-$month')
            .add(Duration(days: offset))
            .toIso8601String()
            .substring(0, 10),
        'checkInComplete': true,
        if (offset < 3) 'flow': 'heavy',
        if (offset < 3) 'symptoms': ['Cramps'],
        if (offset == 0) 'bbt': 3650,
        if (offset == 1) 'opk': 'positive',
      },
];

Finder _button(String label) => find.byWidgetPredicate(
  (widget) => widget is Pressable && widget.label == label,
);

class _Reports implements ReportService {
  _Reports({this.fails = false});
  final bool fails;
  final calls = <String>[];

  @override
  bool get available => true;
  @override
  Future<void> print(String title) => _run('print $title');
  @override
  Future<void> share(String title) => _run('share $title');

  Future<void> _run(String call) async {
    calls.add(call);
    if (fails) throw StateError('no printer');
  }
}

Future<void> _pumpWith(WidgetTester tester, ReportService reports) =>
    pumpScreen(
      tester,
      ProviderScope(
        overrides: [
          logsProvider.overrideWith((ref) => Stream.value(<DailyLog>[])),
          regimensProvider.overrideWith(
            (ref) => Stream.value(<ContraceptionRegimen>[]),
          ),
          reportsProvider.overrideWithValue(reports),
          clockProvider.overrideWithValue(() => DateTime(2026, 7, 15, 10)),
        ],
        child: const CycleReportScreen(),
      ),
    );

void main() {
  testApp('an empty report says what is missing', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.open(Routes.cycleReport);

    for (final text in [
      'Private cycle report',
      'GENERATED JUL 15',
      'Your cycle, in context.',
      '0 completed cycles',
      'No completed cycle yet',
      'No flow episodes logged yet',
      'No repeatable pattern yet',
      'No comparable phase summary yet',
      'Symptoms, moods, and events will appear here after you log them.',
      'Print or save as PDF',
      'Printing and PDF export are not available in this version yet.',
    ]) {
      expect(find.text(text), findsOneWidget, reason: text);
    }
    expect(find.textContaining('insufficient-data'), findsNWidgets(2));
    expect(find.textContaining('Contraception context'), findsNothing);
    expect(app.tester.widget<Pressable>(_button('Export report')).onTap, null);
    expect(_button('Share report'), findsNothing);

    await app.tap(_button('Close cycle report'));
    expect(find.byType(CycleReportScreen), findsNothing);
  });

  testApp('a report describes the logged cycles', (app) async {
    await app.seed(settings: onboarded, logs: periodLogs);
    await app.start();
    await app.open(Routes.cycleReport);

    expect(find.text('2 completed cycles'), findsOneWidget);
    expect(find.text('28–28'), findsOneWidget);
    expect(find.text('3 logged episodes'), findsOneWidget);
    expect(
      find.text('latest 6 · 2 available · insufficient-data'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Recent cycle lengths: 28 days, 28 days'),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel('Jul 1: 5 days, heaviest flow medium'),
      findsOneWidget,
    );
  });

  testApp('patterns open, and contraception and safety are shown', (app) async {
    await app.seed(
      settings: onboarded,
      logs: [
        ..._checkIns,
        {
          'date': '2026-07-14',
          'safetyCheckIn': {'thoughtsOfSelfHarm': true},
        },
      ],
    );
    await app.tester.runAsync(
      () => app.store.addContraceptionRegimen({
        'method': 'combined-pill-patch-ring',
        'startDate': '2026-03-01',
      }),
    );
    await app.start();
    await app.open(Routes.cycleReport);

    final result = evaluateSafetyTriage(
      buildSafetyTriageInput(const SafetyCheckIn({'thoughtsOfSelfHarm': true})),
    );
    expect(find.text(result.headline), findsOneWidget);
    expect(find.text('Jul 14: ${result.headline}'), findsOneWidget);
    expect(
      find.textContaining('Combined pill, patch, or ring (Mar 1–present).'),
      findsOneWidget,
    );
    expect(find.text('Menstrual · 2 Cycles'), findsOneWidget);
    expect(find.text('6/6'), findsOneWidget);
    expect(find.text('BBT readings'), findsOneWidget);

    const title = 'Cramps shows up during bleeding days';
    expect(find.text(title), findsOneWidget);
    expect(find.textContaining('Why this appeared'), findsNothing);
    await app.tap(find.text(title));
    expect(find.textContaining('Why this appeared'), findsOneWidget);
    await app.tap(find.text(title));
    expect(find.textContaining('Why this appeared'), findsNothing);
  });

  testApp('the report fits at double text size', (app) async {
    await app.seed(settings: onboarded, logs: _checkIns);
    await app.start(textScale: 2);
    await app.open(Routes.cycleReport);
    await app.tap(find.text('Cramps shows up during bleeding days'));
    await app.tap(find.text('Print or save as PDF'));
    expect(app.tester.takeException(), isNull);
  });

  testWidgets('print and share call the report service', (tester) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    final reports = _Reports();
    await _pumpWith(tester, reports);

    await tester.tap(_button('Export report'));
    await tester.tap(_button('Share report'));
    await tester.ensureVisible(find.text('Print or save as PDF'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Print or save as PDF'));
    await tester.pumpAndSettle();

    expect(reports.calls, [
      'print Selenya private cycle report',
      'share Selenya private cycle report',
      'print Selenya private cycle report',
    ]);
    expect(find.textContaining('not available'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    debugDefaultTargetPlatformOverride = null;
  });

  testWidgets('a failed export says so in plain words', (tester) async {
    await _pumpWith(tester, _Reports(fails: true));
    await tester.tap(_button('Export report'));
    await tester.pumpAndSettle();
    expect(
      find.text('The report export sheet could not open. Please try again.'),
      findsOneWidget,
    );
    await tester.pumpWidget(const SizedBox());
  });
}
