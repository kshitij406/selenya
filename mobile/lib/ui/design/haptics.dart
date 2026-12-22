import 'dart:async';

import 'package:flutter/services.dart';

/// Every vibration of the app, by what it means. Screens use these names and
/// never a platform haptic. The next stage puts tuned native effects behind
/// them. Until then each one is Flutter's closest built-in.
abstract final class Haptics {
  /// The bead crosses a day, or a slider moves one step.
  static void tick() => unawaited(HapticFeedback.selectionClick());

  /// The bead enters another phase or reaches the end.
  static void edge() => unawaited(HapticFeedback.lightImpact());

  /// A finger goes down on a main button.
  static void press() => unawaited(HapticFeedback.lightImpact());

  /// A flow or symptom level goes up to 1, 2 or 3.
  static void fill1() => unawaited(HapticFeedback.lightImpact());
  static void fill2() => unawaited(HapticFeedback.mediumImpact());
  static void fill3() => unawaited(HapticFeedback.heavyImpact());

  /// A level or a selection is removed.
  static void empty() => unawaited(HapticFeedback.selectionClick());

  /// The Log period button has finished filling.
  static void periodLogged() => unawaited(HapticFeedback.heavyImpact());

  /// A save has really succeeded.
  static void saved() => unawaited(HapticFeedback.successNotification());

  /// Before deleting something or stopping sharing.
  static void warning() => unawaited(HapticFeedback.warningNotification());
  static void wrongPin() => unawaited(HapticFeedback.errorNotification());
  static void opening() => unawaited(HapticFeedback.mediumImpact());
}
