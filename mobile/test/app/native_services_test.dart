import 'package:flutter_test/flutter_test.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/domain/widget_snapshot.dart';
import 'package:selenya/services/native_services.dart';

import '../support/app.dart';

class _Biometrics implements BiometricService {
  _Biometrics(this.code);
  final String? code;
  @override
  Future<BiometricStatus> status() async => const BiometricStatus(
    available: true,
    enrolled: true,
    kind: 'fingerprint',
  );
  @override
  Future<BiometricResult> authenticate(String reason) async =>
      (authenticated: code == null, errorCode: code);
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
    expect(find.text('Enter PIN'), findsNothing);
  });

  testApp('cancelling the prompt shows no error', (app) async {
    app.biometrics = _Biometrics('USER_CANCELLED');
    await app.seed(settings: locked);
    await app.start();
    expect(find.text('Enter PIN'), findsOneWidget);
    expect(find.textContaining('was unavailable'), findsNothing);
  });

  testApp('a lockout keeps the PIN screen and says so', (app) async {
    app.biometrics = _Biometrics('LOCKED_OUT');
    await app.seed(settings: locked);
    await app.start();
    expect(find.text('Enter PIN'), findsOneWidget);
    expect(find.textContaining('Use your PIN'), findsOneWidget);
  });

  testApp('deleting all data empties the widget', (app) async {
    final widgets = _Widgets();
    app.widgets = widgets;
    await app.seed(settings: const {SK.onboarded: '1'});
    await app.start();
    expect(widgets.shown, isNotNull);
    await app.tap(find.text('Settings'));
    await app.tester.ensureVisible(find.text('Delete all data'));
    await app.tap(find.text('Delete all data'));
    await app.tap(find.text('Delete everything'));
    expect(widgets.shown, isNull);
  });
}
