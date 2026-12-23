import 'package:selenya/services/secure_vault.dart';

class MemoryVault implements SecureVault {
  final Map<String, String> secrets = {};

  @override
  Future<SecureVaultStatus> status() async => const SecureVaultStatus(
    available: true,
    persistence: 'memory',
    hardwareBacked: false,
  );
  @override
  Future<String?> read(String key) async => secrets[key];
  @override
  Future<void> write(String key, String value) async => secrets[key] = value;
  @override
  Future<void> delete(String key) async => secrets.remove(key);
  @override
  Future<void> clear() async => secrets.clear();
}
