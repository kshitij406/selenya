import 'dart:async';

import 'package:flutter/widgets.dart' show Size, SizedBox;
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:selenya/app/app.dart';
import 'package:selenya/app/opening.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/domain/health_profile.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/device.dart';
import 'package:selenya/services/legacy_data.dart';
import 'package:selenya/services/native_services.dart';
import 'package:selenya/services/report_document.dart';

import 'memory_vault.dart';
import 'ui.dart';

class FakeDevice implements DeviceServices {
  final shared = <({String name, String text})>[];
  final opened = <Uri>[];
  var cleared = 0;
  String? picked;
  AppIconChoice? icon = AppIconChoice.selenya;

  /// Time since the phone was switched on.
  Duration Function() clock = () => Duration.zero;
  @override
  Future<Duration> uptime() async => clock();

  var direct = false;
  @override
  Future<bool> openedDirectly() async => direct;

  bool? hidden;
  @override
  Future<void> hidePages({required bool hide}) async => hidden = hide;
  @override
  Future<void> clearTemporaryFiles() async => cleared++;
  @override
  Future<AppIconChoice?> appIcon() async => icon;
  @override
  Future<void> setAppIcon(AppIconChoice icon) async => this.icon = icon;
  @override
  Future<String> timeZone() async => 'Europe/London';
  @override
  Future<void> shareFile(String name, String text, String mimeType) async =>
      shared.add((name: name, text: text));
  @override
  Future<String?> pickTextFile() async => picked;
  @override
  Future<bool> openLink(Uri uri) async {
    opened.add(uri);
    return true;
  }
}

class NoBiometrics implements BiometricService {
  const NoBiometrics();
  @override
  Future<BiometricStatus> status() async =>
      const BiometricStatus(available: false, enrolled: false, kind: 'none');
  @override
  Future<BiometricResult> authenticate(String reason) async =>
      (authenticated: false, errorCode: 'UNAVAILABLE');
}

/// Keeps what would have been printed or shared.
class FakeReports implements ReportService {
  FakeReports({this.fails = false});
  final bool fails;
  final printed = <ReportDocument>[];
  final shared = <ReportDocument>[];

  @override
  Future<void> print(ReportDocument report) async {
    printed.add(report);
    if (fails) throw StateError('no printer');
  }

  @override
  Future<void> share(ReportDocument report) async => shared.add(report);
}

/// A report as plain lines, for comparing.
List<String> reportLines(ReportDocument report) => [
  report.title,
  report.subtitle,
  for (final block in report.blocks)
    switch (block) {
      ReportHeading(:final text) => '# $text',
      ReportRow(:final label, :final value) => '$label: $value',
      ReportParagraph(:final title, :final text) =>
        title == null ? text : '$title: $text',
    },
];

/// The original app's data, or none. Throws [failure] while it is set.
class FakeLegacyData implements LegacyDataSource {
  FakeLegacyData([this.database]);
  LegacyDatabase? database;
  LegacyReadFailed? failure;
  var reads = 0;

  @override
  Future<bool> exists() async => database != null || failure != null;
  @override
  Future<LegacyDatabase?> read() async {
    reads++;
    if (failure case final error?) throw error;
    return database;
  }
}

/// The whole app on an in-memory database, on 15 July 2026.
class TestApp {
  TestApp(this.tester);
  final WidgetTester tester;
  final vault = MemoryVault();
  late final device = FakeDevice()
    ..clock = () => now.difference(DateTime(2026, 7));
  final reports = FakeReports();
  late final database = AppDatabase(NativeDatabase.memory());
  late final store = HealthStore(database, vault);
  DateTime now = DateTime(2026, 7, 15, 10);
  http.Client client = MockClient((_) async => http.Response('', 404));
  NotificationService? notifications;
  BiometricService biometrics = const NoBiometrics();
  WidgetService widgets = const UnavailableWidgets();
  final legacy = FakeLegacyData();

  /// Whether the opening plays at the start.
  bool opening = false;
  late ProviderContainer container;

  Future<void> seed({
    Map<String, String> settings = const {},
    List<JsonMap> logs = const [],
  }) => tester.runAsync(() async {
    for (final MapEntry(:key, :value) in settings.entries) {
      await store.setSetting(key, value);
    }
    for (final log in logs) {
      await store.putDailyLog(DailyLog(log));
    }
    // Setup cannot be finished without an answer to this.
    if (settings.containsKey(SK.onboarded) &&
        await store.record(RecordKind.healthProfiles, 'primary') == null) {
      await store.putHealthProfile(
        healthProfileFromLegacySettings(
          await store.settings(),
          '2025-01-01T08:00:00.000Z',
        ).json,
      );
      await store.putHealthProfile({
        'reproductive': {'contraception': 'none'},
      });
    }
  });

  /// Write test data before this. Afterwards the app's streams can stall writes
  /// made from outside the test's clock.
  Future<void> start({double textScale = 1}) async {
    await tester.runAsync(() async {
      await loadFonts();
      // The key and database have to be opened outside the test's clock, or
      // nothing outside it can read them later.
      await store.setSetting('test', '');
      await store.removeSetting('test');
    });
    usePhone(tester);
    tester.platformDispatcher.textScaleFactorTestValue = textScale;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    container = ProviderContainer(
      overrides: [
        vaultProvider.overrideWithValue(vault),
        storeProvider.overrideWithValue(store),
        legacyDataProvider.overrideWithValue(legacy),
        deviceProvider.overrideWithValue(device),
        reportsProvider.overrideWithValue(reports),
        biometricsProvider.overrideWithValue(biometrics),
        widgetServiceProvider.overrideWithValue(widgets),
        httpProvider.overrideWithValue(client),
        clockProvider.overrideWithValue(() => now),
        openingOnProvider.overrideWithValue(opening),
        notificationsProvider.overrideWithValue(
          notifications ?? const UnavailableNotifications(),
        ),
      ],
    );
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: const SelenyaApp(),
      ),
    );
    await settle();
  }

  /// Lets database and encryption work finish, then the animations.
  Future<void> settle() async {
    for (var i = 0; i < 6; i++) {
      await tester.runAsync(
        () => Future<void>.delayed(const Duration(milliseconds: 15)),
      );
      await tester.pump(const Duration(milliseconds: 120));
    }
  }

  Future<void> tap(Finder finder) async {
    await tester.ensureVisible(finder);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.tap(finder);
    await settle();
  }

  /// Opens a page such as [Routes.ttc] on top of the tabs.
  Future<void> open(String route) async {
    unawaited(container.read(routerProvider).push(route));
    await settle();
  }

  /// Opens Log for today with the round button beside the tabs.
  Future<void> openLog() => tap(find.bySemanticsLabel('Log today'));

  /// Saves what is on screen when run with `--update-goldens
  /// --dart-define=SHOTS=C:/some/folder`. Does nothing otherwise.
  Future<void> shot(String name, {double height = 915}) async {
    const folder = String.fromEnvironment('SHOTS');
    if (folder.isEmpty) return;
    tester.view.physicalSize = Size(412, height);
    await settle();
    await expectLater(
      find.byType(SelenyaApp),
      matchesGoldenFile(Uri.file('$folder/$name.png', windows: true)),
    );
    tester.view.physicalSize = const Size(412, 915);
    await settle();
  }

  /// Closes the app before the test ends, so no timer is left running.
  Future<void> stop() async {
    await tester.pumpWidget(const SizedBox());
    container.dispose();
    // Closing waits for streams that live in the test's own clock, so it cannot
    // be awaited from outside it.
    unawaited(store.close());
    await settle();
    await tester.pump(const Duration(seconds: 1));
  }
}

const onboarded = {
  SK.onboarded: '1',
  SK.goal: 'cycle',
  SK.cycleLength: '28',
  SK.birthYear: '1994',
};

/// Three five-day periods, the last from 1 July 2026.
final periodLogs = [
  for (final start in ['2026-05-06', '2026-06-03', '2026-07-01'])
    for (var day = 0; day < 5; day++)
      {
        'date': DateTime.parse(start)
            .add(Duration(days: day))
            .toIso8601String()
            .substring(0, 10),
        'flow': 'medium',
      },
];

void testApp(String name, Future<void> Function(TestApp app) body) =>
    testWidgets(name, (tester) async {
      final app = TestApp(tester);
      try {
        await body(app);
      } finally {
        await app.stop();
      }
    });
