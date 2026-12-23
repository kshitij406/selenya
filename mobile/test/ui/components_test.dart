import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/legacy_migration.dart';
import 'package:selenya/domain/engine/safety.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/ui/components/basics.dart';
import 'package:selenya/ui/components/icons.dart';
import 'package:selenya/ui/components/safety_banner.dart';
import 'package:selenya/ui/components/startup_error.dart';
import 'package:selenya/ui/design/tokens.dart' as tokens;
import 'package:selenya/ui/screens/support_prompt.dart';
import 'package:selenya/ui/screens/update_notice.dart';

import '../support/contrast.dart';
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

  for (final brightness in Brightness.values) {
    Future<void> small(WidgetTester tester, Widget home) async {
      await tester.runAsync(loadFonts);
      usePhone(tester, size: const Size(320, 568));
      tester.platformDispatcher.textScaleFactorTestValue = 2;
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      await tester.pumpWidget(
        MaterialApp(theme: tokens.designTheme(brightness), home: home),
      );
      await tester.pumpAndSettle();
    }

    void readable(WidgetTester tester) {
      expect(tester.takeException(), isNull);
      expect(unreadableTexts(tester), isEmpty);
    }

    testWidgets('startup error offers to leave records out, $brightness', (
      tester,
    ) async {
      List<UnreadableRecord>? left;
      await small(
        tester,
        StartupErrorScreen(
          error: const LegacyMigrationFailed(
            'unreadable',
            canLeaveOut: [(kind: RecordKind.settings, id: SK.pinHash)],
          ),
          onRetry: () {},
          onLeaveOut: (records) => left = records,
        ),
      );
      readable(tester);
      expect(find.textContaining('Please don’t uninstall'), findsOneWidget);
      final button = find.text('Continue without 1 record');
      await tester.scrollUntilVisible(
        button,
        200,
        scrollable: find.byType(Scrollable).first,
      );
      readable(tester);
      expect(
        find.textContaining('Backup and export on You lets you try again'),
        findsOneWidget,
      );
      await tester.tap(button);
      expect(left, hasLength(1));
    });

    testWidgets('update notice and support sheet fit, $brightness', (
      tester,
    ) async {
      final opened = <Uri>[];
      late BuildContext page;
      await small(
        tester,
        Scaffold(
          body: Builder(
            builder: (context) {
              page = context;
              return const SizedBox();
            },
          ),
        ),
      );
      var closed = false;
      unawaited(
        showUpdateNotice(
          page,
          shared: true,
          subscriptionToken: true,
        ).then((_) => closed = true),
      );
      await tester.pumpAndSettle();
      readable(tester);
      expect(find.textContaining('delete the copy you shared'), findsOneWidget);
      expect(find.textContaining('export a file in You.'), findsOneWidget);
      await tester.tap(find.text('Got it'));
      await tester.pumpAndSettle();
      expect(closed, isTrue);

      for (final button in [
        'Rate on Play Store',
        'Support on Ko-fi',
        'Not now',
      ]) {
        unawaited(showSupportPrompt(page, (uri) async => opened.add(uri)));
        await tester.pumpAndSettle();
        readable(tester);
        await tester.ensureVisible(find.text(button));
        await tester.pumpAndSettle();
        await tester.tap(find.text(button));
        await tester.pumpAndSettle();
        expect(find.text('Enjoying Selenya?'), findsNothing);
      }
      expect(opened, [playStoreUri, koFiUri]);
    });
  }
}
