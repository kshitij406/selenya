// Opens every screen of the app one after the other, for the picture test and
// the check of the shared values.
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/domain/content/articles.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/design/wheel.dart';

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
    Routes.details,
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

/// Turns the wheel of setup from its prompt, below this year, to [year].
Future<void> chooseYear(TestApp app, int year) async {
  await app.tester.ensureVisible(find.byType(NumberWheel));
  await app.settle();
  final rows = app.now.year + 1 - year;
  final height = app.tester.getSize(find.byType(NumberWheel)).height / 5;
  await app.tester.drag(find.byType(NumberWheel), Offset(0, rows * height));
  await app.settle();
}

/// Goes to a year as a screen reader does, one step at a time.
Future<void> stepToYear(TestApp app, int year) async {
  final wheel = find.semantics.byLabel('Year of birth');
  for (var i = 0; i < 130; i++) {
    final now = int.tryParse(wheel.evaluate().single.value);
    if (now == year) return;
    now != null && now < year
        ? app.tester.semantics.increase(wheel)
        : app.tester.semantics.decrease(wheel);
    await app.settle();
  }
  fail('$year was not reached');
}

/// Every page of setup for one goal, answering what has to be answered. Stops
/// on the last page and gives how many there were.
Future<int> visitSetup(TestApp app, String goal, See see) async {
  Future<void> press(String text) => app.tap(find.text(text).last);
  bool on(String title) => find.text(title).evaluate().isNotEmpty;
  for (var page = 1; page < 20; page++) {
    await see('setup-$page');
    if (on('Open Selenya')) return page;
    if (on('Welcome to Selenya')) {
      await press('Store my selected health information locally');
      await press('Get started');
    } else if (on('What should Selenya follow?')) {
      await press(goal);
      await press('Continue');
    } else if (on('What year were you born?')) {
      await chooseYear(app, 1994);
      await see('setup-$page-chosen');
      await press('Continue');
    } else if (on('Are you using contraception now?')) {
      await press('None');
      await press('Continue');
    } else if (on('When did your last period start?')) {
      await press('1');
      await press('It was July 1');
    } else if (on('How long is your cycle, usually?')) {
      await press('Continue');
    } else if (on('Have you been told you have any of these?')) {
      await press('None of these');
    } else if (on('Which date should your timeline start from?')) {
      await press('Choose a date');
      await press('1');
      await press('OK');
      await press('Continue');
    } else {
      fail('An unknown page of setup');
    }
  }
  fail('Setup did not end');
}

const setupGoals = [
  'Understand my cycle',
  'Try to conceive',
  'Follow my pregnancy',
  'Follow perimenopause',
];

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
