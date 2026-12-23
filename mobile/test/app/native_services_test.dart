import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/domain/widget_snapshot.dart';
import 'package:selenya/services/native_services.dart';

import 'package:selenya/app/router.dart';
import 'package:selenya/ui/screens/settings.dart';

import '../support/app.dart';

class _Biometrics implements BiometricService {
  _Biometrics(this.code);
  final String? code;
  var prompts = 0;
  @override
  Future<BiometricStatus> status() async => const BiometricStatus(
    available: true,
    enrolled: true,
    kind: 'fingerprint',
  );
  @override
  Future<BiometricResult> authenticate(String reason) async {
    prompts++;
    return (authenticated: code == null, errorCode: code);
  }
}

class _Widgets implements WidgetService {
  CycleWidgetSnapshot? shown;
  @override
  Future<bool> available() async => true;
  @override
  Future<void> publish(CycleWidgetSnapshot snapshot) async => shown = snapshot;
  @override
  Future<void> clear() async => shown = null;
}

void main() {
  const locked = {
    SK.onboarded: '1',
    SK.pinHash: 'hash',
    SK.pinSalt: 'salt',
    SK.biometricLock: '1',
  };

  testApp('a fingerprint opens the app', (app) async {
    app.biometrics = _Biometrics(null);
    await app.seed(settings: locked);
    await app.start();
    expect(find.text('Enter your PIN'), findsNothing);
  });

  testApp('coming back asks only once the app is active', (app) async {
    final biometrics = _Biometrics('USER_CANCELLED');
    app.biometrics = biometrics;
    await app.seed(settings: locked);
    await app.start();
    expect(biometrics.prompts, 1);

    final binding = app.tester.binding;
    addTearDown(
      () => binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed),
    );
    // Opened with the PIN, then left and returned to.
    app.container.read(sessionProvider.notifier).unlock();
    await app.settle();
    for (final state in [
      AppLifecycleState.inactive,
      AppLifecycleState.hidden,
      AppLifecycleState.paused,
      AppLifecycleState.hidden,
      AppLifecycleState.inactive,
    ]) {
      binding.handleAppLifecycleStateChanged(state);
    }
    await app.settle();
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(biometrics.prompts, 1);

    binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await app.settle();
    expect(biometrics.prompts, 2);
  });

  testApp('cancelling the prompt shows no error', (app) async {
    app.biometrics = _Biometrics('USER_CANCELLED');
    await app.seed(settings: locked);
    await app.start();
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(find.textContaining('was unavailable'), findsNothing);
    final asked = (app.biometrics as _Biometrics).prompts;
    await app.tap(find.text('Fingerprint'));
    expect((app.biometrics as _Biometrics).prompts, asked + 1);
  });

  testApp('a lockout keeps the PIN screen and says so', (app) async {
    app.biometrics = _Biometrics('LOCKED_OUT');
    await app.seed(settings: locked);
    await app.start();
    expect(find.text('Enter your PIN'), findsOneWidget);
    expect(find.textContaining('Use your PIN'), findsOneWidget);
  });

  testApp('an iPhone shows Apple Health and the widget as unavailable', (
    app,
  ) async {
    debugDefaultTargetPlatformOverride = TargetPlatform.iOS;
    try {
      await app.seed(settings: const {SK.onboarded: '1'});
      await app.start();
      await app.open(Routes.you);
      await app.tap(find.text('Apple Health'));
      expect(find.text('Unavailable'), findsNWidgets(2));
      for (final row in [
        'Import period history from Apple Health',
        'Import other Apple Health data',
      ]) {
        await app.tap(find.text(row));
        expect(
          find.text('Apple Health import is not available in this version.'),
          findsWidgets,
        );
      }
      await app.open(Routes.settings(SettingsPart.about));
      expect(find.text('Unavailable'), findsOneWidget);
    } finally {
      debugDefaultTargetPlatformOverride = null;
    }
  });

  testApp('deleting all data empties the widget', (app) async {
    final widgets = _Widgets();
    app.widgets = widgets;
    await app.seed(settings: const {SK.onboarded: '1'});
    await app.start();
    expect(widgets.shown, isNotNull);
    await app.open(Routes.privacy);
    await app.tester.ensureVisible(find.text('Delete all data'));
    await app.tap(find.text('Delete all data'));
    await app.tap(find.text('Delete everything'));
    expect(widgets.shown, isNull);
  });
}
