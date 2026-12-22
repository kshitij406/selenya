import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/screens/cycle_report.dart';
import 'package:selenya/ui/screens/perimenopause.dart';
import 'package:selenya/ui/screens/pregnancy.dart';
import 'package:selenya/ui/screens/support_prompt.dart';
import 'package:selenya/ui/screens/ttc.dart';

import '../support/app.dart';

void main() {
  testApp('trying to conceive shows ovulation and opens its page', (app) async {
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
    await app.tap(find.textContaining('Ovulation estimated in'));
    expect(find.byType(TtcScreen), findsOneWidget);
  });

  testApp('perimenopause shows its own card and opens its page', (app) async {
    await app.seed(settings: {...onboarded, SK.goal: 'peri'});
    await app.start();
    expect(find.text('Midlife tracking'), findsOneWidget);
    expect(find.text('Notice the pattern'), findsOneWidget);
    await app.tap(find.text('What’s important today? Learn more'));
    expect(find.byType(CycleReportScreen), findsOneWidget);
    await app.tap(find.bySemanticsLabel('Close cycle report'));
    await app.tap(find.text('Ready for your first check-in'));
    expect(find.byType(PerimenopauseScreen), findsOneWidget);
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
    expect(find.text('12 weeks, 2 days'), findsOneWidget);
    await app.tap(find.text('Due 2027-01-25'));
    expect(find.byType(PregnancyScreen), findsOneWidget);
  });

  testApp('pregnancy without a date asks for one', (app) async {
    await app.seed(settings: {...onboarded, SK.goal: 'pregnancy'});
    await app.start();
    expect(find.textContaining('Add or check your pregnancy'), findsOneWidget);
    expect(find.textContaining('weeks,'), findsNothing);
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
