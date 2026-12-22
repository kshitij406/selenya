import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/cycle_report.dart';
import 'package:selenya/ui/screens/insights.dart';
import 'package:selenya/ui/screens/perimenopause.dart';
import 'package:selenya/ui/screens/pregnancy.dart';
import 'package:selenya/ui/screens/settings.dart';
import 'package:selenya/ui/screens/support_prompt.dart';
import 'package:selenya/ui/screens/ttc.dart';

import '../support/app.dart';

void main() {
  testApp('trying to conceive shows the fertile days and opens its page', (
    app,
  ) async {
    await app.seed(
      settings: {...onboarded, SK.goal: 'ttc'},
      // Moved later, so ovulation is still ahead on 15 July.
      logs: [
        for (final log in periodLogs)
          {
            ...log,
            'date': DateTime.parse('${log['date']}T12:00:00Z')
                .add(const Duration(days: 8))
                .toIso8601String()
                .substring(0, 10),
          },
      ],
    );
    await app.start();
    expect(find.text('Fertile days'), findsWidgets);
    await app.tap(find.text('Trying to conceive'));
    expect(find.byType(TtcScreen), findsOneWidget);
  });

  testApp('perimenopause shows its own card and opens its page', (app) async {
    await app.seed(settings: {...onboarded, SK.goal: 'peri'});
    await app.start();
    await app.tap(find.text('Ready for your first check-in'));
    expect(find.byType(PerimenopauseScreen), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Close perimenopause view'));
    await app.tap(find.text('No period estimate'));
    expect(find.byType(CycleReportScreen), findsOneWidget);
  });

  testApp('pregnancy shows the week and opens its page', (app) async {
    await app.seed(
      settings: {
        ...onboarded,
        SK.goal: 'pregnancy',
        SK.pregnancyLMP: '2026-04-20',
      },
    );
    await app.start();
    expect(find.textContaining('weeks, 2 days'), findsOneWidget);
    expect(find.text('Log period'), findsNothing);
    await app.tap(find.text('What to expect at 12 weeks'));
    expect(find.byType(PregnancyScreen), findsOneWidget);
  });

  testApp('pregnancy without a date asks for one', (app) async {
    await app.seed(settings: {...onboarded, SK.goal: 'pregnancy'});
    await app.start();
    expect(find.textContaining('Add or check your pregnancy'), findsOneWidget);
    expect(find.textContaining('weeks,'), findsNothing);
  });

  testApp('articles and Settings open from Summary, also in pregnancy', (
    app,
  ) async {
    await app.seed(settings: {...onboarded, SK.goal: 'pregnancy'});
    await app.start();
    await app.tap(find.text('All articles and assistant'));
    expect(find.byType(InsightsScreen), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Back'));
    await app.tap(find.bySemanticsLabel('Settings'));
    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testApp('leaving asks for support once and opens its links', (app) async {
    await app.seed(settings: onboarded);
    await app.start();
    await app.tester.binding.handlePopRoute();
    await app.settle();
    expect(find.text('Enjoying Selenya?'), findsOneWidget);
    await app.tap(find.text('Rate on Play Store'));
    expect(app.device.opened, [playStoreUri]);
    expect(find.text('Enjoying Selenya?'), findsNothing);

    await app.tester.binding.handlePopRoute();
    await app.settle();
    expect(find.text('Enjoying Selenya?'), findsNothing);
    expect(
      await app.tester.runAsync(() => app.store.setting(SK.supportPromptShown)),
      '1',
    );
  });
}
