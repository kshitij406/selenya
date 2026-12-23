import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/app/opening.dart';
import 'package:selenya/app/providers.dart';
import 'package:selenya/services/legacy_data.dart';
import 'package:selenya/domain/setting_keys.dart';
import 'package:selenya/services/native_services.dart';
import 'package:selenya/ui/components/startup_error.dart';
import 'package:selenya/ui/design/cycle_ring.dart';
import 'package:selenya/ui/design/opening.dart';
import 'package:selenya/ui/design/summary_screen.dart';
import 'package:selenya/ui/screens/pin_lock.dart';

import '../support/app.dart';
import '../ui/design/support.dart';

const _pin = {...onboarded, SK.pinHash: 'x', SK.pinSalt: 'y'};

OpeningPhase _phase(TestApp app) => app.container.read(openingProvider).phase;

/// Nothing but the opening may be drawn. What is offstage is not found here.
void _onlyOpening() {
  expect(find.byType(Opening), findsOneWidget);
  expect(find.byType(SummaryScreen), findsNothing);
  expect(find.byType(CycleRing), findsNothing);
  expect(find.byType(PinLockScreen), findsNothing);
}

class _Biometrics implements BiometricService {
  var asked = 0;
  @override
  Future<BiometricStatus> status() async =>
      const BiometricStatus(available: true, enrolled: true, kind: 'face');
  @override
  Future<BiometricResult> authenticate(String reason) async {
    asked++;
    return (authenticated: false, errorCode: 'USER_CANCELLED');
  }
}

Future<void> _start(
  TestApp app, {
  Map<String, String> settings = onboarded,
  double textScale = 1,
}) async {
  app.opening = true;
  await app.seed(settings: settings, logs: periodLogs);
  await app.start(textScale: textScale);
}

/// Up to the end of the opening, frame by frame, [each] time looking on.
Future<void> _play(TestApp app, [void Function()? each]) async {
  for (var i = 0; i < 200 && _phase(app) == OpeningPhase.playing; i++) {
    each?.call();
    await app.tester.pump(const Duration(milliseconds: 16));
  }
  expect(_phase(app), isNot(OpeningPhase.playing));
}

OpeningExit? _exit(TestApp app) => app.container.read(openingProvider).exit;

Future<void> _untilDone(TestApp app) async {
  await app.settle();
  await app.settle();
}

void _reduceMotion(TestApp app) {
  app.tester.platformDispatcher.accessibilityFeaturesTestValue =
      const FakeAccessibilityFeatures(disableAnimations: true);
  addTearDown(
    app.tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
  );
}

void main() {
  testApp('plays over the app, then opens into the ring with one tick', (
    app,
  ) async {
    final haptics = recordHaptics(app.tester);
    await _start(app);
    await _play(app, _onlyOpening);
    expect(haptics, ['opening']);
    expect(_exit(app), OpeningExit.ring);
    await app.tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(CycleRing), findsOneWidget);
    // The page can be used while the logo is still leaving.
    expect(find.text('Log period').hitTestable(), findsOneWidget);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    expect(find.byType(Opening), findsNothing);
    expect(haptics, ['opening', 'tick']);
  });

  testApp('knows where the ring of Summary is', (app) async {
    await _start(app);
    await _play(app);
    await app.tester.pump(const Duration(milliseconds: 16));
    final ring = app.tester.getRect(find.byType(CycleRing));
    final place = OpeningPlace.find(ring: true)!;
    expect(place.center.dx, moreOrLessEquals(ring.center.dx, epsilon: 1));
    expect(place.top, moreOrLessEquals(ring.top, epsilon: 1));
    await _untilDone(app);
  });

  testApp('with a PIN nothing about the user is drawn before unlocking', (
    app,
  ) async {
    final haptics = recordHaptics(app.tester);
    final biometrics = app.biometrics = _Biometrics();
    await _start(app, settings: {..._pin, SK.biometricLock: '1'});
    await _play(app, () {
      _onlyOpening();
      expect(biometrics.asked, 0);
    });
    // The logo goes to the one of the lock, frame by frame.
    expect(_exit(app), OpeningExit.mark);
    while (_phase(app) == OpeningPhase.leaving) {
      await app.tester.pump(const Duration(milliseconds: 16));
      expect(find.byType(SummaryScreen), findsNothing);
      expect(find.byType(CycleRing), findsNothing);
      expect(find.byType(PinLockScreen), findsOneWidget);
    }
    expect(_phase(app), OpeningPhase.waiting);
    await app.settle();
    expect(find.byType(SummaryScreen), findsNothing);
    expect(OpeningPlace.markHidden.value, isFalse);
    expect(biometrics.asked, 1);
    expect(haptics, ['opening']);

    app.container.read(sessionProvider.notifier).unlock();
    await app.tester.pump();
    expect(_exit(app), OpeningExit.ring);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    expect(find.byType(SummaryScreen), findsOneWidget);
    expect(haptics, ['opening', 'tick']);
  });

  testApp('unlocking later only fades the page in', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app, settings: _pin);
    await _play(app);
    await _untilDone(app);
    final session = app.container.read(sessionProvider.notifier)..unlock();
    await _untilDone(app);
    haptics.clear();
    session.lockIfPinSet();
    await app.settle();
    expect(find.byType(SummaryScreen), findsNothing);
    session.unlock();
    await app.tester.pump();
    expect(_exit(app), OpeningExit.fade);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    expect(haptics, isEmpty);
  });

  testApp('a tap skips it', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app);
    await app.tester.tapAt(const Offset(200, 500));
    await app.tester.pump();
    await app.tester.pump();
    expect(_exit(app), OpeningExit.fade);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    // The tap was for the opening, not for what lay behind it.
    expect(find.text('Log period').hitTestable(), findsOneWidget);
    expect(haptics, ['opening']);
  });

  testApp('a tap with a PIN skips to the lock', (app) async {
    recordHaptics(app.tester);
    await _start(app, settings: _pin);
    await app.tester.tapAt(const Offset(200, 500));
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.waiting);
    expect(find.byType(PinLockScreen), findsOneWidget);
    expect(find.byType(SummaryScreen), findsNothing);
  });

  testApp('is softer in a pregnancy', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app, settings: {...onboarded, SK.goal: 'pregnancy'});
    await _play(app, _onlyOpening);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    expect(haptics.first, 'openingSoft');
    expect(haptics, isNot(contains('opening')));
  });

  testApp('plays in full for an empty app', (app) async {
    final haptics = recordHaptics(app.tester);
    app.opening = true;
    await app.seed(settings: onboarded);
    await app.start();
    await _play(app);
    expect(_exit(app), OpeningExit.ring);
    await _untilDone(app);
    expect(haptics.first, 'opening');
  });

  testApp('has one soft tap with reduced motion', (app) async {
    _reduceMotion(app);
    final haptics = recordHaptics(app.tester);
    await _start(app);
    await _play(app);
    expect(_exit(app), OpeningExit.fade);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    expect(find.text('Log period').hitTestable(), findsOneWidget);
    expect(haptics, ['empty']);
  });

  testApp('plays before setup and becomes its logo', (app) async {
    final haptics = recordHaptics(app.tester);
    app.opening = true;
    await app.start();
    await _play(app);
    expect(_exit(app), OpeningExit.mark);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    expect(OpeningPlace.markHidden.value, isFalse);
    expect(find.text('Get started'), findsOneWidget);
    expect(haptics, ['opening']);
  });

  testApp('a reminder or the widget goes straight to the page', (app) async {
    final haptics = recordHaptics(app.tester);
    app.device.direct = true;
    await _start(app);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    expect(find.text('Log period').hitTestable(), findsOneWidget);
    expect(haptics, isEmpty);
  });

  testApp('a failed start shows the usual error', (app) async {
    app.legacy.failure = const LegacyReadFailed('unreadable');
    app.opening = true;
    await app.start();
    await _untilDone(app);
    expect(find.byType(StartupErrorScreen), findsOneWidget);
    expect(find.byType(Opening), findsNothing);
  });

  testApp('coming back plays no opening', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app);
    await _play(app);
    await _untilDone(app);
    haptics.clear();
    Future<void> away(Duration time) async {
      for (final state in [
        AppLifecycleState.inactive,
        AppLifecycleState.hidden,
        AppLifecycleState.paused,
      ]) {
        app.tester.binding.handleAppLifecycleStateChanged(state);
      }
      app.now = app.now.add(time);
      for (final state in [
        AppLifecycleState.hidden,
        AppLifecycleState.inactive,
        AppLifecycleState.resumed,
      ]) {
        app.tester.binding.handleAppLifecycleStateChanged(state);
      }
      await app.tester.pump();
    }

    await away(const Duration(minutes: 5));
    expect(_phase(app), OpeningPhase.done);
    await away(const Duration(minutes: 31));
    expect(_exit(app), OpeningExit.fade);
    await _untilDone(app);
    expect(_phase(app), OpeningPhase.done);
    expect(haptics, isEmpty);
  });

  testApp('says nothing with haptics off', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app, settings: {...onboarded, SK.haptics: 'off'});
    await _play(app);
    await _untilDone(app);
    expect(haptics, isEmpty);
  });
}
