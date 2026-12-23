import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/data/crypto.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/native_services.dart';
import 'package:selenya/ui/design/buttons.dart';
import 'package:selenya/ui/screens/pin_lock.dart';

import '../support/app.dart';

const _remote = {
  SK.recoveryCode: 'ABCD-EFGH-JKLM-NPQR',
  SK.backupEndpoint: 'https://relay.example',
};
const _viewing = {
  SK.partnerViewerMode: 'true',
  SK.partnerViewerLabel: 'Sam',
  SK.partnerViewCode: 'WXYZ-WXYZ-WXYZ-WXYZ',
};

class _Face implements BiometricService {
  var passes = false;
  @override
  Future<BiometricStatus> status() async => const BiometricStatus(
    available: true,
    enrolled: true,
    kind: 'fingerprint',
  );
  @override
  Future<BiometricResult> authenticate(String reason) async =>
      (authenticated: passes, errorCode: passes ? null : 'USER_CANCELLED');
}

/// Fails the test as soon as anything is sent.
http.Client _silent(List<http.Request> sent) => MockClient((request) async {
  sent.add(request);
  return http.Response('{}', 200);
});

Future<int> _days(TestApp app) async => (await app.tester.runAsync(
  () async => (await app.store.dailyLogs()).length,
))!;

Future<Map<String, String>> _settings(TestApp app) async =>
    (await app.tester.runAsync(app.store.settings))!;

void main() {
  group('lock page', () {
    late List<http.Request> sent;

    Future<void> lock(
      TestApp app, {
      Map<String, String> more = const {},
    }) async {
      sent = [];
      app.client = _silent(sent);
      final hash = await app.tester.runAsync(() => hashPin('4826', 'c2FsdA=='));
      await app.seed(
        settings: {
          ...onboarded,
          ..._remote,
          SK.pinSalt: 'c2FsdA==',
          SK.pinHash: hash!,
          ...more,
        },
        logs: periodLogs,
      );
      await app.start();
      await app.tap(find.text('Can’t unlock?'));
    }

    testApp('erases only after two confirmations', (app) async {
      await lock(app);
      final days = await _days(app);
      expect(find.textContaining('cannot be recovered'), findsOneWidget);

      await app.tap(find.text('Erase Selenya on this phone'));
      expect(await _days(app), days);
      final first = app.tester.getCenter(find.text('Continue to erase'));
      await app.tap(find.text('Continue to erase'));
      expect(await _days(app), days);
      final last = app.tester.getRect(find.text('Erase everything now'));
      expect(last.inflate(20).contains(first), isFalse);

      await app.tap(find.text('Keep my data'));
      expect(find.text('Enter your PIN'), findsOneWidget);
      expect(await _days(app), days);

      await app.tap(find.text('Can’t unlock?'));
      await app.tap(find.text('Erase Selenya on this phone'));
      await app.tap(find.text('Continue to erase'));
      await app.tap(find.text('Erase everything now'));
      await app.settle();
      expect(await _days(app), 0);
      expect(find.byType(PinLockScreen), findsNothing);
      expect(app.container.read(sessionProvider).onboarded, isFalse);
      // The backup is what they need next.
      expect(sent, isEmpty);
    });

    for (final width in [320.0, 360.0, 375.0, 390.0, 412.0, 430.0]) {
      testApp('a double tap never erases, $width wide', (app) async {
        await lock(app);
        addTearDown(
          app.tester.platformDispatcher.clearTextScaleFactorTestValue,
        );
        for (final scale in [1.0, 1.3, 2.0]) {
          app.tester.platformDispatcher.textScaleFactorTestValue = scale;
          app.tester.view.physicalSize = Size(width, 844);
          await app.settle();
          await app.tap(find.text('Erase Selenya on this phone'));
          await app.tester.ensureVisible(find.text('Continue to erase'));
          await app.settle();
          final button = find.widgetWithText(PillButton, 'Continue to erase');
          final first = app.tester.getRect(button);
          await app.tap(find.text('Continue to erase'));
          final last = app.tester.getRect(
            find.widgetWithText(PillButton, 'Erase everything now'),
          );
          expect(last.overlaps(first), isFalse, reason: 'text $scale');
          await app.tap(find.text('Keep my data'));
          await app.tap(find.text('Can’t unlock?'));
        }
      });
    }

    testApp('explains and retries the fingerprint', (app) async {
      final finger = app.biometrics = _Face();
      await lock(app, more: {SK.biometricLock: '1'});
      expect(find.text('Use Fingerprint'), findsOneWidget);
      finger.passes = true;
      await app.tap(find.text('Try Fingerprint'));
      expect(find.byType(PinLockScreen), findsNothing);
    });

    testApp('says when the fingerprint was never turned on', (app) async {
      await lock(app);
      expect(find.textContaining('not turned on for Selenya'), findsOneWidget);
      expect(find.textContaining('Try '), findsNothing);
      await app.tap(find.text('Back to the PIN'));
      expect(find.text('Enter your PIN'), findsOneWidget);
    });

    Future<void> lockedOut(TestApp app, Map<String, String> wait) async {
      await app.seed(
        settings: {
          ...onboarded,
          SK.pinSalt: 'c2FsdA==',
          SK.pinHash: 'x',
          SK.pinFailCount: '6',
          ...wait,
        },
      );
      await app.start();
    }

    testApp('a clock set forward does not end the wait', (app) async {
      var up = const Duration(hours: 5);
      app.device.clock = () => up;
      await lockedOut(app, {SK.pinLockWait: '${up.inMilliseconds}:60'});
      expect(find.textContaining('Try again in 60s'), findsOneWidget);
      app.now = app.now.add(const Duration(days: 2));
      await app.tester.pump(const Duration(seconds: 1));
      await app.tester.pump();
      expect(find.textContaining('Try again in 60s'), findsOneWidget);
      up += const Duration(seconds: 61);
      await app.tester.pump(const Duration(seconds: 1));
      await app.tester.pump();
      expect(find.textContaining('Too many attempts'), findsNothing);
    });

    testApp('nor with the wait that the old version stored', (app) async {
      const up = Duration(hours: 5);
      app.device.clock = () => up;
      await lockedOut(app, {
        SK.pinLockUntil:
            '${app.now.add(const Duration(seconds: 90)).millisecondsSinceEpoch}',
      });
      app.now = app.now.add(const Duration(days: 2));
      await app.tester.pump(const Duration(seconds: 1));
      await app.tester.pump();
      expect(find.textContaining('Try again in 90s'), findsOneWidget);
    });

    testApp('a restarted phone starts the wait again', (app) async {
      app.device.clock = () => const Duration(minutes: 1);
      await lockedOut(app, {SK.pinLockWait: '18000000:120'});
      expect(find.textContaining('Try again in 120s'), findsOneWidget);
    });

    testApp('a clock set back does not make the wait longer', (app) async {
      await app.seed(
        settings: {
          ...onboarded,
          SK.pinSalt: 'c2FsdA==',
          SK.pinHash: 'x',
          SK.pinFailCount: '6',
          SK.pinLockUntil:
              '${app.now.add(const Duration(days: 3)).millisecondsSinceEpoch}',
        },
      );
      await app.start();
      expect(find.textContaining('Try again in 300s'), findsOneWidget);
    });
  });

  group('partner view', () {
    late List<http.Request> sent;

    Future<int> open(TestApp app) async {
      sent = [];
      app.client = _silent(sent);
      await app.seed(
        settings: {...onboarded, ..._remote, ..._viewing},
        logs: periodLogs,
      );
      await app.start();
      await app.open('/settings/partner');
      await app.tap(find.text('Stop viewing'));
      return _days(app);
    }

    testApp('can be left without deleting anything', (app) async {
      final days = await open(app);
      await app.tap(find.text('Yes, or I am not sure'));
      await app.tap(find.text('Stop viewing').last);
      await app.settle();
      expect(await _days(app), days);
      final settings = await _settings(app);
      for (final key in _viewing.keys) {
        expect(settings, isNot(contains(key)));
      }
      for (final MapEntry(:key, :value) in _remote.entries) {
        expect(settings[key], value);
      }
      expect(app.container.read(partnerViewProvider).active, isFalse);
      expect(sent, isEmpty);
    });

    testApp('removes a copy that is only theirs, after a yes', (app) async {
      final days = await open(app);
      await app.tap(find.text('No, it is all theirs'));
      await app.tap(find.text('Cancel'));
      expect(await _days(app), days);
      expect(app.container.read(partnerViewProvider).active, isTrue);

      await app.tap(find.text('Stop viewing'));
      await app.tap(find.text('No, it is all theirs'));
      await app.tap(find.text('Remove their copy'));
      await app.settle();
      expect(await _days(app), 0);
      expect(app.container.read(sessionProvider).onboarded, isFalse);
      expect(sent, isEmpty);
    });
  });
}
