import 'package:flutter/services.dart';

/// Names of the secrets in the device vault. Shared with the original app, so
/// they must not change.
abstract final class SecureSecretKeys {
  static const openAiApiKey = 'openai-api-key';
  static const anthropicApiKey = 'anthropic-api-key';
  static const openRouterApiKey = 'openrouter-api-key';
  static const dbEncryptionKey = 'db-encryption-key';
}

class SecureVaultStatus {
  const SecureVaultStatus({
    required this.available,
    required this.persistence,
    required this.hardwareBacked,
  });
  final bool available;

  /// keychain | keystore | memory
  final String persistence;
  final bool hardwareBacked;
}

/// Secrets held by Android Keystore or iOS Keychain, never by the database.
abstract interface class SecureVault {
  Future<SecureVaultStatus> status();
  Future<String?> read(String key);
  Future<void> write(String key, String value);
  Future<void> delete(String key);
  Future<void> clear();
}

/// Port of app/src/native/secureVault.ts. The native side is SecureVault.kt on
/// Android and SecureVault in AppDelegate.swift on iOS.
class PlatformSecureVault implements SecureVault {
  const PlatformSecureVault();
  static const _channel = MethodChannel('app.lunara.mobile/vault');

  static String _checked(String key) {
    if (!RegExp(r'^[A-Za-z0-9._-]{1,128}$').hasMatch(key)) {
      throw ArgumentError(
        'Secret keys may only contain letters, numbers, dots, dashes, and underscores.',
      );
    }
    return key;
  }

  @override
  Future<SecureVaultStatus> status() async {
    final value = await _channel.invokeMapMethod<String, Object?>('status');
    return SecureVaultStatus(
      available: value?['available'] == true,
      persistence: value?['persistence'] as String? ?? 'memory',
      hardwareBacked: value?['hardwareBacked'] == true,
    );
  }

  @override
  Future<String?> read(String key) =>
      _channel.invokeMethod<String>('read', {'key': _checked(key)});

  @override
  Future<void> write(String key, String value) => _channel.invokeMethod<void>(
    'write',
    {'key': _checked(key), 'value': value},
  );

  @override
  Future<void> delete(String key) =>
      _channel.invokeMethod<void>('delete', {'key': _checked(key)});

  @override
  Future<void> clear() => _channel.invokeMethod<void>('clear');
}
