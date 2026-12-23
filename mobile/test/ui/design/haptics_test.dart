import 'package:clock/clock.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:selenya/ui/design/haptics.dart';
import 'package:selenya/ui/design/tokens.dart';

import 'support.dart';

void main() {
  /// What the phone was asked to play.
  List<Map<Object?, Object?>> recordMessages(WidgetTester tester) {
    recordHaptics(tester);
    final sent = <Map<Object?, Object?>>[];
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Haptics.channel,
      (call) async {
        if (call.method == 'play') sent.add(call.arguments as Map);
        return null;
      },
    );
    return sent;
  }

  testWidgets('each name plays its own effect', (tester) async {
    final played = recordHaptics(tester);
    for (final (name, play) in [
      ('tick', Haptics.tick),
      ('edge', Haptics.edge),
      ('press', Haptics.press),
      ('fill1', Haptics.fill1),
      ('fill2', Haptics.fill2),
      ('fill3', Haptics.fill3),
      ('empty', Haptics.empty),
      ('periodLogged', Haptics.periodLogged),
      ('saved', Haptics.saved),
      ('warning', Haptics.warning),
      ('wrongPin', Haptics.wrongPin),
      ('opening', Haptics.opening),
      ('openingSoft', Haptics.openingSoft),
    ]) {
      Haptics.stop();
      play();
      expect(played.removeLast(), name);
      expect(played, isEmpty);
    }
    expect(HapticEffect.all, hasLength(13));
  });

  testWidgets('a fast spin ticks at most every 40 ms', (tester) async {
    final played = recordHaptics(tester);
    final start = DateTime(2026);
    for (var ms = 0; ms < 400; ms += 5) {
      withClock(Clock.fixed(start.add(Duration(milliseconds: ms))), () {
        Haptics.tick();
      });
    }
    expect(played, hasLength(10));
  });

  testWidgets('of two at once the stronger one plays', (tester) async {
    final played = recordHaptics(tester);
    withClock(Clock.fixed(DateTime(2026)), () {
      Haptics.press();
      Haptics.tick();
      Haptics.saved();
      Haptics.press();
      Haptics.saved();
    });
    expect(played, ['press', 'saved']);
  });

  testWidgets('light has no ticks and is 40% weaker', (tester) async {
    final sent = recordMessages(tester);
    double intensity() =>
        ((sent.last['touches']! as List).first as Map)['intensity'] as double;
    double scale() =>
        ((sent.last['beats']! as List).first as Map)['scale'] as double;
    Haptics.fill3();
    expect(intensity(), 0.85);
    Haptics.stop();
    Haptics.level = HapticLevel.light;
    addTearDown(() => Haptics.level = HapticLevel.full);
    Haptics.fill3();
    expect(intensity(), closeTo(0.51, 0.001));
    expect(scale(), closeTo(0.54, 0.001));
    Haptics.stop();
    Haptics.tick();
    expect(sent, hasLength(2));
  });

  testWidgets('off sends nothing at all', (tester) async {
    var calls = 0;
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Haptics.channel,
      (_) async => calls++,
    );
    Haptics.level = HapticLevel.off;
    addTearDown(() => Haptics.level = HapticLevel.full);
    for (final effect in HapticEffect.all) {
      Haptics.play(effect);
    }
    Haptics.prepare();
    expect(calls, 0);
  });

  testWidgets('quiet pages stay silent', (tester) async {
    final played = recordHaptics(tester);
    late BuildContext inside, outside, ended;
    await tester.pumpWidget(
      MaterialApp(
        theme: designTheme(Brightness.light),
        home: Builder(
          builder: (context) {
            outside = context;
            return Quiet(
              child: Builder(
                builder: (context) {
                  inside = context;
                  return const SizedBox();
                },
              ),
            );
          },
        ),
        builder: (_, child) => Stack(
          children: [
            child!,
            PlainLook(
              child: Builder(
                builder: (context) {
                  ended = context;
                  return const SizedBox();
                },
              ),
            ),
          ],
        ),
      ),
    );
    Haptics.press(inside);
    expect(played, isEmpty);
    // After a pregnancy has ended every page has the plain colours, and nothing
    // feels like more than a light tick.
    Haptics.periodLogged(ended);
    expect(played, ['tick']);
    Haptics.press(outside);
    expect(played, ['tick', 'press']);
  });

  testWidgets('a phone without the engine is not an error', (tester) async {
    recordHaptics(tester);
    tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
      Haptics.channel,
      null,
    );
    Haptics.saved();
    await tester.pump();
    expect(tester.takeException(), isNull);
  });

  test('the opening feels like what it shows', () {
    final opening = HapticEffect.opening;
    // The drop lands, the hum lasts while the moon is drawn, the logo pops.
    expect(opening.touches.map((touch) => touch.at), [250, 270, 650]);
    final hum = opening.touches[1];
    expect(hum.at + hum.length, 600);
    expect(opening.touches.last.intensity, 0.9);
    expect(opening.beats.last.at, 650);
    // Nothing falls in a pregnancy, so nothing lands.
    expect(HapticEffect.openingSoft.touches, hasLength(2));
    expect(HapticEffect.openingSoft.touches.last.intensity, 0.5);
  });
}
