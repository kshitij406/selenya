// When the opening plays, and what follows it. Nothing about the user may be
// drawn before the app is unlocked, so with a lock the ring waits behind it.
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/setting_keys.dart';
import '../ui/design/opening.dart';
import '../ui/screens/summary.dart';
import 'providers.dart';

enum OpeningPhase {
  /// The groove, the petals and the bead, over everything.
  playing,

  /// It has played, and the lock is up.
  waiting,

  /// Summary takes over: its days replace the petals.
  entering,

  /// The page fades in, after an opening without movement.
  fading,
  done,
}

/// Off in tests that are about something else.
final openingOnProvider = Provider<bool>((_) => true);

class OpeningFlow extends Notifier<({OpeningPhase phase, int settles})> {
  static const _away = Duration(minutes: 30);
  bool _plain = false;
  DateTime? _left;

  @override
  ({OpeningPhase phase, int settles}) build() {
    ref.listen(sessionProvider.select((session) => session.locked), (
      _,
      locked,
    ) {
      if (!locked) _unlocked();
    });
    return (
      phase: ref.watch(openingOnProvider)
          ? OpeningPhase.playing
          : OpeningPhase.done,
      settles: 0,
    );
  }

  void _go(OpeningPhase phase) =>
      state = (phase: phase, settles: state.settles);

  void _settle() => state = (phase: state.phase, settles: state.settles + 1);

  void _unlocked() {
    if (state.phase == OpeningPhase.waiting) {
      _go(_plain ? OpeningPhase.fading : OpeningPhase.entering);
    } else if (state.phase == OpeningPhase.done) {
      _left = null;
      _settle();
    }
  }

  /// Leaves the opening out: a notification or the widget was tapped, or the
  /// data has just been moved, which took long enough.
  void skip() {
    if (state.phase == OpeningPhase.playing) _go(OpeningPhase.done);
  }

  /// [plain]: the page fades in instead of coming together.
  void played({required bool plain}) {
    if (state.phase != OpeningPhase.playing) return;
    _plain = plain;
    _go(
      ref.read(sessionProvider).locked
          ? OpeningPhase.waiting
          : _plain
          ? OpeningPhase.fading
          : OpeningPhase.entering,
    );
  }

  void finished() => _go(OpeningPhase.done);

  void left() => _left ??= ref.read(clockProvider)();

  /// Back from the background. With a lock the bead settles after unlocking.
  void cameBack() {
    final left = _left;
    _left = null;
    if (left == null ||
        state.phase != OpeningPhase.done ||
        ref.read(sessionProvider).locked) {
      return;
    }
    if (ref.read(clockProvider)().difference(left) >= _away) _settle();
  }

  /// Calm in a pregnancy, while estimates are paused, in setup, and for whoever
  /// has asked for less motion (the widget itself sees to that).
  OpeningStyle style() {
    if (!ref.read(sessionProvider).onboarded) return OpeningStyle.plain;
    final settings = ref.read(settingsProvider).value ?? const {};
    if (settings[SK.goal] == 'pregnancy') return OpeningStyle.plain;
    final summary = ref.read(summaryProvider);
    return summary == null ||
            summary.plain ||
            summary.model.diagnostics.stale ||
            !summary.model.context.periodForecast
        ? OpeningStyle.plain
        : OpeningStyle.full;
  }
}

final openingProvider =
    NotifierProvider<OpeningFlow, ({OpeningPhase phase, int settles})>(
      OpeningFlow.new,
    );
