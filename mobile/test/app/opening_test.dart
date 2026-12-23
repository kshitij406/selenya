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

void main() {
  testApp('plays over the app, then Summary takes over with one tick', (
    app,
  ) async {
    final haptics = recordHaptics(app.tester);
    await _start(app);
    await _play(app, _onlyOpening);
    expect(haptics, ['opening']);
    expect(_phase(app), OpeningPhase.entering);
    await app.tester.pump(const Duration(milliseconds: 16));
    expect(find.byType(CycleRing), findsOneWidget);
    await app.settle();
    await app.settle();
    expect(_phase(app), OpeningPhase.done);
    expect(find.byType(Opening), findsNothing);
    expect(find.text('Log period').hitTestable(), findsOneWidget);
    expect(haptics, ['opening', 'tick']);
  });

  for (final scale in [1.0, 1.6]) {
    testApp('Summary has its ring where the opening drew one, text $scale', (
      app,
    ) async {
      await _start(app, textScale: scale);
      final drawn = app.tester.getRect(
        find.byWidgetPredicate(
          (widget) => widget is CustomPaint && widget.painter is OpeningPainter,
        ),
      );
      await _play(app);
      await app.settle();
      await app.settle();
      final ring = app.tester.getRect(find.byType(CycleRing));
      expect(drawn.center.dx, moreOrLessEquals(ring.center.dx, epsilon: 1));
      expect(drawn.top, moreOrLessEquals(ring.top, epsilon: 1));
      expect(drawn.width, moreOrLessEquals(ring.width, epsilon: 1));
    });
  }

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
    await app.settle();
    expect(_phase(app), OpeningPhase.waiting);
    expect(find.byType(PinLockScreen), findsOneWidget);
    expect(find.byType(SummaryScreen), findsNothing);
    expect(biometrics.asked, 1);
    expect(haptics, ['opening']);

    app.container.read(sessionProvider.notifier).unlock();
    await app.tester.pump();
    expect(_phase(app), OpeningPhase.entering);
    await app.settle();
    await app.settle();
    expect(find.byType(SummaryScreen), findsOneWidget);
    expect(haptics, ['opening', 'tick']);
  });

  testApp('a tap skips it', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app);
    await app.tester.tapAt(const Offset(200, 500));
    await app.tester.pump();
    await app.tester.pump();
    expect(_phase(app), OpeningPhase.fading);
    await app.settle();
    expect(_phase(app), OpeningPhase.done);
    // The tap was for the opening, not for what lay behind it.
    expect(find.text('Log period').hitTestable(), findsOneWidget);
    expect(haptics, ['opening']);
  });

  testApp('is calm in a pregnancy', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app, settings: {...onboarded, SK.goal: 'pregnancy'});
    await app.settle();
    expect(_phase(app), OpeningPhase.done);
    expect(haptics, isEmpty);
  });

  testApp('is calm with reduced motion', (app) async {
    app.tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(
      app.tester.platformDispatcher.clearAccessibilityFeaturesTestValue,
    );
    final haptics = recordHaptics(app.tester);
    await _start(app);
    await app.settle();
    expect(_phase(app), OpeningPhase.done);
    expect(find.text('Log period').hitTestable(), findsOneWidget);
    expect(haptics, isEmpty);
  });

  testApp('Setup fades in', (app) async {
    final haptics = recordHaptics(app.tester);
    app.opening = true;
    await app.start();
    await app.settle();
    expect(_phase(app), OpeningPhase.done);
    expect(find.text('Get started'), findsOneWidget);
    expect(haptics, isEmpty);
  });

  testApp('a reminder or the widget goes straight to the page', (app) async {
    final haptics = recordHaptics(app.tester);
    app.device.direct = true;
    await _start(app);
    expect(_phase(app), OpeningPhase.done);
    expect(find.text('Log period').hitTestable(), findsOneWidget);
    expect(haptics, isEmpty);
  });

  testApp('a failed start shows the usual error', (app) async {
    app.legacy.failure = const LegacyReadFailed('unreadable');
    app.opening = true;
    await app.start();
    expect(find.byType(StartupErrorScreen), findsOneWidget);
    expect(find.byType(Opening), findsNothing);
  });

  testApp('the bead settles only after half an hour away', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app);
    await _play(app);
    await app.settle();
    await app.settle();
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
      await app.settle();
    }

    await away(const Duration(minutes: 5));
    expect(haptics, isEmpty);
    await away(const Duration(minutes: 31));
    expect(haptics, ['tick']);
    expect(find.byType(Opening), findsNothing);
  });

  testApp('says nothing with haptics off', (app) async {
    final haptics = recordHaptics(app.tester);
    await _start(app, settings: {...onboarded, SK.haptics: 'off'});
    await _play(app);
    await app.settle();
    await app.settle();
    expect(haptics, isEmpty);
  });
}
