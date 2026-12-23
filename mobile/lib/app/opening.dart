// When the opening plays, and what follows it. Nothing about the user may be
// drawn before the app is unlocked, so with a lock the ring waits behind it.
import 'dart:ui';

import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../domain/setting_keys.dart';
import '../ui/design/haptics.dart';
import '../ui/design/opening.dart';
import '../ui/screens/summary.dart';
import 'providers.dart';

enum OpeningPhase {
  /// The logo comes together, over everything.
  playing,

  /// It gives way to the page behind it, or to the lock.
  leaving,

  /// It has played, and the lock is up.
  waiting,
  done,
}

typedef OpeningState = ({
  OpeningPhase phase,

  /// How it leaves.
  OpeningExit? exit,

  /// Leaves the lock, whose logo was at [from].
  bool afterLock,
  Rect? from,
});

/// Off in tests that are about something else.
final openingOnProvider = Provider<bool>((_) => true);

class OpeningFlow extends Notifier<OpeningState> {
  static const _away = Duration(minutes: 30);
  bool _plain = false;
  DateTime? _left;

  static OpeningState _at(
    OpeningPhase phase, {
    OpeningExit? exit,
    bool afterLock = false,
    Rect? from,
  }) => (phase: phase, exit: exit, afterLock: afterLock, from: from);

  @override
  OpeningState build() {
    ref.listen(sessionProvider.select((session) => session.locked), (
      _,
      locked,
    ) {
      locked ? _locked() : _unlocked();
    });
    final plays = ref.watch(openingOnProvider);
    OpeningPlace.markHidden.value = plays;
    return _at(plays ? OpeningPhase.playing : OpeningPhase.done);
  }

  void _go(OpeningState next) {
    state = next;
    OpeningPlace.markHidden.value =
        next.phase == OpeningPhase.playing ||
        next.phase == OpeningPhase.leaving && next.exit == OpeningExit.mark;
  }

  void _locked() {
    if (state.phase == OpeningPhase.leaving) _go(_at(OpeningPhase.waiting));
  }

  void _unlocked() {
    if (state.phase == OpeningPhase.playing) return;
    _left = null;
    // Only the first time does the ring open. Later the page just fades in.
    final opens = state.phase != OpeningPhase.done && !_plain;
    final from = opens ? OpeningPlace.find(ring: false) : null;
    _go(
      _at(
        OpeningPhase.leaving,
        exit: from == null ? OpeningExit.fade : OpeningExit.ring,
        afterLock: true,
        from: from,
      ),
    );
  }

  /// Leaves the opening out: a notification or the widget was tapped, or the
  /// data has just been moved, which took long enough.
  void skip() {
    if (state.phase != OpeningPhase.playing) return;
    _plain = true;
    _go(_at(OpeningPhase.leaving, exit: OpeningExit.fade));
  }

  /// Plays it again, for the Feel lab.
  void replay() {
    _plain = false;
    _go(_at(OpeningPhase.playing));
  }

  /// [plain]: the page fades in instead of coming together.
  void played({required bool plain}) {
    if (state.phase != OpeningPhase.playing) return;
    _plain = plain;
    final session = ref.read(sessionProvider);
    _go(
      _at(
        OpeningPhase.leaving,
        exit: plain
            ? OpeningExit.fade
            : session.locked || !session.onboarded
            ? OpeningExit.mark
            : OpeningExit.ring,
      ),
    );
  }

  /// Nothing of the opening is left on the screen.
  void gone() {
    if (state.phase != OpeningPhase.leaving) return;
    if (state.exit == OpeningExit.ring) Haptics.tick();
    _go(
      _at(
        ref.read(sessionProvider).locked
            ? OpeningPhase.waiting
            : OpeningPhase.done,
      ),
    );
  }

  void left() => _left ??= ref.read(clockProvider)();

  /// Back from the background: a quick fade after a long time, and otherwise
  /// nothing, because the phone shows the page already.
  void cameBack() {
    final left = _left;
    _left = null;
    if (left == null ||
        state.phase != OpeningPhase.done ||
        ref.read(sessionProvider).locked) {
      return;
    }
    if (ref.read(clockProvider)().difference(left) < _away) return;
    _go(_at(OpeningPhase.leaving, exit: OpeningExit.fade, afterLock: true));
  }

  /// Everyone gets the whole opening, with an empty app and in setup too.
  /// Reduced motion is seen to by the widget itself.
  OpeningStyle style() {
    if (!ref.read(sessionProvider).onboarded) return OpeningStyle.full;
    if (ref.read(summaryProvider)?.plain ?? false) return OpeningStyle.plain;
    final settings = ref.read(settingsProvider).value ?? const {};
    return settings[SK.goal] == 'pregnancy'
        ? OpeningStyle.soft
        : OpeningStyle.full;
  }
}

final openingProvider = NotifierProvider<OpeningFlow, OpeningState>(
  OpeningFlow.new,
);
