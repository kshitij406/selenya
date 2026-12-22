import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/health_import.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/crypto.dart' show DecryptionFailed;
import '../../data/relay.dart';
import '../../data/transfer.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/health_import.dart';
import '../../domain/health_profile.dart';
import '../../domain/setting_keys.dart';
import '../../services/device.dart';
import '../../services/native_services.dart';
import '../../services/secure_vault.dart';
import '../components/basics.dart';
import '../components/dialogs.dart';
import '../theme.dart';
import 'onboarding.dart' show DateRow;
import 'reminder_settings.dart';
import '../../data/legacy_migration.dart';
import 'settings_actions.dart';
import 'support_prompt.dart';

final privacyPolicyUri = Uri.parse(
  'https://github.com/kshitij406/selenya/blob/main/PRIVACY_POLICY.md',
);
final sourceCodeUri = Uri.parse('https://github.com/kshitij406/selenya');

/// Facts from the device that Settings shows. Loaded once per visit.
typedef DeviceFacts = ({
  String vault,
  BiometricStatus biometrics,
  HealthPlatformStatus health,
  bool widget,
  Set<String> aiKeys,
});

const _aiKeyNames = {
  'anthropic': SecureSecretKeys.anthropicApiKey,
  'openai': SecureSecretKeys.openAiApiKey,
  'openrouter': SecureSecretKeys.openRouterApiKey,
};

final deviceFactsProvider = FutureProvider.autoDispose<DeviceFacts>((
  ref,
) async {
  final vault = ref.watch(vaultProvider);
  final status = await vault.status();
  return (
    vault: status.persistence == 'memory'
        ? 'Session memory'
        : '${status.persistence}${status.hardwareBacked ? ' · hardware protected' : ''}',
    biometrics: await ref.watch(biometricsProvider).status(),
    health: await ref.watch(healthDataProvider).status(),
    widget: await ref.watch(widgetServiceProvider).available(),
    aiKeys: {
      for (final MapEntry(key: provider, value: name) in _aiKeyNames.entries)
        if ((await vault.read(name))?.isNotEmpty ?? false) provider,
    },
  );
});

/// The app icon in use. Null where it cannot be changed.
final appIconProvider = FutureProvider.autoDispose<AppIconChoice?>(
  (ref) => ref.watch(deviceProvider).appIcon(),
);

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, this.scroll});
  final ScrollController? scroll;
  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _statusKey = GlobalKey();
  String? _status;
  bool _busy = false;
  bool _contactOpen = false;
  String? _datingMethod;
  String? _datingDate;
  List<HealthImportConflict> _conflicts = const [];

  ISODate get _today => ref.read(todayProvider);
  DateTime get _now => ref.read(clockProvider)();

  void _say(String? message) {
    if (!mounted) return;
    setState(() => _status = message);
    if (message == null) return;
    // The message is at the top, out of sight of most buttons.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_statusKey.currentContext case final target?) {
        Scrollable.ensureVisible(
          target,
          alignment: 0.1,
          duration: const Duration(milliseconds: 320),
          curve: AppMotion.easeOut,
        );
      }
    });
  }

  /// Runs a button's work once at a time and shows its message.
  Future<void> _run(
    Future<String?> Function() action, {
    required String failure,
  }) async {
    if (_busy) return;
    setState(() => _busy = true);
    String? message;
    try {
      message = await action();
    } on RelayException catch (error) {
      message = error.message;
    } on DecryptionFailed catch (error) {
      message = '$error';
    } on FormatException catch (error) {
      message = error.message;
    } on Object {
      message = failure;
    }
    if (mounted) setState(() => _busy = false);
    if (message != null) _say(message);
  }

  /// For what may not change while the phone shows someone else's data.
  Future<void> _runEdit(
    Future<String?> Function() action, {
    required String failure,
  }) async => ref.read(partnerViewProvider).active
      ? _say(partnerReadOnlyText)
      : _run(action, failure: failure);

  Future<void> _togglePin(bool hasPin) => _run(() async {
    final store = ref.read(storeProvider);
    if (hasPin) return removePin(store);
    return setPin(
      store,
      await promptDialog(
        context,
        title: 'Choose a 4-digit PIN',
        message: 'Selenya asks for it when you open the app. A forgotten PIN cannot be recovered.',
        confirm: 'Set PIN',
        secret: true,
        keyboardType: TextInputType.number,
        maxDigits: 4,
      ),
    );
  }, failure: 'The PIN lock could not be changed.');

  Future<void> _toggleBiometrics({
    required bool enabled,
    required bool hasPin,
  }) => _run(() async {
    final store = ref.read(storeProvider);
    if (enabled) {
      await store.removeSetting(SK.biometricLock);
      return 'Biometric unlock turned off.';
    }
    if (!hasPin) return 'Set a PIN first so you always have a fallback.';
    final biometrics = ref.read(biometricsProvider);
    final status = await biometrics.status();
    if (!status.usable) {
      return status.reason ??
          'No enrolled biometric is available on this device.';
    }
    final result = await biometrics.authenticate(
      'Confirm biometric unlock for Selenya',
    );
    if (!result.authenticated) return 'Biometric confirmation was cancelled.';
    await store.setSetting(SK.biometricLock, '1');
    return 'Biometric unlock enabled. Your PIN remains the fallback.';
  }, failure: 'Biometric unlock could not be changed.');

  Future<void> _changeIcon(AppIconChoice current, {required bool ios}) =>
      _run(() async {
        final icon = await showDialog<AppIconChoice>(
          context: context,
          builder: (context) => _AppIconDialog(current: current, ios: ios),
        );
        if (icon == null || icon == current) return null;
        await ref.read(deviceProvider).setAppIcon(icon);
        ref.invalidate(appIconProvider);
        return 'App icon changed to ${icon.label}.';
      }, failure: 'The app icon could not be changed.');

  Future<void> _export({required bool encrypted}) => _run(() async {
    final store = ref.read(storeProvider);
    final device = ref.read(deviceProvider);
    const type = 'application/json';
    if (!encrypted) {
      await device.shareFile(
        'lunara-backup-$_today.json',
        await exportFile(store),
        type,
      );
      return 'Exported. Save it somewhere safe.';
    }
    final passphrase = await promptDialog(
      context,
      title: 'Choose a passphrase',
      message: 'It encrypts this file. You will need it to import, and it cannot be recovered.',
      confirm: 'Export',
      secret: true,
    );
    if (passphrase == null) return null;
    await device.shareFile(
      'lunara-encrypted-$_today.json',
      await encryptedExportFile(store, passphrase),
      type,
    );
    return 'Encrypted export saved.';
  }, failure: 'The export could not be created.');

  Future<void> _import() => _run(() async {
    final text = await ref.read(deviceProvider).pickTextFile();
    if (text == null || !mounted) return null;
    final file = parseExportFile(text);
    final store = ref.read(storeProvider);
    if (!isEncryptedExport(file)) {
      return 'Imported ${await applyImport(store, file)} days.';
    }
    final passphrase = await promptDialog(
      context,
      title: 'Passphrase for this file',
      confirm: 'Import',
      secret: true,
    );
    if (passphrase == null) return null;
    final days = await decryptImport(store, file, passphrase);
    return 'Imported $days days from encrypted file.';
  }, failure: 'Import failed.');

  Future<void> _restore(Map<String, String> settings) => _run(() async {
    final endpoint = await promptDialog(
      context,
      title: 'Backup server address',
      message: 'The address you used when the backup was created.',
      initial: settings[SK.backupEndpoint] ?? '',
      keyboardType: TextInputType.url,
    );
    if (endpoint == null || !mounted) return null;
    final code = await promptDialog(
      context,
      title: 'Recovery code',
      confirm: 'Restore',
    );
    if (code == null) return null;
    return restoreCloudBackup(
      ref.read(storeProvider),
      ref.read(relayProvider),
      endpoint,
      code,
    );
  }, failure: 'Restore failed.');

  Future<void> _stopSharing() => _run(() async {
    await ref.read(relayProvider).stopSharing(ref.read(storeProvider));
    return 'The shared copy was deleted.';
  }, failure: 'The shared copy could not be deleted.');

  Future<void> _erase() async {
    final sure = await confirmDialog(
      context,
      title: 'Delete all data?',
      message: 'This deletes ALL Selenya data on this device, and the encrypted backup and partner copy on your backup server if you made them. This cannot be undone.',
      confirm: 'Delete everything',
      danger: true,
    );
    if (!sure || _busy) return;
    setState(() => _busy = true);
    try {
      await ref.read(notificationsProvider).cancelAll();
      await ref.read(widgetServiceProvider).clear();
      final failed = await eraseAllData(
        ref.read(storeProvider),
        ref.read(relayProvider),
      );
      if (eraseWarning(failed) case final warning? when mounted) {
        await messageDialog(
          context,
          title: 'Your data was deleted here only',
          message: warning,
        );
      }
      ref.invalidate(startupProvider);
    } on Object {
      if (mounted) setState(() => _busy = false);
      _say('Your data could not be deleted. Please try again.');
    }
  }

  Future<void> _removeAiKey(String provider) => _run(() async {
    await ref.read(vaultProvider).delete(_aiKeyNames[provider]!);
    await ref.read(storeProvider).removeSetting(SK.aiKey);
    ref.invalidate(deviceFactsProvider);
    return switch (provider) {
      'anthropic' => 'Anthropic credential removed from this device. Revoke it in the Anthropic console to invalidate it everywhere.',
      'openrouter' => 'OpenRouter key removed from secure storage.',
      _ => 'OpenAI key removed from secure storage.',
    };
  }, failure: 'The credential could not be removed.');

  String _reviewed(HealthImportResult result, String noun, String keptNoun) {
    String counted(int count, String word) =>
        '$count $word${count == 1 ? '' : 's'}';
    final kept = result.skippedConflicts.length;
    return 'Reviewed ${counted(result.uniqueSamples, noun)}; '
        '${counted(result.changedLogs.length, 'day')} added or updated.'
        '${kept == 0 ? '' : ' Kept ${counted(kept, keptNoun)}.'}';
  }

  Future<void> _importPeriods() => _run(() async {
    final store = ref.read(storeProvider);
    final (status, result) = await importApplePeriods(
      ref.read(healthDataProvider),
      store,
      _today,
    );
    if (status.authorization != 'unavailable') {
      await recordHealthDecision(store, status.authorization, _now);
    }
    ref.invalidate(deviceFactsProvider);
    if (result == null) {
      return status.reason ?? 'Apple Health period import is unavailable.';
    }
    setState(() => _conflicts = result.skippedConflicts);
    return result.samplesReceived == 0
        ? 'Apple Health returned no period records. For privacy, iOS does not reveal whether access was denied or Health has no menstrual-flow history.'
        : _reviewed(
            result,
            'Apple Health period record',
            'manually entered period value',
          );
  }, failure: 'Apple Health period import failed.');

  Future<void> _importHealth() => _run(() async {
    final store = ref.read(storeProvider);
    final health = ref.read(healthDataProvider);
    var status = await health.status();
    if (!status.available) {
      return status.reason ??
          'Health data import is not available on this device.';
    }
    status = await health.requestAccess(healthDataTypes);
    await recordHealthDecision(store, status.authorization, _now);
    ref.invalidate(deviceFactsProvider);
    if (const {'denied', 'unavailable'}.contains(status.authorization)) {
      return status.reason ?? 'Health permission was not granted.';
    }
    final samples = await health.importSamples(
      types: status.grantedTypes.isEmpty
          ? status.supportedTypes
          : status.grantedTypes,
      startDate: addDays(_today, -365),
      endDate: _today,
    );
    final result = await store.applyHealthSamples(samples, 'apple-health');
    setState(() => _conflicts = result.skippedConflicts);
    return samples.isEmpty
        ? 'Apple Health returned no records. For privacy, iOS does not reveal whether access was denied or the selected categories are empty.'
        : _reviewed(result, 'health sample', 'manually entered value');
  }, failure: 'Health import failed.');

  Future<void> _clearImports() => _run(() async {
    final result = await ref.read(storeProvider).clearHealthImports();
    setState(() => _conflicts = const []);
    if (result.fieldsCleared == 0) return 'No imported values to clear.';
    String counted(int count, String word) =>
        '$count $word${count == 1 ? '' : 's'}';
    return 'Cleared ${counted(result.fieldsCleared, 'imported value')} across ${counted(result.daysChanged, 'day')}. Manually entered values were not touched.';
  }, failure: 'Could not clear imported health data.');

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    final profile = ref.watch(profileProvider).value;
    if (settings == null || profile == null) {
      return const LoadingPage(label: 'Loading settings');
    }
    final facts = ref.watch(deviceFactsProvider).value;
    final hasPin = settings[SK.pinHash] != null;
    final sharing = (settings[SK.partnerShareCode] ?? '').isNotEmpty;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    return AppPage(
      controller: widget.scroll,
      children: [
        Semantics(
          header: true,
          child: Text('Settings', style: AppText.pageTitle(context)),
        ),
        if (_status case final status?)
          Semantics(
            key: _statusKey,
            liveRegion: true,
            child: AppCard(
              color: AppColors.rose100,
              child: Text(status, style: AppText.sans(14, height: 1.45)),
            ),
          ),
        _goalSection(settings, profile),
        _personalizeSection(settings, profile, ios: ios),
        SettingsSection(
          title: 'Privacy & lock',
          text:
              'While a PIN is on, the app switcher does not show your pages.'
              '${ios ? '' : ' On Android 12 and older, this also blocks screenshots.'}',
          rows: [
            (
              title: 'PIN lock',
              detail: hasPin ? 'On, tap to remove' : 'Off',
              onTap: () => _togglePin(hasPin),
            ),
            (
              title: 'Biometric unlock',
              detail: settings[SK.biometricLock] == '1'
                  ? 'On'
                  : facts == null
                  ? 'Checking…'
                  : facts.biometrics.available
                  ? 'Available ›'
                  : 'Unavailable',
              onTap: () => _toggleBiometrics(
                enabled: settings[SK.biometricLock] == '1',
                hasPin: hasPin,
              ),
            ),
            (
              title: 'Secret storage',
              detail: facts?.vault ?? 'Checking…',
              onTap: null,
            ),
          ],
        ),
        _deviceSection(facts, ios: ios),
        SettingsSection(
          title: 'Your data & encrypted backup',
          rows: [
            (
              title: 'Export a backup file',
              detail: '›',
              onTap: () => _export(encrypted: false),
            ),
            (
              title: 'Export encrypted',
              detail: '›',
              onTap: () => _export(encrypted: true),
            ),
            (title: 'Import from file', detail: '›', onTap: _import),
            (
              title: 'Restore from cloud backup',
              detail: '›',
              onTap: () => _restore(settings),
            ),
          ],
        ),
        SettingsSection(
          title: 'Partner sharing',
          text:
              'Partner sharing is not available in this version. '
              '${sharing ? 'Nothing new is sent, but the copy you shared earlier may still be on the backup server. ' : ''}'
              'To share your history, export an encrypted file instead.',
          rows: [
            const (
              title: 'Partner sharing',
              detail: 'Unavailable',
              onTap: null,
            ),
            if (sharing)
              (
                title: 'Delete the shared copy',
                detail: '›',
                onTap: _stopSharing,
              ),
          ],
        ),
        ?_leftBehindSection(settings),
        ReminderSettings(onMessage: _say),
        _assistantSection(settings, facts),
        SettingsSection(
          title: 'Danger zone',
          danger: true,
          rows: [(title: 'Delete all data', detail: '›', onTap: _erase)],
        ),
        _aboutSection(),
        Text(
          'Selenya is open source (AGPL-3.0), based on Lunara, and not affiliated with Flo Health Inc. '
          'Not a medical device. Removing the app deletes its local history, keep an encrypted backup.',
          textAlign: TextAlign.center,
          style: AppText.sans(13, color: AppColors.ink500, height: 1.5),
        ),
      ],
    );
  }

  /// Old records that could not be read when the data moved.
  Widget? _leftBehindSection(Map<String, String> settings) {
    final records = leftBehind(settings);
    if (records.isEmpty) return null;
    return SettingsSection(
      title: 'Records left behind',
      text:
          '${describeUnreadable(records)} They are still in the old copy on this phone. '
          'Uninstalling Selenya or clearing its storage would delete that copy.',
      textFirst: true,
      rows: [
        (
          title: 'Try to read them again',
          detail: '›',
          onTap: () => _run(() async {
            final result = await retryLeftBehind(
              ref.read(storeProvider),
              ref.read(vaultProvider),
              ref.read(legacyDataProvider),
            );
            return switch (result) {
              (recovered: 0, remaining: _) =>
                'They still cannot be read. Nothing changed.',
              (recovered: final count, remaining: 0) =>
                'Everything was recovered: $count ${count == 1 ? 'record' : 'records'}.',
              (:final recovered, :final remaining) =>
                'Recovered $recovered. $remaining still cannot be read.',
            };
          }, failure: 'The old copy could not be opened. Nothing changed.'),
        ),
      ],
    );
  }

  Widget _goalSection(Map<String, String> settings, HealthProfile profile) =>
      SettingsSection(
        title: 'Goal',
        children: [
          for (final MapEntry(key: goal, value: label) in goalLabels.entries)
            SettingRow(
              title: label,
              last: goal == goalLabels.keys.last,
              selected: profile.primaryGoal == goal,
              onTap: () => _runEdit(
                () => setGoal(
                  ref.read(storeProvider),
                  profile,
                  goal,
                  hasPregnancyDate:
                      storedPregnancyDating(profile, settings) != null,
                ),
                failure: 'The goal could not be changed.',
              ),
              trailing: ExcludeSemantics(
                child: Text(
                  profile.primaryGoal == goal ? '●' : '○',
                  style: AppText.sans(13, color: AppColors.rose500),
                ),
              ),
            ),
        ],
      );

  Widget _personalizeSection(
    Map<String, String> settings,
    HealthProfile profile, {
    required bool ios,
  }) {
    final icon = ref.watch(appIconProvider).value;
    final goal = profile.primaryGoal;
    final dating = storedPregnancyDating(profile, settings);
    final method = _datingMethod ?? dating?.method ?? 'lmp';
    final source = datingSources.firstWhere((item) => item.method == method);
    final bounds = datingBounds(method, _today);
    final stored = dating?.method == method ? dating!.inputDate : '';
    return SettingsSection(
      title: 'Personalize',
      rows: [
        (
          title: 'Customize daily trackers',
          detail: 'reorder & hide ›',
          onTap: () => context.push(Routes.trackers),
        ),
        (
          title: 'Cycle report & patterns',
          detail: '›',
          onTap: () => context.push(Routes.cycleReport),
        ),
        (
          title: 'Contraception & medication history',
          detail: '›',
          onTap: () => context.push(Routes.contraception),
        ),
        if (icon != null)
          (
            title: 'App icon',
            detail: '${icon.label} ›',
            onTap: () => _changeIcon(icon, ios: ios),
          ),
        if (goal == 'ttc')
          (
            title: 'TTC daily guide',
            detail: '›',
            onTap: () => context.push(Routes.ttc),
          ),
        if (goal == 'peri')
          (
            title: 'Perimenopause timeline',
            detail: '›',
            onTap: () => context.push(Routes.perimenopause),
          ),
      ],
      children: [
        if (goal == 'pregnancy') ...[
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: AppField(
              label: 'Dating source',
              child: DropdownButtonFormField<String>(
                key: ValueKey(method),
                initialValue: method,
                isExpanded: true,
                items: [
                  for (final item in datingSources)
                    DropdownMenuItem(
                      value: item.method,
                      child: Text(item.label, overflow: TextOverflow.ellipsis),
                    ),
                ],
                onChanged: (value) => setState(() {
                  _datingMethod = value;
                  _datingDate = null;
                }),
              ),
            ),
          ),
          DateRow(
            label: source.dateLabel,
            value: _datingDate ?? stored,
            first: bounds.first,
            last: bounds.last,
            today: _today,
            onChanged: (date) => setState(() => _datingDate = date),
          ),
          if (dating != null)
            SettingRow(
              title: 'Current dating status',
              trailing: _detail(
                dating.provisional
                    ? 'Provisional estimate'
                    : 'Clinician assigned',
              ),
            ),
          SettingRow(
            title: 'Update pregnancy timeline',
            color: AppColors.rose700,
            trailing: _detail('Save'),
            onTap: () => _runEdit(() async {
              final message = await setPregnancyDate(
                ref.read(storeProvider),
                method,
                _datingDate ?? stored,
                _now,
              );
              _datingMethod = null;
              _datingDate = null;
              return message;
            }, failure: 'The pregnancy timeline could not be updated.'),
          ),
          SettingRow(
            title: 'Pregnancy week & checklist',
            last: true,
            trailing: _detail(dating == null ? 'add dating source first' : '›'),
            onTap: dating == null ? null : () => context.push(Routes.pregnancy),
          ),
        ],
      ],
    );
  }

  Widget _deviceSection(DeviceFacts? facts, {required bool ios}) {
    final health = facts?.health;
    return SettingsSection(
      title: 'Device health & native services',
      rows: [
        if (ios) ...[
          (
            title: 'Import period history from Apple Health',
            detail: _busy
                ? 'Working…'
                : health?.available ?? false
                ? 'Up to 2 years ›'
                : 'Unavailable',
            onTap: _busy ? null : _importPeriods,
          ),
          (
            title: 'Import other Apple Health data',
            detail: _busy
                ? 'Working…'
                : !(health?.available ?? false)
                ? 'Unavailable'
                : switch (health!.authorization) {
                    'granted' => 'Connected ›',
                    'requested' => 'Requested ›',
                    _ => 'Connect ›',
                  },
            onTap: _busy ? null : _importHealth,
          ),
        ],
        (
          title: 'Home-screen widget',
          detail: facts == null
              ? 'Checking…'
              : facts.widget
              ? 'Available'
              : 'Unavailable',
          onTap: null,
        ),
        (
          title: 'Clear imported health data',
          detail: 'keeps manual entries ›',
          onTap: _busy ? null : _clearImports,
        ),
      ],
      text: ios
          ? 'Health imports are read-only, permission-scoped, and copied into your local Selenya timeline. Manual entries are never silently replaced, and nothing is uploaded by this step.'
          : null,
      children: [if (_conflicts.isNotEmpty) _conflictList()],
    );
  }

  Widget _conflictList() {
    const names = {
      'flow': 'Flow',
      'bbt': 'Basal body temperature',
      'opk': 'Ovulation test',
      'weightKg': 'Weight',
      'sleepMinutes': 'Sleep',
      'steps': 'Steps',
    };
    final hidden = _conflicts.length - 20;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 5,
        children: [
          const SectionLabel('Kept your entry over the import'),
          Text(
            'These days already had a value you entered yourself, so the imported value was not applied:',
            style: AppText.muted,
          ),
          for (final conflict in _conflicts.take(20))
            Text(
              '• ${formatShort(conflict.date)} — ${names[conflict.field]}',
              style: AppText.sans(12, color: AppColors.ink500, height: 1.5),
            ),
          if (hidden > 0) Text('and $hidden more.', style: AppText.muted),
        ],
      ),
    );
  }

  Widget _assistantSection(Map<String, String> settings, DeviceFacts? facts) {
    final provider = _aiKeyNames.containsKey(settings[SK.aiProvider])
        ? settings[SK.aiProvider]!
        : 'anthropic';
    final connected = facts?.aiKeys.contains(provider) ?? false;
    return SettingsSection(
      title: 'AI assistant',
      rows: [
        (
          title: 'Open Selenya AI',
          detail: switch (provider) {
            'openrouter' =>
              connected ? 'OpenRouter connected ›' : 'add OpenRouter key ›',
            'openai' => connected ? 'OpenAI key secured ›' : 'add OpenAI key ›',
            _ => connected ? 'Anthropic connected ›' : 'add Anthropic key ›',
          },
          onTap: () async {
            await context.push(Routes.assistant);
            ref.invalidate(deviceFactsProvider);
          },
        ),
        if (connected)
          (
            title: 'Remove saved credential',
            detail: '›',
            onTap: () => _removeAiKey(provider),
          ),
      ],
    );
  }

  Widget _aboutSection() {
    SettingLine link(String title, String detail, Uri uri) => (
      title: title,
      detail: '$detail ›'.trim(),
      onTap: () => ref.read(deviceProvider).openLink(uri),
    );
    return SettingsSection(
      title: 'About & contact',
      text:
          'Selenya exists because reproductive-health data shouldn’t be a big company’s product to mine. '
          'It’s built by one person who cares about that, not a company optimizing your cycle for engagement or ad targeting. '
          'Selenya will never go behind a paywall.',
      textFirst: true,
      rows: [
        link('Privacy policy', '', privacyPolicyUri),
        link('Source code', 'AGPL-3.0', sourceCodeUri),
        (
          title: 'Open-source licences',
          detail: '›',
          onTap: () => showLicensePage(
            context: context,
            applicationName: 'Selenya',
            applicationLegalese:
                'AGPL-3.0. Selenya is a fork of Lunara and keeps its licence.',
          ),
        ),
        (
          title: 'Contact & links',
          detail: _contactOpen ? '⌃' : '⌄',
          onTap: () => setState(() => _contactOpen = !_contactOpen),
        ),
        if (_contactOpen) ...[
          link(
            'Email — collaborate or report a problem',
            '',
            Uri.parse('mailto:kshitij.j615@gmail.com'),
          ),
          link('Website', 'kshitijj.me', Uri.parse('https://kshitijj.me')),
          link(
            'GitHub',
            'kshitij406',
            Uri.parse('https://github.com/kshitij406'),
          ),
          link(
            'LinkedIn',
            '',
            Uri.parse('https://linkedin.com/in/kshitij-jha2006'),
          ),
          link(
            'Instagram',
            'kxitiz_',
            Uri.parse('https://instagram.com/kxitiz_'),
          ),
          link('Support on Ko-fi', '', koFiUri),
        ],
      ],
    );
  }
}

typedef SettingLine = ({String title, String detail, VoidCallback? onTap});

Widget _detail(String text) =>
    Text(text, textAlign: TextAlign.end, style: AppText.muted);

/// Picks an app icon. Says what may happen before anything changes.
class _AppIconDialog extends StatelessWidget {
  const _AppIconDialog({required this.current, required this.ios});
  final AppIconChoice current;
  final bool ios;

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: const Text('App icon'),
    scrollable: true,
    content: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text(
          ios
              ? 'The choice stays on this phone.'
              : 'Changing the icon may close Selenya or remove its shortcut from your home screen. '
                    'You can add the shortcut again from the app drawer. Your data is not affected. '
                    'The choice stays on this phone.',
          style: AppText.sans(13, color: AppColors.ink650, height: 1.5),
        ),
        const SizedBox(height: 8),
        for (final icon in AppIconChoice.values)
          Pressable(
            onTap: () => Navigator.pop(context, icon),
            scale: 1,
            selected: icon == current,
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                spacing: 14,
                children: [
                  Image.asset(
                    'assets/app_icons/${icon.name}.png',
                    width: 52,
                    height: 52,
                    excludeFromSemantics: true,
                  ),
                  Expanded(child: Text(icon.label, style: AppText.sans(15))),
                  ExcludeSemantics(child: Text(icon == current ? '●' : '○')),
                ],
              ),
            ),
          ),
      ],
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
    ],
  );
}

/// A titled card of rows. [children] follow the rows.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    this.rows = const [],
    this.children = const [],
    this.text,
    this.textFirst = false,
    this.danger = false,
  });
  final String title;
  final List<SettingLine> rows;
  final List<Widget> children;
  final String? text;
  final bool textFirst;
  final bool danger;

  @override
  Widget build(BuildContext context) {
    final note = text == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              text!,
              style: AppText.sans(13, color: AppColors.ink500, height: 1.55),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Semantics(
          header: true,
          child: SectionLabel(title, color: danger ? AppColors.red500 : null),
        ),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          color: danger ? const Color(0xFFFCF2EE) : AppColors.surfaceRaised,
          borderColor: danger ? const Color(0x38C94747) : AppColors.lineSoft,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (textFirst) ?note,
              for (final (index, row) in rows.indexed)
                SettingRow(
                  title: row.title,
                  onTap: row.onTap,
                  color: danger ? AppColors.red500 : AppColors.ink800,
                  last:
                      index == rows.length - 1 &&
                      children.isEmpty &&
                      (note == null || textFirst),
                  trailing: row.detail == '›'
                      ? ExcludeSemantics(child: _detail('›'))
                      : _detail(row.detail),
                ),
              if (!textFirst) ?note,
              ...children,
            ],
          ),
        ),
      ],
    );
  }
}
