import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// A page that comes up from below, as Log does from its round button, and can
/// be pulled down again.
class SheetRoute<T> extends PageRoute<T> {
  SheetRoute({required this.builder}) : super(fullscreenDialog: true);
  final WidgetBuilder builder;

  @override
  Color? get barrierColor => null;
  @override
  String? get barrierLabel => null;
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => const Duration(milliseconds: 340);
  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    if (Motion.reduced(context)) {
      return FadeTransition(opacity: animation, child: child);
    }
    return SlideTransition(
      position: animation.drive(
        Tween(begin: const Offset(0, 1), end: Offset.zero).chain(
          // Under the finger it moves as far as the finger does.
          CurveTween(curve: _pulled ? Curves.linear : Motion.easeOut),
        ),
      ),
      child: child,
    );
  }

  bool _held = false;

  /// Pulled away from its place, and not back yet.
  bool _pulled = false;

  void _pull(double part) {
    if (!isCurrent) return;
    if (!_held) {
      _held = _pulled = true;
      navigator!.didStartUserGesture();
    }
    controller!.value = (controller!.value - part).clamp(0.0, 1.0);
  }

  /// [speed] is in pages per second, down.
  void _letGo(double speed, Future<void> Function() close, bool asks) {
    if (!_held) return;
    _held = false;
    final leaves = speed > 0.9 || (speed > -0.5 && controller!.value < 0.7);
    if (leaves && !asks) {
      close();
      navigator?.didStopUserGesture();
      return;
    }
    _back(speed).whenCompleteOrCancel(() {
      if (!_held && controller?.value == 1) _pulled = false;
      navigator?.didStopUserGesture();
    });
    if (leaves) close();
  }

  TickerFuture _back(double speed) => controller!.animateWith(
    SpringSimulation(
      Motion.snap,
      controller!.value,
      1,
      -speed,
      snapToEnd: true,
    ),
  );
}

/// Lets a finger pull the [SheetRoute] that [child] is on down by it. Any other
/// page stays as it is.
class SheetHandle extends StatelessWidget {
  const SheetHandle({
    super.key,
    required this.onClose,
    required this.asks,
    required this.child,
  });

  /// Closes the page, or asks first and stays.
  final Future<void> Function() onClose;

  /// Whether [onClose] asks. The page then goes back up first.
  final bool asks;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route is! SheetRoute || Motion.reduced(context)) return child;
    double height() => MediaQuery.sizeOf(context).height;
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onVerticalDragUpdate: (details) =>
          route._pull(details.primaryDelta! / height()),
      onVerticalDragEnd: (details) => route._letGo(
        (details.primaryVelocity ?? 0) / height(),
        onClose,
        asks,
      ),
      onVerticalDragCancel: () => route._letGo(0, () async {}, true),
      child: child,
    );
  }
}
