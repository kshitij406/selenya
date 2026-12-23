// Runs the app on seeded data held in memory, for comparing screens with the
// original. The phone's own data and Keystore are not touched. See preview.sh.
import 'dart:async';
import 'dart:convert';

import 'package:drift/native.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/app.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/data/transfer.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/services/legacy_data.dart';
import 'package:selenya/services/secure_vault.dart';

class _Vault implements SecureVault {
  final _secrets = <String, String>{};
  @override
  Future<SecureVaultStatus> status() async => const SecureVaultStatus(
    available: true,
    persistence: 'keystore',
    hardwareBacked: false,
  );
  @override
  Future<String?> read(String key) async => _secrets[key];
  @override
  Future<void> write(String key, String value) async => _secrets[key] = value;
  @override
  Future<void> delete(String key) async => _secrets.remove(key);
  @override
  Future<void> clear() async => _secrets.clear();
}

class _NoLegacyData implements LegacyDataSource {
  const _NoLegacyData();
  @override
  Future<bool> exists() async => false;
  @override
  Future<LegacyDatabase?> read() async => null;
}

Future<void> main() async {
  assert(kDebugMode);
  WidgetsFlutterBinding.ensureInitialized();
  SystemChrome.setEnabledSystemUIMode(SystemUiMode.edgeToEdge);
  final response = await http.get(Uri.parse('http://10.0.2.2:8123/state.json'));
  final state = jsonDecode(utf8.decode(response.bodyBytes)) as JsonMap;
  final vault = _Vault();
  final store = HealthStore(AppDatabase(NativeDatabase.memory()), vault);
  if (state['file'] case final file?) await applyImport(store, file);
  for (final MapEntry(:key, :value) in (state['settings'] as Map).entries) {
    await store.setSetting(key as String, value as String);
  }
  final now = DateTime.parse(state['now'] as String);
  final container = ProviderContainer(
    overrides: [
      vaultProvider.overrideWithValue(vault),
      storeProvider.overrideWithValue(store),
      legacyDataProvider.overrideWithValue(const _NoLegacyData()),
      clockProvider.overrideWithValue(() => now),
    ],
  );
  runApp(
    UncontrolledProviderScope(container: container, child: const SelenyaApp()),
  );
  await container.read(startupProvider.future);
  if (state['route'] case final String route) {
    // The first page has to exist before another can open on top of it.
    await Future<void>.delayed(const Duration(milliseconds: 600));
    final router = container.read(routerProvider);
    route.startsWith('=')
        ? router.go(route.substring(1))
        : unawaited(router.push(route));
  }
}
