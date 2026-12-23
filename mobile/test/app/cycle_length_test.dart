import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/info.dart';
import 'package:selenya/ui/design/petal_chart.dart';
import 'package:selenya/ui/design/segments.dart';
import 'package:selenya/ui/design/summary_model.dart';
import 'package:selenya/ui/design/tokens.dart';
import 'package:selenya/ui/screens/cycle_length.dart';
import 'package:selenya/ui/screens/summary.dart';

import '../support/app.dart';
import '../support/contrast.dart';

/// Periods of [days] days with [lengths] between them, the last from [last].
List<JsonMap> _periods(
  List<int> lengths, {
  String last = '2026-07-01',
  int days = 5,
}) {
  var start = last;
  final starts = [start];
  for (final length in lengths.reversed) {
    start = addDays(start, -length);
    starts.add(start);
  }
  return [
    for (final start in starts)
      for (var day = 0; day < days; day++)
        {'date': addDays(start, day), 'flow': 'medium'},
  ];
}

Future<void> _open(
  TestApp app, {
  Map<String, String> settings = onboarded,
  List<JsonMap> logs = const [],
  double textScale = 1,
}) async {
  await app.seed(settings: settings, logs: logs);
  await app.start(textScale: textScale);
  await app.open(Routes.cycleLength);
}

PetalChart _chart(WidgetTester tester) =>
    tester.widget<PetalChart>(find.byType(PetalChart));

void main() {
  testApp('without data it only says what is needed', (app) async {
    await _open(app);
    expect(find.text('No completed cycle yet'), findsOneWidget);
    expect(find.byType(PetalChart), findsNothing);
    expect(find.byType(Segments<int>), findsNothing);
    expect(find.text('Logged'), findsNothing);
    expect(find.byType(InfoButton), findsNothing);
  });

  testApp('a gap of more than 90 days is not a cycle', (app) async {
    await _open(app, logs: _periods([91]));
    expect(find.text('No completed cycle yet'), findsOneWidget);
  });

  testApp('one cycle has no average and no band', (app) async {
    await _open(app, logs: _periods([28]));
    expect(find.text('Started June 3'), findsOneWidget);
    expect(find.text('28 days'), findsOneWidget);
    expect(find.text('Average'), findsNothing);
    expect(find.textContaining('Shortest'), findsNothing);
    expect(find.byType(BandLegend), findsNothing);
    expect(_chart(app.tester).band, isNull);
    expect(_chart(app.tester).onSelect, isNull);
  });

  testApp('shows the average, the range and the two small cards', (app) async {
    await _open(
      app,
      logs: [
        ..._periods([29, 31, 28]),
        // Only finished check-ins of the last 90 days are counted.
        {'date': '2026-07-10', 'checkInComplete': true},
        {'date': '2026-07-11', 'checkInComplete': true},
        {'date': '2026-07-12', 'mood': 'calm'},
        {'date': '2026-01-01', 'checkInComplete': true},
      ],
    );
    expect(find.text('Average'), findsOneWidget);
    expect(find.text('29.3 days'), findsOneWidget);
    expect(find.text('Shortest 28, longest 31'), findsOneWidget);
    expect(find.text('From 28 to 31 days'), findsOneWidget);
    expect(_chart(app.tester).band, (28, 31));
    expect(find.text('5 days'), findsOneWidget);
    expect(find.text('average of the last 4 logged periods'), findsOneWidget);
    expect(find.text('2 of 90'), findsOneWidget);
    expect(find.textContaining('not a forecast'), findsOneWidget);
    expect(find.textContaining('usual'), findsNothing);
    expect(find.textContaining('Contraception'), findsNothing);
  });

  testApp('a tapped petal shows that cycle until tapped away', (app) async {
    await _open(app, logs: _periods([29, 31, 28]));
    Finder petal(String date, int days) =>
        find.bySemanticsLabel('Started $date, $days days');

    await app.tap(petal('May 3', 31));
    expect(find.text('Started May 3'), findsOneWidget);
    expect(find.text('31 days'), findsOneWidget);
    expect(find.text('Average'), findsNothing);
    await app.tap(find.text('Tap again for average'));
    expect(find.text('Average'), findsOneWidget);

    await app.tap(petal('June 3', 28));
    expect(find.text('28 days'), findsOneWidget);
    await app.tap(petal('June 3', 28));
    expect(find.text('29.3 days'), findsOneWidget);
  });

  testApp('the window is 6 or 12 cycles and is not stored', (app) async {
    // Six short cycles, then six long ones.
    await _open(
      app,
      logs: _periods([for (var i = 0; i < 6; i++) 22, ...List.filled(6, 32)]),
    );
    final before = await app.tester.runAsync(app.store.settings);
    expect(_chart(app.tester).petals, hasLength(6));
    expect(find.text('32 days'), findsOneWidget);
    expect(find.text('Every one 32 days'), findsOneWidget);
    await app.tap(find.bySemanticsLabel(RegExp('32 days')).first);
    await app.tap(find.text('12 cycles'));
    expect(_chart(app.tester).petals, hasLength(12));
    expect(find.text('Average'), findsOneWidget);
    expect(find.text('27 days'), findsOneWidget);
    expect(find.text('Shortest 22, longest 32'), findsOneWidget);
    expect(find.text('average of the last 12 logged periods'), findsOneWidget);
    expect(find.textContaining('getting longer, by about'), findsOneWidget);
    await app.tap(find.bySemanticsLabel('How this is counted'));
    expect(find.textContaining('Completed cycles logged: 12.'), findsOneWidget);
    await app.tap(find.text('Close'));
    expect(await app.tester.runAsync(app.store.settings), before);
  });

  testApp('says when there are too few cycles for a direction', (app) async {
    await _open(app, logs: _periods([28, 29]));
    expect(find.textContaining('At least 3 completed cycles'), findsOneWidget);
  });

  testApp('contraception in the last 90 days is noted', (app) async {
    await app.tester.runAsync(() async {
      for (final (method, start, end) in [
        ('hormonal-iud', '2026-01-05', null),
        ('implant', '2024-01-01', '2025-01-01'),
      ]) {
        await app.store.addContraceptionRegimen({
          'method': method,
          'startDate': start,
          'endDate': ?end,
        });
      }
    });
    await _open(app, logs: _periods([28, 29, 28]));
    expect(
      find.textContaining('Hormonal IUD (Jan 5, 2026 to present)'),
      findsOneWidget,
    );
    expect(find.textContaining('Implant'), findsNothing);
  });

  testApp('past cycles stay readable in a pregnancy', (app) async {
    await _open(
      app,
      settings: {
        ...onboarded,
        SK.goal: 'pregnancy',
        SK.pregnancyLMP: '2026-07-01',
      },
      logs: _periods([28, 29, 28]),
    );
    expect(find.byType(PetalChart), findsOneWidget);
    expect(find.text('Average'), findsOneWidget);
  });

  testApp('partner view reads the same page', (app) async {
    await _open(
      app,
      settings: {...onboarded, SK.partnerViewerMode: 'true'},
      logs: _periods([28, 29, 28]),
    );
    expect(app.container.read(partnerViewProvider).active, isTrue);
    expect(find.text('Average'), findsOneWidget);
    await app.tap(find.text('12 cycles'));
    expect(find.byType(PetalChart), findsOneWidget);
  });

  testWidgets('an ended pregnancy shows no averages or trends', (tester) async {
    final logs = [
      for (final log in _periods([28, 31])) DailyLog(log),
    ];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          summaryProvider.overrideWithValue(
            SummaryModel(
              today: '2026-07-15',
              logs: logs,
              profile: createDefaultHealthProfile('2026-07-15'),
              ended: PregnancyEnd.notSaid,
            ),
          ),
          logsProvider.overrideWithValue(AsyncData(logs)),
          regimensProvider.overrideWithValue(const AsyncData([])),
        ],
        child: MaterialApp(
          theme: designTheme(Brightness.light),
          home: const CycleLengthScreen(),
        ),
      ),
    );
    expect(find.text('Past cycles'), findsOneWidget);
    expect(find.text('31 days'), findsOneWidget);
    expect(find.textContaining('Average'), findsNothing);
    expect(find.byType(PetalChart), findsNothing);
    expect(find.textContaining('direction'), findsNothing);
  });

  for (final dark in [false, true]) {
    for (final large in [false, true]) {
      testApp('long and uneven cycles can be read'
          '${dark ? ' in the dark' : ''}'
          '${large ? ' at 320 wide with double text' : ''}', (app) async {
        if (dark) {
          app.tester.platformDispatcher.platformBrightnessTestValue =
              Brightness.dark;
          addTearDown(
            app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
          );
        }
        await app.seed(
          settings: onboarded,
          logs: _periods([21, 90, 34, 28, 45, 90, 26, 33, 29, 60, 90, 24]),
        );
        await app.start(textScale: large ? 2 : 1);
        if (large) app.tester.view.physicalSize = const Size(320, 640);
        await app.open(Routes.cycleLength);
        for (final window in ['6 cycles', '12 cycles']) {
          await app.tap(find.text(window));
          expect(app.tester.takeException(), isNull);
          expect(unreadableTexts(app.tester), isEmpty);
        }
        await app.tap(find.bySemanticsLabel(RegExp('90 days')).first);
        expect(find.text('Tap again for average'), findsOneWidget);
        expect(app.tester.takeException(), isNull);
        expect(unreadableTexts(app.tester), isEmpty);
      });
    }
  }

  testApp('the empty page can be read at large text', (app) async {
    await app.seed(settings: onboarded);
    await app.start(textScale: 2);
    app.tester.view.physicalSize = const Size(320, 640);
    await app.open(Routes.cycleLength);
    expect(app.tester.takeException(), isNull);
    expect(unreadableTexts(app.tester), isEmpty);
  });
}
