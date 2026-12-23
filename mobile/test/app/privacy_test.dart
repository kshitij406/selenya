import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/app/router.dart';
import 'package:selenya/data/crypto.dart';
import 'package:selenya/domain/engine/reminder_preferences.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/native_services.dart';
import 'package:selenya/services/secure_vault.dart';
import 'package:selenya/ui/design/rows.dart';
import 'package:selenya/ui/screens/backup.dart';
import 'package:selenya/ui/screens/reminders.dart';
import 'package:selenya/ui/screens/settings.dart';

import '../support/app.dart';
import '../support/contrast.dart';
import '../support/memory_vault.dart';

class _Biometrics implements BiometricService {
  _Biometrics({this.kind = 'face', this.passes = true, this.reason});
  final String kind;
  bool passes;
  final String? reason;
  final asked = <String>[];

  @override
  Future<BiometricStatus> status() async => BiometricStatus(
    available: reason == null,
    enrolled: reason == null,
    kind: kind,
    reason: reason,
  );
  @override
  Future<BiometricResult> authenticate(String reason) async {
    asked.add(reason);
    return (authenticated: passes, errorCode: passes ? null : 'USER_CANCELLED');
  }
}

class _Notifications extends UnavailableNotifications {
  var cancelled = 0;
  @override
  Future<void> cancelAll() async => cancelled++;
}

class _Widgets extends UnavailableWidgets {
  var cleared = 0;
  @override
  Future<void> clear() async => cleared++;
}

class _Keystore extends MemoryVault {
  @override
  Future<SecureVaultStatus> status() async => const SecureVaultStatus(
    available: true,
    persistence: 'keystore',
    hardwareBacked: true,
  );
}

class _SafeApp extends TestApp {
  _SafeApp(super.tester);
  final _keystore = _Keystore();
  @override
  MemoryVault get vault => _keystore;
}

const _pin = {SK.pinSalt: 'c2FsdA==', SK.pinHash: 'stored-hash'};

Future<void> _open(
  TestApp app, {
  Map<String, String> settings = const {},
}) async {
  await app.seed(settings: {...onboarded, ...settings});
  await app.start();
  // A stored PIN locks the app at the start.
  if (settings.containsKey(SK.pinHash)) {
    app.container.read(sessionProvider.notifier).unlock();
  }
  await app.settle();
  await app.open(Routes.privacy);
}

Future<String?> _setting(TestApp app, String key) async {
  String? value;
  await app.tester.runAsync(() async => value = await app.store.setting(key));
  return value;
}

Finder _switch(String title) => find.widgetWithText(SwitchRow, title);

bool _isOn(TestApp app, String title) =>
    app.tester.widget<SwitchRow>(_switch(title)).on;

bool _enabled(TestApp app, String title) =>
    app.tester.widget<SwitchRow>(_switch(title)).onChanged != null;

PetalRow _petal(TestApp app, String title) =>
    app.tester.widget(find.widgetWithText(PetalRow, title));

/// Every word on screen, fields included.
String _shown(TestApp app) => [
  for (final element in find.byType(RichText).evaluate())
    (element.widget as RichText).text.toPlainText(),
  for (final field in app.tester.widgetList<EditableText>(
    find.byType(EditableText),
  ))
    field.obscureText ? '' : field.controller.text,
].join('\n');

Future<void> _enterPin(TestApp app, String pin) async {
  await app.tap(_switch('PIN'));
  expect(find.text('A PIN cannot be recovered'), findsOneWidget);
  await app.tap(find.text('Continue'));
  await app.tester.enterText(find.byType(TextField), pin);
  expect(
    app.tester.widget<TextField>(find.byType(TextField)).obscureText,
    true,
  );
  await app.tap(find.text('Set PIN'));
}

void main() {
  testApp('a new phone shows everything off', (app) async {
    await _open(app);
    expect(find.text('Privacy and lock'), findsOneWidget);
    expect(_isOn(app, 'PIN'), false);
    expect(_enabled(app, 'Fingerprint or face'), false);
    expect(
      find.text('No enrolled biometric is available on this device.'),
      findsOneWidget,
    );
    expect(find.textContaining('On Android 13 and later'), findsOneWidget);
    for (final title in ['Cloud backup', 'Partner sharing', 'Assistant']) {
      expect(_petal(app, title).filled, false, reason: title);
      expect(_petal(app, title).state, 'Off', reason: title);
    }
    expect(find.textContaining('may still be'), findsNothing);
  });

  testApp('a PIN is stored hashed and removed with biometric unlock', (
    app,
  ) async {
    app.biometrics = _Biometrics(kind: 'fingerprint');
    await _open(app);
    expect(
      find.text('Set a PIN first so you always have a fallback.'),
      findsOneWidget,
    );
    expect(_enabled(app, 'Fingerprint'), false);

    await _enterPin(app, '4826');
    expect(find.text('PIN lock enabled.'), findsOneWidget);
    final salt = await _setting(app, SK.pinSalt);
    String? hash;
    await app.tester.runAsync(() async => hash = await hashPin('4826', salt!));
    expect(await _setting(app, SK.pinHash), hash);
    expect(_isOn(app, 'PIN'), true);
    expect(find.textContaining('On while a PIN is set'), findsOneWidget);
    expect(app.device.hidden, true);
    expect(_shown(app), isNot(contains('4826')));
    expect(_shown(app), isNot(contains(hash!)));

    await app.tap(_switch('Fingerprint'));
    expect(await _setting(app, SK.biometricLock), '1');

    await app.tap(_switch('PIN'));
    expect(find.text('PIN lock removed.'), findsOneWidget);
    expect(await _setting(app, SK.pinHash), isNull);
    expect(await _setting(app, SK.pinSalt), isNull);
    expect(await _setting(app, SK.biometricLock), isNull);
    expect(app.device.hidden, false);
  });

  testApp('a short, lettered or cancelled PIN stores nothing', (app) async {
    await _open(app);
    for (final pin in ['12', 'ab1c', '']) {
      await _enterPin(app, pin);
      expect(find.text('PIN must be 4 digits.'), findsOneWidget, reason: pin);
      expect(await _setting(app, SK.pinHash), isNull);
    }
    await app.tap(_switch('PIN'));
    await app.tap(find.text('Cancel'));
    expect(await _setting(app, SK.pinHash), isNull);
    await app.tap(_switch('PIN'));
    await app.tap(find.text('Continue'));
    await app.tap(find.text('Cancel'));
    expect(await _setting(app, SK.pinHash), isNull);
    expect(await _setting(app, SK.pinSalt), isNull);
  });

  testApp('biometric unlock is confirmed, or stays off', (app) async {
    final biometrics = _Biometrics(passes: false);
    app.biometrics = biometrics;
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await _open(app, settings: _pin);
      await app.tap(_switch('Face ID'));
      expect(
        find.text('Biometric confirmation was cancelled.'),
        findsOneWidget,
      );
      expect(await _setting(app, SK.biometricLock), isNull);

      biometrics.passes = true;
      await app.tap(_switch('Face ID'));
      expect(biometrics.asked.last, 'Confirm biometric unlock for Selenya');
      expect(await _setting(app, SK.biometricLock), '1');
      expect(_isOn(app, 'Face ID'), true);
      expect(find.text('On while a PIN is set'), findsOneWidget);
      expect(find.textContaining('Android'), findsNothing);

      await app.tap(_switch('Face ID'));
      expect(find.text('Biometric unlock turned off.'), findsOneWidget);
      expect(await _setting(app, SK.biometricLock), isNull);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testApp('unavailable biometrics say why, and can still be turned off', (
    app,
  ) async {
    app.biometrics = _Biometrics(
      kind: 'fingerprint',
      reason: 'No fingerprint or face is set up on this phone.',
    );
    await _open(app, settings: {..._pin, SK.biometricLock: '1'});
    expect(
      find.text('No fingerprint or face is set up on this phone.'),
      findsOneWidget,
    );
    await app.tap(_switch('Fingerprint'));
    expect(await _setting(app, SK.biometricLock), isNull);
    expect(_enabled(app, 'Fingerprint'), false);
  });

  testApp('old copies on the server are mentioned without their codes', (
    app,
  ) async {
    await _open(
      app,
      settings: {
        SK.recoveryCode: 'ABCD1234EFGH5678',
        SK.backupEndpoint: 'https://relay.example',
        SK.partnerShareCode: 'PARTNERCODE9',
      },
    );
    expect(
      find.textContaining('older encrypted copy may still be'),
      findsOneWidget,
    );
    expect(find.textContaining('shared earlier may still be'), findsOneWidget);
    expect(_petal(app, 'Cloud backup').filled, false);
    expect(_petal(app, 'Partner sharing').filled, false);
    for (final secret in ['ABCD', 'PARTNERCODE9', 'relay.example']) {
      expect(_shown(app), isNot(contains(secret)));
    }
  });

  testApp('a saved key turns the assistant on and says what is sent', (
    app,
  ) async {
    app.vault.secrets[SecureSecretKeys.openAiApiKey] = 'sk-secret-value';
    await _open(
      app,
      settings: {
        SK.aiProvider: 'openai',
        SK.aiConsent: '{"cycle":true,"notes":true}',
      },
    );
    final row = _petal(app, 'Assistant');
    expect(row.filled, true);
    expect(row.state, 'On');
    expect(row.text, contains('OpenAI'));
    expect(row.text, contains('cycle dates and estimates, notes.'));
    expect(row.text, isNot(contains('symptoms')));
    expect(_shown(app), isNot(contains('sk-secret-value')));
  });

  testApp('a key for another provider leaves the assistant off', (app) async {
    app.vault.secrets[SecureSecretKeys.openAiApiKey] = 'sk-secret-value';
    await _open(app);
    expect(_petal(app, 'Assistant').state, 'Off');
  });

  testApp('notification wording follows the reminder setting', (app) async {
    await _open(
      app,
      settings: {reminderSettingsKey: '{"privatePreviews":false}'},
    );
    expect(find.textContaining('Off. Reminders use broad'), findsOneWidget);
    await app.tap(find.text('Private notifications'));
    expect(find.byType(RemindersScreen), findsOneWidget);
  });

  testApp('export opens settings and the policy opens a link', (app) async {
    await _open(app);
    await app.tap(find.text('Privacy policy'));
    expect(app.device.opened, [privacyPolicyUri]);
    await app.tap(find.text('Export my data'));
    expect(find.byType(BackupScreen), findsOneWidget);
  });

  testApp('memory-only key storage is explained', (app) async {
    await _open(app);
    expect(find.text('Secure storage is not working'), findsOneWidget);
    expect(_shown(app), isNot(contains('Session memory')));
  });

  testWidgets('safe key storage is not mentioned', (tester) async {
    final app = _SafeApp(tester);
    try {
      await _open(app);
      expect(find.textContaining('storage'), findsNothing);
      expect(find.textContaining('keystore'), findsNothing);
    } finally {
      await app.stop();
    }
  });

  testApp('delete all data asks first', (app) async {
    await _open(app);
    await app.tap(find.text('Delete all data'));
    expect(find.text('Delete all data?'), findsOneWidget);
    await app.tap(find.text('Cancel'));
    expect(await _setting(app, SK.onboarded), '1');
  });

  testApp('delete all data removes everything and both server copies', (
    app,
  ) async {
    final requests = <String>[];
    app.client = MockClient((request) async {
      requests.add(request.method);
      return http.Response('', 200);
    });
    final notifications = app.notifications = _Notifications();
    final widgets = app.widgets = _Widgets();
    app.vault.secrets[SecureSecretKeys.openAiApiKey] = 'sk-secret-value';
    await _open(
      app,
      settings: {
        SK.recoveryCode: 'ABCD1234EFGH5678',
        SK.partnerShareCode: 'PARTNERCODE9',
        SK.backupEndpoint: 'https://relay.example',
      },
    );
    final cancelled = notifications.cancelled;
    final cleared = widgets.cleared;
    await app.tap(find.text('Delete all data'));
    await app.tap(find.text('Delete everything'));
    expect(requests, ['DELETE', 'DELETE']);
    expect(notifications.cancelled, greaterThan(cancelled));
    expect(widgets.cleared, greaterThan(cleared));
    expect(app.vault.secrets[SecureSecretKeys.openAiApiKey], isNull);
    expect(await _setting(app, SK.onboarded), isNull);
    expect(find.text('Your data was deleted here only'), findsNothing);
  });

  testApp('a server copy that could not be deleted is reported', (app) async {
    app.client = MockClient((_) async => http.Response('', 500));
    await _open(
      app,
      settings: {
        SK.recoveryCode: 'ABCD1234EFGH5678',
        SK.backupEndpoint: 'https://relay.example',
      },
    );
    await app.tap(find.text('Delete all data'));
    await app.tap(find.text('Delete everything'));
    expect(find.text('Your data was deleted here only'), findsOneWidget);
    expect(find.textContaining('your encrypted cloud backup'), findsOneWidget);
    expect(_shown(app), isNot(contains('ABCD')));
    expect(await _setting(app, SK.recoveryCode), isNull);
    await app.tap(find.text('OK'));
  });

  testApp('partner view keeps the lock and delete, as before', (app) async {
    await _open(app, settings: {SK.partnerViewerMode: 'true'});
    await _enterPin(app, '1357');
    expect(await _setting(app, SK.pinHash), isNotNull);
    // The note about the PIN stands in front of the button for a moment.
    for (var i = 0; i < 12; i++) {
      await app.tester.pump(const Duration(seconds: 1));
    }
    await app.tap(find.text('Delete all data'));
    expect(find.text('Delete all data?'), findsOneWidget);
    await app.tap(find.text('Cancel'));
  });

  for (final brightness in Brightness.values) {
    for (final (width, scale) in [(412.0, 1.0), (320.0, 2.0)]) {
      testApp('reads well, ${brightness.name}, $width wide', (app) async {
        app.tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(
          app.tester.platformDispatcher.clearPlatformBrightnessTestValue,
        );
        app.vault.secrets[SecureSecretKeys.anthropicApiKey] = 'sk-ant-x';
        await app.seed(
          settings: {
            ...onboarded,
            SK.partnerShareCode: 'PARTNERCODE9',
            SK.recoveryCode: 'ABCD1234EFGH5678',
          },
        );
        await app.start(textScale: scale);
        app.tester.view.physicalSize = Size(width, 915);
        await app.open(Routes.privacy);
        expect(app.tester.takeException(), isNull);
        expect(unreadableTexts(app.tester), isEmpty);
      });
    }
  }
}
