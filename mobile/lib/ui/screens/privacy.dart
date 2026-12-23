import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/device_facts.dart';
import '../../app/providers.dart';
import '../../app/router.dart';
import '../../data/relay.dart';
import '../../domain/assistant_context.dart';
import '../../domain/engine/reminder_preferences.dart';
import '../../domain/setting_keys.dart';
import '../../services/native_services.dart';
import '../design/loading.dart';
import '../components/dialogs.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'page_actions.dart';
import 'settings.dart';
import 'settings_actions.dart';

final _vaultStatus = FutureProvider.autoDispose(
  (ref) => ref.watch(vaultProvider).status(),
);

class PrivacyScreen extends ConsumerStatefulWidget {
  const PrivacyScreen({super.key});
  @override
  ConsumerState<PrivacyScreen> createState() => _PrivacyScreenState();
}

class _PrivacyScreenState extends ConsumerState<PrivacyScreen>
    with PageActions {
  Future<void> _togglePin(bool hasPin) => run(() async {
    final store = ref.read(storeProvider);
    if (hasPin) return removePin(store);
    final understood = await confirmDialog(
      context,
      title: 'A PIN cannot be recovered',
      message:
          'Nobody can reset it, and Selenya cannot see it. If you forget it and '
          'have no fingerprint or face unlock, the only way in is to erase '
          'Selenya on this phone and restore a backup. Export a backup first.',
      confirm: 'Continue',
    );
    if (!understood || !mounted) return null;
    final pin = await promptDialog(
      context,
      title: 'Choose a 4-digit PIN',
      message: 'Selenya asks for it when you open the app. A forgotten PIN cannot be recovered.',
      confirm: 'Set PIN',
      secret: true,
      keyboardType: TextInputType.number,
      maxDigits: 4,
    );
    return pin == null ? null : setPin(store, pin);
  }, failure: 'The PIN lock could not be changed.');

  Future<void> _toggleBiometrics({
    required bool enabled,
    required bool hasPin,
  }) => run(() async {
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

  Future<void> _erase() async {
    final sure = await confirmDialog(
      context,
      title: 'Delete all data?',
      message: 'This deletes ALL Selenya data on this device, and the encrypted backup and partner copy on your backup server if you made them. This cannot be undone.',
      confirm: 'Delete everything',
      danger: true,
    );
    if (!sure || busy) return;
    setState(() => busy = true);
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
      if (mounted) setState(() => busy = false);
      say('Your data could not be deleted. Please try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    if (settings == null) return const LoadingPage(label: 'Loading settings');
    final facts = ref.watch(deviceFactsProvider);
    final vault = ref.watch(_vaultStatus).value;
    final soft = Palette.of(context).soft;
    return SubScreen(
      title: 'Privacy and lock',
      children: [
        _lockCard(settings, facts),
        if (vault?.persistence == 'memory')
          const NoticeCard(
            title: 'Secure storage is not working',
            text: 'Selenya cannot use the secure storage on this phone. Its keys are kept only until the app closes, so your data and any assistant key may not open again. Export your data to keep a copy.',
            glyph: Glyphs.warning,
          ),
        const SectionTitle('What leaves this phone'),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: Text(
            'A filled petal means something is being sent.',
            style: TypeScale.small.copyWith(color: soft),
          ),
        ),
        _leavesCard(settings, facts.value),
        RowsCard(
          rows: [
            CardRow(
              title: 'Export my data',
              text: 'Keep your own copy',
              glyph: Glyphs.backup,
              onTap: () => context.push(Routes.settings(SettingsPart.backup)),
            ),
            CardRow(
              title: 'Privacy policy',
              text: 'Opens in your browser',
              glyph: Glyphs.info,
              onTap: () => ref.read(deviceProvider).openLink(privacyPolicyUri),
            ),
          ],
          footer: PillButton(
            'Delete all data',
            look: ButtonLook.plain,
            onTap: _erase,
          ),
        ),
      ],
    );
  }

  Widget _lockCard(
    Map<String, String> settings,
    AsyncValue<DeviceFacts> facts,
  ) {
    final hasPin = settings[SK.pinHash] != null;
    final biometricOn = settings[SK.biometricLock] == '1';
    final status = facts.value?.biometrics;
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final name = _biometricName(status, ios: ios);
    final usable = status?.usable ?? false;
    final biometricText = status == null
        ? (facts.hasError ? 'Could not check this phone' : 'Checking…')
        : !usable
        ? status.reason ?? 'No enrolled biometric is available on this device.'
        : !hasPin && !biometricOn
        ? 'Set a PIN first so you always have a fallback.'
        : 'Use it instead of the PIN';
    final private = parseReminderPreferences(
      settings[reminderSettingsKey],
      timeZone: 'UTC',
      startDate: ref.watch(todayProvider),
      permission: 'not-requested',
    ).privatePreviews;
    return RowsCard(
      rows: [
        SwitchRow(
          title: 'PIN',
          text: 'Asked every time you open Selenya',
          glyph: Glyphs.lock,
          on: hasPin,
          onChanged: (_) => _togglePin(hasPin),
        ),
        SwitchRow(
          title: name,
          text: biometricText,
          glyph: status?.kind == 'face' ? Glyphs.good : Glyphs.privacy,
          on: biometricOn,
          // Turning it off always works.
          onChanged: biometricOn || (hasPin && usable)
              ? (_) => _toggleBiometrics(enabled: biometricOn, hasPin: hasPin)
              : null,
        ),
        CardRow(
          title: 'Hide in app switcher',
          text: _switcherText(hasPin, ios: ios),
          glyph: Glyphs.phone,
        ),
        CardRow(
          title: 'Private notifications',
          text: private ? 'On. Reminders show one neutral sentence.' : 'Off. Reminders use broad wording, never results or predictions.',
          glyph: Glyphs.reminder,
          onTap: () => context.push(Routes.settings(SettingsPart.reminders)),
        ),
      ],
    );
  }

  Widget _leavesCard(Map<String, String> settings, DeviceFacts? facts) {
    bool saved(String key) => (settings[key] ?? '').isNotEmpty;
    final oldBackup = saved(SK.recoveryCode) || saved(SK.backupEndpoint);
    final provider = aiKeyNames.containsKey(settings[SK.aiProvider])
        ? settings[SK.aiProvider]!
        : 'anthropic';
    final allowed = ref.watch(assistantAllowedProvider);
    final connected = allowed ? facts?.aiKeys.contains(provider) : false;
    return RowsCard(
      rows: [
        PetalRow(
          title: 'Cloud backup',
          text:
              'This version makes no new backups, so nothing is sent.'
              '${oldBackup ? ' An older encrypted copy may still be on the backup server.' : ''}',
          filled: false,
          state: 'Off',
        ),
        PetalRow(
          title: 'Partner sharing',
          text:
              'Not available in this version, so nothing new is sent.'
              '${saved(SK.partnerShareCode) ? ' The copy you shared earlier may still be on the backup server.' : ''}',
          filled: false,
          state: 'Off',
        ),
        PetalRow(
          title: 'Assistant',
          text: switch (connected) {
            null => 'Checking…',
            false when !allowed =>
              'Only for people aged 18 or over, so no questions are sent.',
            false => 'No key is saved, so no questions are sent.',
            true => _whatIsSent(
              provider,
              parseAssistantConsent(settings[SK.aiConsent]),
            ),
          },
          filled: connected ?? false,
          tone: Tone.period,
          state: connected == null
              ? null
              : connected
              ? 'On'
              : 'Off',
        ),
      ],
    );
  }
}

String _biometricName(BiometricStatus? status, {required bool ios}) =>
    switch (status?.kind) {
      'face' when ios => 'Face ID',
      'fingerprint' => ios ? 'Touch ID' : 'Fingerprint',
      _ when ios => 'Biometric unlock',
      _ => 'Fingerprint or face',
    };

/// Android 13 and later hides the pages with or without a PIN.
String _switcherText(bool hasPin, {required bool ios}) {
  if (ios) {
    return hasPin ? 'On while a PIN is set' : 'Off. Set a PIN to turn it on';
  }
  return hasPin
      ? 'On while a PIN is set. On Android 12 and older, this also blocks screenshots.'
      : 'On Android 13 and later it is always on. On Android 12 and older, set a PIN to turn it on. It then also blocks screenshots.';
}

/// What a question to the assistant takes with it.
String _whatIsSent(String provider, AssistantConsent consent) {
  final to = switch (provider) {
    'openai' => 'OpenAI',
    'openrouter' => 'OpenRouter, which passes it to the model you chose',
    _ => 'Anthropic',
  };
  final ticked = [
    if (consent.cycle) 'cycle dates and estimates',
    if (consent.symptoms) 'symptoms, moods, sleep and medicine',
    if (consent.fertility) 'fertility, contraception and pregnancy records',
    if (consent.notes) 'notes',
  ];
  return 'Each question you send goes to $to. Your key and the recent chat go with it. '
      '${ticked.isEmpty ? 'No tracker data is added.' : 'So does the tracker data you ticked: ${ticked.join(', ')}.'}';
}
