// Runs on a device with the real encrypted database and Keystore/Keychain.
// It DELETES the app's data on that device first, so use an emulator only.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/app.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/dates.dart';
import 'package:selenya/domain/engine/cycle.dart';
import 'package:selenya/services/secure_vault.dart';
import 'package:selenya/ui/design/wheel.dart';

Future<ProviderContainer> _open(WidgetTester tester) async {
  final container = ProviderContainer();
  await tester.pumpWidget(
    UncontrolledProviderScope(
      key: UniqueKey(),
      container: container,
      child: const SelenyaApp(),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> _close(WidgetTester tester, ProviderContainer container) async {
  await tester.pumpWidget(const SizedBox());
  final store = container.read(storeProvider);
  container.dispose();
  await store.close();
}

/// Database and Keystore work does not count as an animation to settle.
Future<void> _waitFor(WidgetTester tester, Finder finder) async {
  for (var i = 0; i < 100 && finder.evaluate().isEmpty; i++) {
    await tester.pump(const Duration(milliseconds: 100));
  }
  expect(finder, findsWidgets);
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('set up, log a period, see an estimate, restart', (tester) async {
    const allowed = bool.fromEnvironment('ERASE_DEVICE_DATA');
    if (!allowed) fail('Pass --dart-define=ERASE_DEVICE_DATA=true.');
    final old = HealthStore(
      AppDatabase.onDevice(),
      const PlatformSecureVault(),
    );
    await old.eraseEverything();
    await old.close();

    var container = await _open(tester);
    Future<void> press(String text) async {
      await _waitFor(tester, find.text(text));
      final target = find.text(text).last;
      await tester.ensureVisible(target);
      await tester.pumpAndSettle();
      await tester.tap(target);
      await tester.pumpAndSettle();
    }

    await press('Store my selected health information locally');
    await press('Get started');
    await press('Understand my cycle');
    await press('Continue');
    // The wheel starts on "Choose a year", below this year.
    await _waitFor(tester, find.byType(NumberWheel));
    await tester.drag(
      find.byType(NumberWheel),
      Offset(0, (DateTime.now().year + 1 - 1994) * 48),
    );
    await tester.pumpAndSettle();
    await press('Continue');
    await press('None');
    await press('Continue');
    await press('I don’t remember');
    await press('Not sure');
    await press('None of these');
    await press('Open Selenya');
    await _waitFor(tester, find.text('Log period'));

    // An earlier period, then today's through Log.
    final store = container.read(storeProvider);
    final today = isoDateOf(DateTime.now());
    await store.putDailyLog(
      (await store.dailyLog(today) ?? DailyLog.empty(today)).copyWith({
        'date': addDays(today, -28),
        'flow': 'medium',
      }),
    );
    await tester.tap(find.bySemanticsLabel('Log today'));
    await _waitFor(tester, find.text('Medium'));
    await press('Medium');
    await press('Save');
    await _waitFor(tester, find.text('Saved'));
    await tester.tap(find.bySemanticsLabel('Close'));
    await _waitFor(tester, find.text('Period logged'));
    expect(find.textContaining('Period estimate '), findsOneWidget);

    await _close(tester, container);
    container = await _open(tester);
    await _waitFor(tester, find.text('Period logged'));
    expect(find.textContaining('Period estimate '), findsOneWidget);
    final logs = await container.read(storeProvider).dailyLogs();
    expect(logs.map((log) => log.date), [addDays(today, -28), today]);
    await _close(tester, container);
  });
}
