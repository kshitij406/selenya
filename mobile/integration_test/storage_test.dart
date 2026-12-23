import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:path_provider/path_provider.dart';
import 'package:selenya/data/crypto.dart';
import 'package:selenya/data/database.dart';
import 'package:selenya/data/health_store.dart';
import 'package:selenya/domain/daily_log.dart';
import 'package:selenya/services/secure_vault.dart';

/// Runs on a device: the real Keystore or Keychain vault and database file.
void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();
  const vault = PlatformSecureVault();
  HealthStore open() => HealthStore(AppDatabase.onDevice(), vault);

  testWidgets('vault keeps, replaces and deletes secrets', (_) async {
    final status = await vault.status();
    expect(status.available, isTrue);
    expect(status.persistence, Platform.isIOS ? 'keychain' : 'keystore');
    await vault.write('test.secret', 'first — é🌙');
    await vault.write('test.secret', 'second — é🌙');
    expect(await vault.read('test.secret'), 'second — é🌙');
    await vault.delete('test.secret');
    expect(await vault.read('test.secret'), isNull);
    expect(() => vault.read('bad key!'), throwsArgumentError);
  });

  testWidgets('records persist and the file holds only ciphertext', (_) async {
    const note = 'zq-integration-note-zq';
    var store = open();
    await store.putDailyLog(
      DailyLog({'date': '1999-01-01', 'flow': 'light', 'notes': note}),
    );
    await store.close();
    store = open();
    expect((await store.dailyLog('1999-01-01'))!.notes, note);
    final folder = await getApplicationSupportDirectory();
    for (final file in folder.listSync(recursive: true).whereType<File>()) {
      final text = latin1.decode(file.readAsBytesSync());
      expect(text, isNot(contains(note)), reason: file.path);
    }
    await store.deleteDailyLog('1999-01-01');
    await store.close();
  });

  testWidgets('key derivation works natively on the device', (_) async {
    final watch = Stopwatch()..start();
    final envelope = await encryptJson({'a': 1}, 'pass');
    expect(await decryptJson(envelope, 'pass'), {'a': 1});
    debugPrint(
      'two 600,000-round derivations: ${watch.elapsedMilliseconds} ms',
    );
  });
}
