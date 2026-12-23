import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'tokens.dart';

/// How much the app vibrates. Light has no ticks and is 40% weaker.
enum HapticLevel { full, light, off }

/// One touch in an effect, for Core Haptics. [length] makes it a buzz.
typedef Touch = ({int at, double intensity, double sharpness, int length});

/// One primitive in an effect, for Android's `VibrationEffect.Composition`.
typedef Beat = ({int at, String primitive, double scale});

/// What a phone does that cannot play the primitives. A phone with only a basic
/// motor plays [click] and [reject], and is silent for the rest: a buzz is
/// worse than nothing.
enum HapticFallback { none, tick, click, heavy, doubleClick, reject }

/// A named effect with its values for both platforms.
class HapticEffect {
  const HapticEffect(
    this.name, {
    required this.strength,
    required this.touches,
    required this.beats,
    required this.fallback,
    this.main = false,
    this.fade = const [],
    this.system,
    this.length = 20,
  });
  final String name;

  /// The stronger effect wins when two would play at once.
  final int strength;
  final List<Touch> touches;

  /// Strength over time for all [touches], as milliseconds and a factor.
  final List<(int, double)> fade;
  final List<Beat> beats;
  final HapticFallback fallback;

  /// Worth one short click on a phone with only a basic motor.
  final bool main;

  /// The system's own "warning" or "error", instead of [touches].
  final String? system;

  /// How long it lasts, in milliseconds.
  final int length;

  static Touch _hit(double intensity, double sharpness, [int at = 0]) =>
      (at: at, intensity: intensity, sharpness: sharpness, length: 0);

  static final tick = HapticEffect(
    'tick',
    strength: 1,
    touches: [_hit(0.35, 0.7)],
    beats: const [(at: 0, primitive: 'lowTick', scale: 0.4)],
    fallback: HapticFallback.tick,
  );
  static final edge = HapticEffect(
    'edge',
    strength: 2,
    touches: [_hit(0.6, 0.5)],
    beats: const [(at: 0, primitive: 'tick', scale: 0.8)],
    fallback: HapticFallback.tick,
  );
  static final press = HapticEffect(
    'press',
    strength: 2,
    touches: [_hit(0.4, 0.5)],
    beats: const [(at: 0, primitive: 'tick', scale: 0.5)],
    fallback: HapticFallback.tick,
  );
  static final fill1 = HapticEffect(
    'fill1',
    strength: 3,
    touches: [_hit(0.4, 0.4)],
    beats: const [(at: 0, primitive: 'click', scale: 0.4)],
    fallback: HapticFallback.tick,
  );
  static final fill2 = HapticEffect(
    'fill2',
    strength: 3,
    touches: [_hit(0.6, 0.4)],
    beats: const [(at: 0, primitive: 'click', scale: 0.6)],
    fallback: HapticFallback.click,
  );
  static final fill3 = HapticEffect(
    'fill3',
    strength: 3,
    touches: [_hit(0.85, 0.4)],
    beats: const [(at: 0, primitive: 'click', scale: 0.9)],
    fallback: HapticFallback.heavy,
  );
  static final empty = HapticEffect(
    'empty',
    strength: 2,
    touches: [_hit(0.3, 0.2)],
    beats: const [(at: 0, primitive: 'lowTick', scale: 0.6)],
    fallback: HapticFallback.tick,
  );
  static final periodLogged = HapticEffect(
    'periodLogged',
    strength: 5,
    main: true,
    length: 230,
    touches: [
      (at: 0, intensity: 0.6, sharpness: 0.4, length: 180),
      _hit(0.9, 0.4, 180),
    ],
    // The buzz rises from 0.2 to 0.6, and the hit is not weakened.
    fade: const [(0, 0.33), (179, 1)],
    beats: const [
      (at: 0, primitive: 'quickRise', scale: 0.5),
      (at: 180, primitive: 'thud', scale: 0.7),
    ],
    fallback: HapticFallback.heavy,
  );
  static final saved = HapticEffect(
    'saved',
    strength: 4,
    main: true,
    length: 110,
    touches: [_hit(0.5, 0.5), _hit(0.8, 0.5, 90)],
    beats: const [
      (at: 0, primitive: 'click', scale: 0.5),
      (at: 90, primitive: 'click', scale: 0.8),
    ],
    fallback: HapticFallback.doubleClick,
  );
  static final warning = HapticEffect(
    'warning',
    strength: 6,
    main: true,
    length: 150,
    system: 'warning',
    touches: [_hit(0.8, 0.5), _hit(0.6, 0.5, 120)],
    beats: const [
      (at: 0, primitive: 'click', scale: 0.8),
      (at: 120, primitive: 'click', scale: 0.6),
    ],
    fallback: HapticFallback.reject,
  );
  static final wrongPin = HapticEffect(
    'wrongPin',
    strength: 6,
    main: true,
    length: 150,
    system: 'error',
    touches: [_hit(0.9, 0.6), _hit(0.9, 0.6, 90)],
    beats: const [
      (at: 0, primitive: 'click', scale: 0.9),
      (at: 90, primitive: 'click', scale: 0.9),
    ],
    fallback: HapticFallback.reject,
  );

  /// The drop lands, a hum rises while the moon is drawn, and the logo pops.
  /// Counted from the first frame of the opening.
  static const dropLands = 250;
  static const logoPops = 650;
  static HapticEffect _opening(
    String name, {
    required bool lands,
    required double hum,
    required double thud,
  }) => HapticEffect(
    name,
    strength: 7,
    main: true,
    length: logoPops + 80,
    touches: [
      if (lands) _hit(0.45, 0.6, dropLands),
      (at: dropLands + 20, intensity: hum, sharpness: 0.15, length: 330),
      _hit(thud, 0.3, logoPops),
    ],
    fade: const [
      (0, 1),
      (dropLands + 10, 1),
      (dropLands + 20, 0.2),
      (dropLands + 345, 1),
    ],
    beats: [
      if (lands) (at: dropLands, primitive: 'tick', scale: 0.6),
      for (var i = 0; i < 6; i++)
        (
          at: dropLands + 60 + i * 50,
          primitive: 'lowTick',
          scale: hum * (0.3 + i * 0.12),
        ),
      (at: logoPops, primitive: 'thud', scale: thud * 0.8),
    ],
    fallback: HapticFallback.none,
  );
  static final opening = _opening('opening', lands: true, hum: 0.5, thud: 0.9);
  static final openingSoft = _opening(
    'openingSoft',
    lands: false,
    hum: 0.3,
    thud: 0.5,
  );

  static final all = [
    tick,
    edge,
    press,
    fill1,
    fill2,
    fill3,
    empty,
    periodLogged,
    saved,
    warning,
    wrongPin,
    opening,
    openingSoft,
  ];

  /// The same effect with other values, for tuning on a real phone.
  HapticEffect tuned({required double intensity, required double sharpness}) =>
      HapticEffect(
        name,
        strength: strength,
        length: length,
        main: main,
        fade: fade,
        fallback: fallback,
        touches: [
          for (final touch in touches)
            (
              at: touch.at,
              intensity: (touch.intensity * intensity).clamp(0, 1),
              sharpness: (touch.sharpness * sharpness).clamp(0, 1),
              length: touch.length,
            ),
        ],
        beats: [
          for (final beat in beats)
            (
              at: beat.at,
              primitive: beat.primitive,
              scale: (beat.scale * intensity).clamp(0, 1),
            ),
        ],
      );

  Map<String, Object?> _message(double factor) => {
    'name': name,
    'main': main,
    'system': system,
    'fallback': fallback.name,
    // The system's own effects cannot be made weaker.
    'touches': [
      for (final touch in touches)
        {
          'at': touch.at / 1000,
          'intensity': touch.intensity * factor,
          'sharpness': touch.sharpness,
          'length': touch.length / 1000,
        },
    ],
    'fade': [
      for (final (at, value) in fade) [at / 1000, value],
    ],
    'beats': [
      for (final beat in beats)
        {
          'at': beat.at,
          'primitive': beat.primitive,
          'scale': beat.scale * factor,
        },
    ],
  };
}

/// Every vibration of the app, by what it means. Screens use these names and
/// never a platform haptic.
///
/// Nothing vibrates for scrolling, going back, opening a page, typing, a
/// prediction or a late period. Shared controls pass their context: [Quiet]
/// silences the safety questions, and after a pregnancy loss every effect is a
/// light tick.
abstract final class Haptics {
  static const channel = MethodChannel('app.lunara.mobile/haptics');

  static HapticLevel level = HapticLevel.full;

  /// Strength and sharpness as factors, by the name of an effect. Only the Feel
  /// lab fills this.
  static final tuning = <String, (double, double)>{};

  static DateTime? _start;
  static HapticEffect? _playing;

  /// The bead crosses a day, or a slider moves one step.
  static void tick([BuildContext? context]) => play(HapticEffect.tick, context);

  /// The bead enters another phase or reaches the end.
  static void edge([BuildContext? context]) => play(HapticEffect.edge, context);

  /// A finger goes down on a main button.
  static void press([BuildContext? context]) =>
      play(HapticEffect.press, context);

  /// A flow or symptom level goes up to 1, 2 or 3.
  static void fill1([BuildContext? context]) =>
      play(HapticEffect.fill1, context);
  static void fill2([BuildContext? context]) =>
      play(HapticEffect.fill2, context);
  static void fill3([BuildContext? context]) =>
      play(HapticEffect.fill3, context);

  /// A choice is made or taken back.
  static void chip(BuildContext context, {required bool on}) =>
      on ? tick(context) : empty(context);

  /// A level or a selection is removed.
  static void empty([BuildContext? context]) =>
      play(HapticEffect.empty, context);

  /// The Log period button has finished filling.
  static void periodLogged([BuildContext? context]) =>
      play(HapticEffect.periodLogged, context);

  /// Setup is finished, a backup is made or an import is done.
  static void saved([BuildContext? context]) =>
      play(HapticEffect.saved, context);

  /// Before deleting something or stopping sharing.
  static void warning([BuildContext? context]) =>
      play(HapticEffect.warning, context);
  static void wrongPin([BuildContext? context]) =>
      play(HapticEffect.wrongPin, context);

  /// Something failed. It feels like a wrong PIN.
  static void error([BuildContext? context]) =>
      play(HapticEffect.wrongPin, context);

  /// Something comes to rest: a sheet, a card, the logo with reduced motion.
  static void soft([BuildContext? context]) =>
      play(HapticEffect.empty, context);

  /// All of the opening except its last tick, as one pattern.
  static void opening([BuildContext? context]) =>
      play(HapticEffect.opening, context);
  static void openingSoft([BuildContext? context]) =>
      play(HapticEffect.openingSoft, context);

  /// Starts the phone's haptic engine, so the first effect is not late. Done
  /// when it runs, or soon after when the phone does not answer.
  static Future<void> prepare() async {
    if (level == HapticLevel.off) return;
    await _invoke(
      'prepare',
      null,
    ).timeout(const Duration(milliseconds: 200), onTimeout: () {});
  }

  /// Ends what is playing, such as when the opening is skipped.
  static void stop() {
    _playing = null;
    _start = null;
    if (level != HapticLevel.off) _send('stop');
  }

  static void play(HapticEffect effect, [BuildContext? context]) {
    if (level == HapticLevel.off) return;
    if (context != null) {
      if (Quiet.of(context)) return;
      // After a loss nothing feels like more than a light tick.
      if (Palette.of(context).plain) effect = HapticEffect.tick;
    }
    if (level == HapticLevel.light && effect.strength == 1) return;
    final now = clock.now();
    if (_playing case final playing?) {
      final since = now.difference(_start!).inMilliseconds;
      // At most 25 a second, or a fast spin would feel like a buzz.
      final pause = effect.strength == 1 && playing.strength == 1;
      if (since >= 0 &&
          since < (pause ? 40 : playing.length) &&
          effect.strength <= playing.strength) {
        return;
      }
    }
    // And lighter the closer they come.
    final last = _start;
    var speed = 1.0;
    if (effect.strength == 1 && last != null) {
      final since = now.difference(last).inMilliseconds;
      if (since >= 0 && since < 120) speed = 0.5 + 0.5 * since / 120;
    }
    _playing = effect;
    _start = now;
    final tuned = switch (tuning[effect.name]) {
      (final strength, final sharpness) => effect.tuned(
        intensity: strength,
        sharpness: sharpness,
      ),
      null => effect,
    };
    _send(
      'play',
      tuned._message(speed * (level == HapticLevel.light ? 0.6 : 1)),
    );
  }

  static void _send(String method, [Object? arguments]) =>
      unawaited(_invoke(method, arguments));

  /// A phone that cannot vibrate must never stop what the user was doing.
  static Future<void> _invoke(String method, Object? arguments) async {
    try {
      await channel.invokeMethod<void>(method, arguments);
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
    }
  }
}

/// Silences every control in [child]: the safety and self-harm questions.
class Quiet extends InheritedWidget {
  const Quiet({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<Quiet>() != null;

  @override
  bool updateShouldNotify(Quiet old) => false;
}
