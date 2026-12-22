// What the phone can do and holds, for the settings pages.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/device.dart';
import '../services/native_services.dart';
import '../services/secure_vault.dart';
import 'providers.dart';

/// Loaded once per visit to the settings pages.
typedef DeviceFacts = ({
  String vault,
  BiometricStatus biometrics,
  HealthPlatformStatus health,
  bool widget,
  Set<String> aiKeys,
});

const aiKeyNames = {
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
      for (final MapEntry(key: provider, value: name) in aiKeyNames.entries)
        if ((await vault.read(name))?.isNotEmpty ?? false) provider,
    },
  );
});

/// The app icon in use. Null where it cannot be changed.
final appIconProvider = FutureProvider.autoDispose<AppIconChoice?>(
  (ref) => ref.watch(deviceProvider).appIcon(),
);
