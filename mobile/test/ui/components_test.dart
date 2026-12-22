import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/ui/components/app_sheet.dart';
import 'package:selenya/ui/components/app_tab_bar.dart';
import 'package:selenya/ui/components/basics.dart';
import 'package:selenya/ui/components/date_strip.dart';
import 'package:selenya/ui/components/icons.dart';
import 'package:selenya/ui/components/safety_banner.dart';
import 'package:selenya/ui/components/startup_error.dart';

import '../support/ui.dart';

const _today = '2026-07-15';

final Prediction _prediction = predict(
  const EngineInput(
    periodStarts: ['2026-05-06', '2026-06-03', '2026-07-01'],
    ovulations: [],
    today: _today,
  ),
);

class _Strip extends StatefulWidget {
  const _Strip();
  @override
  State<_Strip> createState() => _StripState();
}

class _StripState extends State<_Strip> {
  var selected = _today;
  void select(String date) => setState(() => selected = date);

  @override
  Widget build(BuildContext context) => DateStrip(
    selectedDate: selected,
    today: _today,
    prediction: _prediction,
    loggedDates: const {'2026-07-13'},
    onSelect: select,
  );
}

Widget _gallery() => Scaffold(
  bottomNavigationBar: AppTabBar(active: AppTab.today, onSelect: (_) {}),
  body: PaperBackground(
    child: AppPage(
      gap: 18,
      children: [
        const Row(children: [SelenyaMark(size: 40, label: 'Selenya')]),
        const _Strip(),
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
                  AppChip('Cramps', icon: '⚡', selected: true, onTap: () {}),
                  AppChip('Headache', selected: false, onTap: () {}),
                  AppChip(
                    'Egg white',
                    selected: true,
                    teal: true,
                    onTap: () {},
                  ),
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

  testWidgets('date strip names its days and swipes by a week', (tester) async {
    final semantics = tester.ensureSemantics();
    await pumpScreen(tester, const Scaffold(body: _Strip()));
    expect(
      find.bySemanticsLabel(
        RegExp('^Wednesday, July 15, today, estimated ovulation'),
      ),
      findsOneWidget,
    );
    expect(
      find.bySemanticsLabel(
        RegExp('^Monday, July 13, period logged, estimated fertile window'),
      ),
      findsOneWidget,
    );
    String selected() =>
        tester.state<_StripState>(find.byType(_Strip)).selected;
    await tester.fling(find.byType(PageView), const Offset(-300, 0), 1200);
    await tester.pumpAndSettle();
    expect(selected(), '2026-07-22');
    await tester.fling(find.byType(PageView), const Offset(300, 0), 1200);
    await tester.pumpAndSettle();
    expect(selected(), _today);
    await tester.tap(find.bySemanticsLabel(RegExp('^Friday, July 17')));
    await tester.pumpAndSettle();
    expect(selected(), '2026-07-17');
    // Picking a day in another week moves the strip without changing the day.
    tester.state<_StripState>(find.byType(_Strip)).select('2026-09-02');
    await tester.pumpAndSettle();
    expect(selected(), '2026-09-02');
    expect(find.bySemanticsLabel(RegExp('^Wednesday, Sept')), findsOneWidget);
    semantics.dispose();
  });

  testWidgets('tab bar reports the active tab and taps', (tester) async {
    final semantics = tester.ensureSemantics();
    AppTab? tapped;
    await pumpScreen(
      tester,
      Scaffold(
        bottomNavigationBar: AppTabBar(
          active: AppTab.today,
          onSelect: (tab) => tapped = tab,
        ),
      ),
    );
    expect(
      tester.getSemantics(find.bySemanticsLabel('Today')),
      isSemantics(isButton: true, isSelected: true, hasTapAction: true),
    );
    await tester.tap(find.bySemanticsLabel('Trends'));
    expect(tapped, AppTab.graphs);
    semantics.dispose();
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
