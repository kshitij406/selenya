import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:selenya/services/secure_vault.dart';

/// Needs the original app installed and opened once first, then this app
/// installed over it. Run with tool/check_old_vault.sh, on an emulator only.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('opens the database key saved by the original app', (_) async {
    const vault = PlatformSecureVault();
    final key = await vault.read(SecureSecretKeys.dbEncryptionKey);
    // Compare the length only, so a failure can never print the key.
    expect(key == null ? 0 : base64.decode(key).length, 32);
  });
}
