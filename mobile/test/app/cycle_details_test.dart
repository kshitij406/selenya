import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/info.dart';
import 'package:selenya/ui/design/cycles_screen.dart';
import 'package:selenya/ui/design/day_strip.dart';
import 'package:selenya/ui/design/line_chart.dart';
import 'package:selenya/ui/design/petal_chart.dart';
import 'package:selenya/ui/design/summary_model.dart';
import 'package:selenya/ui/screens/bleeding.dart';
import 'package:selenya/ui/screens/completeness.dart';
import 'package:selenya/ui/screens/repeats.dart';
import 'package:selenya/ui/screens/summary.dart';
import 'package:selenya/ui/screens/symptoms.dart';
import 'package:selenya/ui/screens/temperature.dart';

import '../support/app.dart';
import '../support/contrast.dart';
import '../support/ui.dart';

/// Eight completed cycles ending with a period on 1 July, with temperatures,
/// ovulation tests and complete check-ins. The same as graphs_test.dart.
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

/// Cramps on the first days of each period, with later symptom-free check-ins.
/// The same as cycle_report_test.dart.
final _checkIns = [
  for (final month in ['05-06', '06-03', '07-01'])
    for (final offset in [0, 1, 2, 9, 10, 11])
      {
        'date': addDays('2026-$month', offset),
        'checkInComplete': true,
        if (offset < 3) 'flow': 'heavy',
        if (offset < 3) 'symptoms': ['Cramps'],
        if (offset == 0) 'bbt': 3650,
        if (offset == 1) 'opk': 'positive',
      },
];

const _selfHarm = {
  'date': '2026-07-14',
  'safetyCheckIn': {'thoughtsOfSelfHarm': true},
};

const _pages = {
  'Bleeding': (Routes.bleeding, BleedingScreen),
  'Symptoms': (Routes.symptoms, SymptomsScreen),
  'Symptoms by phase': (Routes.symptomsByPhase, SymptomsByPhaseScreen),
  'Temperature': (Routes.temperature, TemperatureScreen),
  'Ovulation tests': (Routes.ovulationTests, OvulationTestsScreen),
  'Data completeness': (Routes.completeness, CompletenessScreen),
  'All patterns': (Routes.repeats, RepeatsScreen),
};

Future<void> _start(
  TestApp app, {
  Map<String, String> settings = onboarded,
  List<JsonMap> logs = const [],
  double textScale = 1,
}) async {
  await app.seed(settings: settings, logs: logs);
  await app.start(textScale: textScale);
}

Future<void> _back(TestApp app) => app.tap(find.bySemanticsLabel('Back').last);

/// Opens [route], runs [check], reads how it is [counted] and comes back.
Future<void> _visit(
  TestApp app,
  String route,
  void Function() check, {
  String? counted,
}) async {
  await app.open(route);
  check();
  if (counted != null) await _counted(app, counted);
  await _back(app);
}

/// Opens the info button at the top, finds [words] in it and closes it.
Future<void> _counted(TestApp app, String words) async {
  await app.tap(find.bySemanticsLabel('How this is counted'));
  expect(find.textContaining(words), findsOneWidget);
  await app.tap(find.text('Close'));
}

void _shows(List<String> texts) {
  for (final text in texts) {
    expect(find.text(text, findRichText: true), findsOneWidget, reason: text);
  }
}

void main() {
  testApp('every page is one tap from Cycles, with nothing logged', (
    app,
  ) async {
    await _start(app);
    await app.tap(find.bySemanticsLabel('Cycles'));
    for (final MapEntry(key: row, value: (_, page)) in _pages.entries) {
      await app.tap(find.text(row));
      expect(find.byType(page), findsOneWidget, reason: row);
      await _back(app);
    }
    expect(find.text('Cycle length'), findsOneWidget);
    await _counted(app, 'Missing days are never filled in');
    expect(find.text('Cycle report'), findsNothing);
    expect(find.text('Graphs'), findsNothing);
    expect(find.text('Contraception'), findsNothing);
  });

  testApp('with nothing logged every page explains itself', (app) async {
    await _start(app);
    await _visit(app, Routes.cycleLength, () {
      _shows(['No completed cycle yet']);
    });
    await _visit(app, Routes.bleeding, () {
      _shows(['No flow episodes logged yet']);
      expect(find.byType(PetalChart), findsNothing);
    });
    await _visit(app, Routes.symptoms, () {
      _shows([
        'Nothing logged yet',
        'Symptoms, moods, and events will appear here after you log them.',
      ]);
    });
    await _visit(app, Routes.symptomsByPhase, () {
      _shows(['No comparable phase summary yet', '0 check-ins']);
    });
    await _visit(app, Routes.temperature, () {
      _shows(['Three readings unlock the line']);
      expect(find.byType(LineChart), findsNothing);
      expect(find.text('Latest reading'), findsNothing);
    });
    await _visit(app, Routes.ovulationTests, () {
      _shows(['No ovulation tests logged yet', '0']);
    });
    await _visit(app, Routes.completeness, () {
      _shows(['0% complete', '0 complete check-ins', '0 days with any entry']);
    });
    await _visit(app, Routes.repeats, () {
      _shows(['No repeatable pattern yet']);
    });
  });

  testApp('three periods give averages, episodes and symptoms', (app) async {
    await _start(
      app,
      logs: [
        for (final log in periodLogs)
          {
            ...log,
            if ('${log['date']}'.endsWith('-03')) 'moods': ['Calm'],
          },
      ],
    );
    await _visit(app, Routes.cycleLength, () {
      _shows(['28 days', 'Every one 28 days']);
      for (final start in ['May 6', 'June 3']) {
        expect(
          find.bySemanticsLabel('Started $start, 28 days'),
          findsOneWidget,
        );
      }
      expect(find.textContaining('At least 3 completed'), findsOneWidget);
    }, counted: 'Completed cycles logged: 2.');
    await _visit(app, Routes.bleeding, () {
      _shows(['3 logged episodes', '5 days']);
      expect(find.text('5 days, heaviest flow: medium'), findsNWidgets(3));
      expect(
        find.bySemanticsLabel('July 1: 5 days, heaviest flow: medium'),
        findsOneWidget,
      );
    }, counted: 'at most two days without one');
    await _visit(
      app,
      Routes.symptoms,
      () => _shows(['Calm', '2 days']),
      counted: 'counts once for every day',
    );
    await _visit(app, Routes.completeness, () {
      _shows(['0 complete check-ins', '15 days with any entry']);
      expect(find.byType(DayStrip), findsNWidgets(2));
    }, counted: 'Entry coverage counts');
  });

  testApp('the window switch changes the cycles described', (app) async {
    await _start(app, logs: _history());
    await app.open(Routes.cycleLength);
    PetalChart chart() => app.tester.widget(find.byType(PetalChart));
    expect(chart().petals, hasLength(6));
    _shows(['27.5 days', 'Shortest 25, longest 30']);
    expect(find.textContaining('shorter, by about 1 day'), findsOneWidget);
    await app.tap(find.text('12 cycles'));
    expect(chart().petals, hasLength(8));
    _shows(['30.6 days', 'Shortest 25, longest 40']);
    expect(find.textContaining('shorter, by about 2.2 days'), findsOneWidget);
  });

  testApp('check-ins, temperatures and tests are summarised', (app) async {
    await _start(app, logs: _history());
    await _visit(app, Routes.symptomsByPhase, () {
      _shows(['3 of 3 check-ins', 'During bleeding days · 3 cycles']);
      _shows(['2 check-ins']);
    }, counted: 'Unlogged and partial days');
    await _visit(app, Routes.temperature, () {
      _shows(['36.41 °C', '3 readings', 'July 10']);
      expect(find.text('July 12'), findsNWidgets(2));
      expect(
        find.bySemanticsLabel(
          RegExp('Basal temperature readings from 36.20 to 36.41 degrees'),
        ),
        findsOneWidget,
      );
    }, counted: 'confirms pregnancy');
    await _visit(app, Routes.ovulationTests, () {
      _shows(['1', 'July 11', 'Positive']);
    }, counted: 'confirms pregnancy');
    await _visit(app, Routes.completeness, () => _shows(['2% complete']));
    await _visit(app, Routes.bleeding, () {
      expect(find.textContaining('heaviest flow: clots'), findsOneWidget);
    });
  });

  testApp('patterns open, and contraception and safety are shown', (app) async {
    await app.seed(settings: onboarded, logs: [..._checkIns, _selfHarm]);
    await app.tester.runAsync(
      () => app.store.addContraceptionRegimen({
        'method': 'combined-pill-patch-ring',
        'startDate': '2026-03-01',
      }),
    );
    await app.start();
    await app.tap(find.bySemanticsLabel('Cycles'));

    final result = evaluateSafetyTriage(
      buildSafetyTriageInput(const SafetyCheckIn({'thoughtsOfSelfHarm': true})),
    );
    _shows([result.headline, result.action, 'Jul 14: ${result.headline}']);
    expect(
      find.textContaining('Combined pill, patch, or ring (Mar 1, 2026 to '),
      findsOneWidget,
    );

    await _visit(app, Routes.symptomsByPhase, () {
      _shows(['During bleeding days · 2 cycles', '6 of 6 check-ins']);
    });
    await _visit(app, Routes.symptoms, () => _shows(['Cramps', '9 days']));
    await _visit(app, Routes.temperature, () => _shows(['3 readings']));

    const title = 'Cramps shows up during bleeding days';
    await app.open(Routes.repeats);
    expect(find.text('Why this appeared'), findsNothing);
    await app.tap(find.text(title));
    _shows(['Why this appeared', 'Confidence', 'Association only']);
    await _back(app);
    await _back(app);

    // The same page from the row on Cycles.
    await app.tap(find.text(title).first);
    expect(find.byType(PatternScreen), findsOneWidget);
    _shows(['Why this appeared']);
  });

  testApp('signals that share a day are listed with Symptoms', (app) async {
    await _start(
      app,
      logs: [
        for (final log in _checkIns)
          {
            ...log,
            if (log['symptoms'] != null) 'moods': ['Calm'],
          },
      ],
    );
    await app.open(Routes.symptoms);
    await app.tap(find.text('Calm and Cramps often share a day'));
    _shows(['Why this appeared']);
  });

  testApp('safety answers older than 90 days show no notice', (app) async {
    await _start(
      app,
      logs: [
        {..._selfHarm, 'date': '2026-04-01'},
      ],
    );
    await app.tap(find.bySemanticsLabel('Cycles'));
    expect(find.textContaining('Apr 1:'), findsNothing);
  });

  testApp('a partner can read every page', (app) async {
    await _start(
      app,
      settings: {...onboarded, SK.partnerViewerMode: 'true'},
      logs: _checkIns,
    );
    await app.tap(find.bySemanticsLabel('Cycles'));
    for (final MapEntry(key: row, value: (_, page)) in _pages.entries) {
      await app.tap(find.text(row));
      expect(find.byType(page), findsOneWidget, reason: row);
      expect(app.tester.takeException(), isNull);
      await _back(app);
    }
  });

  testWidgets('after an ended pregnancy Cycles offers no averages', (
    tester,
  ) async {
    await pumpScreen(
      tester,
      CyclesScreen(
        model: SummaryModel(
          today: '2026-07-15',
          logs: [
            for (final log in [..._checkIns, _selfHarm]) DailyLog(log),
          ],
          profile: createDefaultHealthProfile('2026-07-15'),
          ended: PregnancyEnd.loss,
        ),
        onOpen: (_) {},
        onLog: (_) {},
        onSafetyCheck: () {},
      ),
    );
    for (final row in [..._pages.keys, 'Cycle length', 'What repeats']) {
      expect(find.text(row), findsNothing, reason: row);
    }
    expect(find.byType(InfoButton), findsNothing);
    expect(find.textContaining('Jul 14:'), findsOneWidget);
  });

  testWidgets('after an ended pregnancy a page keeps only logged facts', (
    tester,
  ) async {
    final logs = [for (final log in _checkIns) DailyLog(log)];
    for (final (page, shown) in [
      (const BleedingScreen(), 'Started July 1'),
      (const TemperatureScreen(), '36.5 °C'),
      (const OvulationTestsScreen(), 'Positive'),
      (const SymptomsScreen(), 'Patterns are off'),
      (const RepeatsScreen(), 'Patterns are off'),
    ]) {
      await pumpScreen(
        tester,
        ProviderScope(
          overrides: [
            summaryProvider.overrideWithValue(
              SummaryModel(
                today: '2026-07-15',
                logs: logs,
                profile: createDefaultHealthProfile('2026-07-15'),
                ended: PregnancyEnd.loss,
              ),
            ),
            logsProvider.overrideWithValue(AsyncData(logs)),
            clockProvider.overrideWithValue(() => DateTime(2026, 7, 15, 10)),
          ],
          child: page,
        ),
      );
      expect(find.text(shown), findsWidgets, reason: shown);
      expect(find.byType(PetalChart), findsNothing);
      expect(find.byType(LineChart), findsNothing);
      expect(find.textContaining('average'), findsNothing);
      await tester.pumpWidget(const SizedBox());
    }
  });

  for (final dark in [false, true]) {
    for (final large in [false, true]) {
      final mode =
          '${dark ? 'dark' : 'light'}${large ? ', small and large' : ''}';
      testApp('every page can be read in $mode', (app) async {
        if (dark) {
          app.tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await _start(
          app,
          logs: [..._history(), _selfHarm],
          textScale: large ? 2 : 1,
        );
        if (large) app.tester.view.physicalSize = const Size(320, 640);
        void readable() {
          expect(app.tester.takeException(), isNull);
          expect(unreadableTexts(app.tester), isEmpty);
        }

        await app.tap(find.bySemanticsLabel('Cycles'));
        readable();
        for (final (route, _) in _pages.values) {
          await _visit(app, route, readable);
        }
        await app.open(Routes.repeats);
        final rows = find.byType(PatternRow);
        if (rows.evaluate().isNotEmpty) {
          await app.tap(rows.first);
          readable();
        }
      });
    }
  }

  testApp('the empty pages fit at double text size', (app) async {
    await _start(app, textScale: 2);
    app.tester.view.physicalSize = const Size(320, 640);
    for (final (route, _) in _pages.values) {
      await _visit(app, route, () {
        expect(app.tester.takeException(), isNull);
        expect(unreadableTexts(app.tester), isEmpty);
      });
    }
  });
}
