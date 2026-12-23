// Everything the screens read or call. Screens never open the database or a
// platform channel themselves.
import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show WidgetsBinding;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;

import '../data/assistant_client.dart';
import '../data/database.dart';
import '../data/health_store.dart';
import '../data/legacy_migration.dart';
import '../data/relay.dart';
import '../domain/assistant_age.dart';
import '../domain/contraception.dart';
import '../domain/daily_log.dart';
import '../domain/dates.dart';
import '../domain/engine/cycle.dart';
import '../domain/engine/pregnancy.dart';
import '../domain/health_profile.dart';
import '../domain/setting_keys.dart';
import '../services/biometrics.dart';
import '../services/device.dart';
import '../services/home_widget.dart';
import '../services/legacy_data.dart';
import '../services/native_services.dart';
import '../ui/design/haptics.dart' show HapticLevel;
import '../services/notifications.dart';
import '../services/report_pdf.dart';
import '../services/secure_vault.dart';

/// The iPhone side of some services does not exist yet.
bool get _android => defaultTargetPlatform == TargetPlatform.android;

final vaultProvider = Provider<SecureVault>(
  (ref) => const PlatformSecureVault(),
);

final legacyDataProvider = Provider<LegacyDataSource>(
  (ref) => const PlatformLegacyData(),
);

final storeProvider = Provider<HealthStore>((ref) {
  final store = HealthStore(AppDatabase.onDevice(), ref.watch(vaultProvider));
  ref.onDispose(store.close);
  return store;
});

final httpProvider = Provider<http.Client>((ref) {
  final client = http.Client();
  ref.onDispose(client.close);
  return client;
});

final relayProvider = Provider<RelayClient>(
  (ref) => RelayClient(ref.watch(httpProvider)),
);

final assistantProvider = Provider<AssistantClient>(
  (ref) => AssistantClient(ref.watch(httpProvider)),
);

final deviceProvider = Provider<DeviceServices>(
  (ref) => const DeviceServices(),
);
final biometricsProvider = Provider<BiometricService>(
  (ref) => const PlatformBiometrics(),
);
final healthDataProvider = Provider<HealthDataService>(
  (ref) => const UnavailableHealthData(),
);
final notificationsProvider = Provider<NotificationService>(
  (ref) => PlatformNotifications(),
);
final widgetServiceProvider = Provider<WidgetService>(
  (ref) => _android ? const PlatformWidgets() : const UnavailableWidgets(),
);

final reportsProvider = Provider<ReportService>(
  (ref) => const PlatformReports(),
);

final clockProvider = Provider<DateTime Function()>((ref) => DateTime.now);

/// The device's calendar date. Moves on at midnight and when the app resumes.
final todayProvider = Provider<ISODate>((ref) {
  final now = ref.watch(clockProvider)();
  final midnight = DateTime(now.year, now.month, now.day + 1);
  final timer = Timer(
    midnight.difference(now) + const Duration(seconds: 1),
    ref.invalidateSelf,
  );
  ref.onDispose(timer.cancel);
  return isoDateOf(now);
});

final logsProvider = StreamProvider<List<DailyLog>>(
  (ref) => ref.watch(storeProvider).watchDailyLogs(),
);
final settingsProvider = StreamProvider<Map<String, String>>(
  (ref) => ref.watch(storeProvider).watchSettings(),
);
final profileProvider = StreamProvider<HealthProfile>(
  (ref) => ref.watch(storeProvider).watchHealthProfile(),
);
final bookmarksProvider = StreamProvider<List<JsonMap>>(
  (ref) => ref.watch(storeProvider).watchBookmarks(),
);
final regimensProvider = StreamProvider<List<ContraceptionRegimen>>(
  (ref) => ref.watch(storeProvider).watchContraceptionRegimens(),
);

/// When the last import that can be undone was made, by the phone's clock.
final importCopyProvider = StreamProvider<DateTime?>(
  (ref) => ref
      .watch(storeProvider)
      .watchImportCopies()
      .map(
        (copies) => copies.isEmpty
            ? null
            : DateTime.parse(copies.last['savedAt'] as String).toLocal(),
      ),
);

/// The pregnancy dating in the profile, or the legacy last-period setting.
PregnancyDatingResult? storedPregnancyDating(
  HealthProfile profile,
  Map<String, String> settings,
) {
  final stored = profile.reproductive.pregnancyDating;
  if (isPregnancyDating(stored)) {
    return resolvePregnancyDating(
      PregnancyDatingInput(
        method: stored!['method'] as String,
        date: stored['inputDate'] as String,
        clinicianConfirmed: stored['authority'] == 'clinician-assigned',
      ),
    );
  }
  final lmp =
      profile.reproductive.pregnancyLmp ?? settings[SK.pregnancyLMP] ?? '';
  return !isCalendarDate(lmp)
      ? null
      : resolvePregnancyDating(PregnancyDatingInput(method: 'lmp', date: lmp));
}

/// Whether this phone shows someone else's data, which must not be edited.
final partnerViewProvider = Provider<({bool active, String label})>((ref) {
  final settings = ref.watch(settingsProvider).value ?? const {};
  if (settings[SK.partnerViewerMode] != 'true') {
    return (active: false, label: '');
  }
  final label = settings[SK.partnerViewerLabel]?.trim() ?? '';
  return (active: true, label: label.isEmpty ? 'your partner\'s' : label);
});

/// Whether the AI may be used here. Off until the age is known.
final assistantAllowedProvider = Provider<bool>(
  (ref) => assistantAllowed(
    year: int.parse(ref.watch(todayProvider).substring(0, 4)),
    profile: ref.watch(profileProvider).value,
    settings: ref.watch(settingsProvider).value ?? const {},
  ),
);

/// Light or dark as chosen in the app. Null follows the phone.
final appearanceProvider = Provider<Brightness?>(
  (ref) => Brightness.values
      .asNameMap()[ref.watch(settingsProvider).value?[SK.appearance]],
);

/// How much the app vibrates.
final hapticLevelProvider = Provider<HapticLevel>(
  (ref) =>
      HapticLevel.values.asNameMap()[ref
          .watch(settingsProvider)
          .value?[SK.haptics]] ??
      HapticLevel.full,
);

/// Empties this phone and starts the app again. Nothing is sent anywhere, so
/// copies on a backup server stay, whoever made them.
Future<void> eraseThisPhone(WidgetRef ref) async {
  await ref.read(notificationsProvider).cancelAll();
  await ref.read(widgetServiceProvider).clear();
  await ref.read(storeProvider).eraseEverything();
  ref.invalidate(startupProvider);
}

/// Ends the view of someone else's data. Every record stays.
Future<void> stopPartnerView(HealthStore store) => store.transaction(() async {
  for (final key in const [
    SK.partnerViewCode,
    SK.partnerViewerLabel,
    SK.partnerViewerMode,
  ]) {
    await store.removeSetting(key);
  }
});

final pinSetProvider = Provider<bool>(
  (ref) => ref.watch(settingsProvider).value?[SK.pinHash] != null,
);

const partnerReadOnlyText =
    'This phone shows someone else’s data, so it can only be read here.';

/// Onboarding and lock state, which decide what the app may show.
class Session extends Notifier<({bool onboarded, bool locked})> {
  @override
  ({bool onboarded, bool locked}) build() => (onboarded: false, locked: false);

  void start({required bool onboarded, required bool hasPin}) =>
      state = (onboarded: onboarded, locked: onboarded && hasPin);

  void finishOnboarding() => state = (onboarded: true, locked: false);
  void unlock() => state = (onboarded: state.onboarded, locked: false);

  /// Locks when a PIN is set. The setting is read from what is already in
  /// memory, so the lock is up before the app leaves the screen.
  void lockIfPinSet() {
    // Before setup or a finished start, nothing may open the database here.
    if (!state.onboarded) return;
    if (ref.read(settingsProvider).value?[SK.pinHash] != null) {
      state = (onboarded: true, locked: true);
    }
  }
}

final sessionProvider =
    NotifierProvider<Session, ({bool onboarded, bool locked})>(Session.new);

/// Whether the original app's data is being moved over right now.
class MovingData extends Notifier<bool> {
  @override
  bool build() => false;

  /// Waits until the message is on screen, because opening the old database
  /// holds up drawing for a moment.
  Future<void> begin() {
    state = true;
    return WidgetsBinding.instance.endOfFrame.timeout(
      const Duration(milliseconds: 500),
      onTimeout: () {},
    );
  }
}

final movingDataProvider = NotifierProvider<MovingData, bool>(MovingData.new);

/// The unreadable records the user agreed to leave behind.
class LeaveOut extends Notifier<List<UnreadableRecord>> {
  @override
  List<UnreadableRecord> build() => const [];
  void accept(List<UnreadableRecord> records) => state = records;
}

final leaveOutProvider = NotifierProvider<LeaveOut, List<UnreadableRecord>>(
  LeaveOut.new,
);

/// Moves the original app's data over if that is still to do, then opens the
/// database and decides the first screen. Fails when the data cannot be moved
/// or opened, so the app never looks empty when it is not.
final startupProvider = FutureProvider<void>((ref) async {
  final store = ref.watch(storeProvider);
  await ref.watch(deviceProvider).clearTemporaryFiles();
  await migrateLegacyData(
    store,
    ref.watch(vaultProvider),
    ref.watch(legacyDataProvider),
    onStart: ref.read(movingDataProvider.notifier).begin,
    leaveOut: ref.read(leaveOutProvider),
  );
  final settings = await store.settings();
  await store.ensureHealthProfile();
  // Someone who starts with setup has nothing to compare with.
  if (settings[SK.onboarded] != '1') await store.updateNoticeDone();
  // Keep these loaded, so no screen starts empty and the lock can check the PIN.
  ref
    ..listen(settingsProvider, (_, _) {})
    ..listen(profileProvider, (_, _) {})
    ..listen(logsProvider, (_, _) {})
    ..listen(regimensProvider, (_, _) {});
  await Future.wait([
    ref.read(settingsProvider.future),
    ref.read(profileProvider.future),
    ref.read(logsProvider.future),
    ref.read(regimensProvider.future),
  ]);
  ref
      .read(sessionProvider.notifier)
      .start(
        onboarded: settings[SK.onboarded] == '1',
        hasPin: settings[SK.pinHash] != null,
      );
}, retry: (_, _) => null);
