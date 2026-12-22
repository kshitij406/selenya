// Writes everything the installed app holds to a file, for tool/legacy/run.sh.
// Built as its own debug app and only ever installed on an emulator.
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:path_provider/path_provider.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/services/secure_vault.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  const vault = PlatformSecureVault();
  final store = HealthStore(AppDatabase.onDevice(), vault);
  final folder = await getApplicationSupportDirectory();
  final result = jsonEncode({
    'outcome': await store.legacyOutcome(),
    'records': {
      for (final MapEntry(:key, :value) in (await store.everything()).entries)
        key.name: value,
    },
    'secrets': {
      for (final key in const [
        SecureSecretKeys.openAiApiKey,
        SecureSecretKeys.anthropicApiKey,
        SecureSecretKeys.openRouterApiKey,
        SecureSecretKeys.dbEncryptionKey,
      ])
        key: await vault.read(key),
    },
  });
  final file = File('${folder.path}/inspection.part');
  await file.writeAsString(result, flush: true);
  await file.rename('${folder.path}/inspection.json');
}
