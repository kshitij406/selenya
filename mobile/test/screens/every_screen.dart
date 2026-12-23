// Opens every screen of the app one after the other, for the picture test and
// the check of the shared values.
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/articles.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';

import '../support/app.dart';

/// Six made-up cycles with symptoms, moods, temperatures and tests.
final richLogs = <JsonMap>[
  for (final (index, start) in const [
    '2026-02-08',
    '2026-03-09',
    '2026-04-05',
    '2026-05-06',
    '2026-06-03',
    '2026-07-01',
  ].indexed)
    for (var day = 0; day < 15; day++)
      {
        'date': DateTime.parse(start)
            .add(Duration(days: day))
            .toIso8601String()
            .substring(0, 10),
        if (day < 4 + index % 2)
          'flow': const ['medium', 'heavy', 'medium', 'light', 'light'][day],
        if (day < 2 || day == 13) 'symptoms': ['Cramps'],
        if (day == 1) 'moods': ['Calm'],
        'bbt': 3640 + day * 2,
        if (day == 12) 'opk': 'positive',
        'checkInComplete': true,
      },
];

/// Gets the name of each screen once it is on show.
typedef See = Future<void> Function(String name);

Future<void> visitEveryScreen(TestApp app, See see) async {
  await see('summary');
  await app.tap(find.bySemanticsLabel('Calendar'));
  await see('calendar');
  await app.tap(find.bySemanticsLabel('Cycles'));
  await see('cycles');
  await app.tap(find.bySemanticsLabel('Summary').last);
  await app.openLog();
  await see('log');
  await app.tap(find.bySemanticsLabel('Close'));
  await app.settle();
  for (final route in [
    Routes.you,
    Routes.privacy,
    Routes.appearance,
    Routes.appIcon,
    Routes.haptics,
    for (final part in SettingsPart.values) Routes.settings(part),
    Routes.unreadable,
    Routes.insights,
    Routes.article(articles.first.slug),
    Routes.trackers,
    Routes.contraception,
    Routes.assistant,
    Routes.doctorReport,
    Routes.cycleLength,
    Routes.bleeding,
    Routes.symptoms,
    Routes.symptomsByPhase,
    Routes.temperature,
    Routes.ovulationTests,
    Routes.completeness,
    Routes.repeats,
    Routes.ttc,
    Routes.perimenopause,
    Routes.pregnancy,
  ]) {
    await app.open(route);
    await see(route.substring(1).replaceAll('/', '-'));
    app.container.read(routerProvider).pop();
    await app.settle();
  }
}

/// The screens that only some people see.
Future<void> visitVariants(TestApp app, String variant, See see) async {
  await see('summary-$variant');
  if (variant == 'empty') {
    await app.tap(find.bySemanticsLabel('Calendar'));
    await see('calendar-$variant');
    await app.tap(find.bySemanticsLabel('Cycles'));
    await see('cycles-$variant');
  }
}

/// Settings and days for each of [visitVariants].
final variants = <String, ({Map<String, String> settings, List<JsonMap> logs})>{
  'empty': (settings: onboarded, logs: const []),
  'one-period': (
    settings: onboarded,
    logs: [
      for (final log in periodLogs)
        if (log['date'].toString().startsWith('2026-07')) log,
    ],
  ),
  'trying': (settings: {...onboarded, SK.goal: 'ttc'}, logs: periodLogs),
  'perimenopause': (
    settings: {...onboarded, SK.goal: 'peri'},
    logs: periodLogs,
  ),
  'pregnancy': (
    settings: {
      ...onboarded,
      SK.goal: 'pregnancy',
      SK.pregnancyLMP: '2026-03-01',
    },
    logs: const [],
  ),
  'partner': (
    settings: {
      ...onboarded,
      SK.partnerViewerMode: 'true',
      SK.partnerViewerLabel: 'Alex',
    },
    logs: periodLogs,
  ),
};
