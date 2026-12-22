import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/ui/components/app_sheet.dart';
import 'package:selenya/ui/components/basics.dart';
import 'package:selenya/ui/components/icons.dart';
import 'package:selenya/ui/components/safety_banner.dart';
import 'package:selenya/ui/components/startup_error.dart';

import '../support/ui.dart';

Widget _gallery() => Scaffold(
  body: PaperBackground(
    child: AppPage(
      gap: 18,
      children: [
        const Row(children: [SelenyaMark(size: 40, label: 'Selenya')]),
        const PageTitleBlock(
          kicker: 'Your patterns',
          title: 'Trends, not verdicts',
          text: 'Estimates from what you log. They change as you add more.',
        ),
        AppCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 14,
            children: [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  AppChip('Cramps', selected: true, onTap: () {}),
                  AppChip('Headache', selected: false, onTap: () {}),
                  AppChip('Egg white', selected: true, onTap: () {}),
                ],
              ),
              const AppField(
                label: 'Weight',
                child: TextField(decoration: InputDecoration(hintText: 'kg')),
              ),
              CtaButton('Log period', onTap: () {}),
              CtaButton('Not now', tone: CtaTone.secondary, onTap: () {}),
              const CtaButton('Disabled', onTap: null),
              SettingRow(
                title: 'Privacy',
                trailing: const Text('›'),
                onTap: () {},
              ),
            ],
          ),
        ),
        const SafetyBanner(
          SafetyTriageResult(urgency: SafetyUrgency.emergency, reasons: []),
        ),
      ],
    ),
  ),
);

void main() {
  testWidgets('components lay out at normal and large text', (tester) async {
    await pumpScreen(tester, _gallery());
    expect(tester.takeException(), isNull);
    const shot = String.fromEnvironment('SHOT');
    if (shot.isNotEmpty) {
      await expectLater(find.byType(Scaffold), matchesGoldenFile(shot));
    }
    await pumpScreen(tester, _gallery(), textScale: 2);
    expect(tester.takeException(), isNull);
  });

  testWidgets('sheet opens with a title and closes', (tester) async {
    await pumpScreen(
      tester,
      Scaffold(
        body: Builder(
          builder: (context) => CtaButton(
            'Open',
            onTap: () => showAppSheet<void>(
              context,
              title: 'Tuesday',
              builder: (_) => const Text('Body'),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    expect(find.text('Body'), findsOneWidget);
    await tester.tap(find.bySemanticsLabel('Close'));
    await tester.pumpAndSettle();
    expect(find.text('Body'), findsNothing);
  });

  testWidgets('startup error never shows the text of an unknown error', (
    tester,
  ) async {
    var retried = false;
    await pumpScreen(
      tester,
      StartupErrorScreen(
        error: const FormatException('flow: heavy on 2026-07-01'),
        onRetry: () => retried = true,
        onLeaveOut: (_) {},
      ),
    );
    expect(find.textContaining('heavy'), findsNothing);
    expect(find.text('FormatException'), findsOneWidget);
    await tester.tap(find.text('Reload Selenya'));
    expect(retried, isTrue);
    await pumpScreen(
      tester,
      StartupErrorScreen(
        error: const DatabaseKeyMissing(),
        onRetry: () {},
        onLeaveOut: (_) {},
      ),
    );
    expect(find.textContaining('key'), findsOneWidget);
  });
}
