import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device_facts.dart';
import '../../app/health_import.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/crypto.dart' show DecryptionFailed;
import '../../data/relay.dart';
import '../../data/transfer.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/health_import.dart';
import '../../domain/setting_keys.dart';
import '../../services/native_services.dart';
import '../components/basics.dart';
import '../components/dialogs.dart';
import '../theme.dart';
import 'reminder_settings.dart';
import '../../data/legacy_migration.dart';
import 'settings_actions.dart';
import 'support_prompt.dart';

final privacyPolicyUri = Uri.parse(
  'https://github.com/kshitij406/selenya/blob/main/PRIVACY_POLICY.md',
);
final sourceCodeUri = Uri.parse('https://github.com/kshitij406/selenya');

/// What opens from You and does not have a new page yet.
enum SettingsPart { reminders, backup, partner, health, assistant, about }

class SettingsScreen extends ConsumerStatefulWidget {
  const SettingsScreen({super.key, required this.part});
  final SettingsPart part;

  @override
  ConsumerState<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends ConsumerState<SettingsScreen> {
  final _statusKey = GlobalKey();
  String? _status;
  bool _busy = false;
  bool _contactOpen = false;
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

  Future<void> _removeAiKey(String provider) => _run(() async {
    await ref.read(vaultProvider).delete(aiKeyNames[provider]!);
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
    final sharing = (settings[SK.partnerShareCode] ?? '').isNotEmpty;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    return AppPage(
      children: [
        Semantics(
          header: true,
          child: Text('Settings', style: AppText.pageTitle),
        ),
        if (_status case final status?)
          Semantics(
            key: _statusKey,
            liveRegion: true,
            child: AppCard(
              color: AppColors.period.tint,
              child: Text(status, style: AppText.sans(14, height: 1.45)),
            ),
          ),
        ...switch (widget.part) {
          SettingsPart.reminders => [ReminderSettings(onMessage: _say)],
          SettingsPart.backup => [
            ?_leftBehindSection(settings),
            _dataSection(settings),
            if (!ios)
              SettingsSection(title: 'Imported health data', rows: [_clearRow]),
          ],
          SettingsPart.partner => [_partnerSection(sharing: sharing)],
          SettingsPart.health => [_healthSection(facts)],
          SettingsPart.assistant => [_assistantSection(settings, facts)],
          SettingsPart.about => [
            _aboutSection(facts),
            Text(
              'Selenya is open source (AGPL-3.0), based on Lunara, and not affiliated with Flo Health Inc. '
              'Not a medical device. Removing the app deletes its local history, keep an encrypted backup.',
              textAlign: TextAlign.center,
              style: AppText.sans(13, color: AppColors.soft, height: 1.5),
            ),
          ],
        },
      ],
    );
  }

  SettingLine get _clearRow => (
    title: 'Clear imported health data',
    detail: 'keeps manual entries ›',
    onTap: _busy ? null : _clearImports,
  );

  Widget _dataSection(Map<String, String> settings) => SettingsSection(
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
  );

  Widget _partnerSection({required bool sharing}) => SettingsSection(
    title: 'Partner sharing',
    text:
        'Partner sharing is not available in this version. '
        '${sharing ? 'Nothing new is sent, but the copy you shared earlier may still be on the backup server. ' : ''}'
        'To share your history, export an encrypted file instead.',
    rows: [
      const (title: 'Partner sharing', detail: 'Unavailable', onTap: null),
      if (sharing)
        (title: 'Delete the shared copy', detail: '›', onTap: _stopSharing),
    ],
  );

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

  Widget _healthSection(DeviceFacts? facts) {
    final health = facts?.health;
    return SettingsSection(
      title: 'Apple Health',
      rows: [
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
        _clearRow,
      ],
      text: 'Health imports are read-only, permission-scoped, and copied into your local Selenya timeline. Manual entries are never silently replaced, and nothing is uploaded by this step.',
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
              style: AppText.sans(12, color: AppColors.soft, height: 1.5),
            ),
          if (hidden > 0) Text('and $hidden more.', style: AppText.muted),
        ],
      ),
    );
  }

  Widget _assistantSection(Map<String, String> settings, DeviceFacts? facts) {
    final provider = aiKeyNames.containsKey(settings[SK.aiProvider])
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

  Widget _aboutSection(DeviceFacts? facts) {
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
          title: 'Home-screen widget',
          detail: facts == null
              ? 'Checking…'
              : facts.widget
              ? 'Available'
              : 'Unavailable',
          onTap: null,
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

/// A titled card of rows. [children] follow the rows.
class SettingsSection extends StatelessWidget {
  const SettingsSection({
    super.key,
    required this.title,
    this.rows = const [],
    this.children = const [],
    this.text,
    this.textFirst = false,
  });
  final String title;
  final List<SettingLine> rows;
  final List<Widget> children;
  final String? text;
  final bool textFirst;

  @override
  Widget build(BuildContext context) {
    final note = text == null
        ? null
        : Padding(
            padding: const EdgeInsets.symmetric(vertical: 12),
            child: Text(
              text!,
              style: AppText.sans(13, color: AppColors.soft, height: 1.55),
            ),
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Semantics(header: true, child: SectionLabel(title)),
        AppCard(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          color: AppColors.card,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (textFirst) ?note,
              for (final (index, row) in rows.indexed)
                SettingRow(
                  title: row.title,
                  onTap: row.onTap,
                  color: AppColors.ink,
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
