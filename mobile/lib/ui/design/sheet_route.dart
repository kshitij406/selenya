import 'dart:math' as math;

import 'package:flutter/physics.dart';
import 'package:flutter/rendering.dart';
import 'package:material_ui/material_ui.dart';

import 'glyphs.dart';
import 'grow_route.dart';
import 'haptics.dart';
import 'tokens.dart';

/// A sheet that stands at two heights, as Log does. It grows out of the button
/// that opened it, follows the finger, and goes away with a flick down.
///
/// The value of its animation is its height, as a part of the screen.
class SheetRoute<T> extends PageRoute<T> {
  SheetRoute({required this.builder, this.full = false})
    : super(fullscreenDialog: true);
  final WidgetBuilder builder;

  /// Opens at its full height, such as for the safety questions.
  final bool full;

  final Rect? _from = TapSource.take();

  static const half = 0.62;

  /// The lowest height it stands at.
  double _low = 1;
  late double _stop;

  @override
  void install() {
    super.install();
    final context = navigator!.context;
    // A small phone or large text has no room for half a page.
    final fits =
        !full &&
        !Motion.reduced(context) &&
        !TypeScale.isLarge(context) &&
        MediaQuery.sizeOf(context).height >= 700;
    _stop = _low = fits ? half : 1;
  }

  /// The page below shows above it.
  @override
  bool get opaque => false;
  @override
  bool get barrierDismissible => true;
  @override
  Color? get barrierColor => const Color(0x661A1114);
  @override
  String? get barrierLabel => 'Back to the page below';
  @override
  bool get maintainState => true;
  @override
  Duration get transitionDuration => Motion.standard.settling;
  @override
  Duration get reverseTransitionDuration => Motion.standard.duration;

  @override
  Simulation? createSimulation({required bool forward}) =>
      _spring(forward ? _stop : 0, 0);

  SpringSimulation _spring(double to, double speed) => SpringSimulation(
    Motion.standard.description,
    controller!.value,
    to,
    speed,
    snapToEnd: true,
  );

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) => NotificationListener<UserScrollNotification>(
    onNotification: (scroll) {
      // Reading on makes room first.
      if (scroll.direction == ScrollDirection.reverse &&
          scroll.metrics.axis == Axis.vertical) {
        _moveTo(1);
      }
      return false;
    },
    child: _KeyboardWatch(onOpen: () => _moveTo(1), child: builder(context)),
  );

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => Motion.reduced(context)
      ? FadeTransition(opacity: animation, child: child)
      : AnimatedBuilder(
          animation: animation,
          builder: (context, child) => _Sheet(
            height: animation.value,
            low: _low,
            // From the button only when no finger moves it.
            from: _pulled || _settled ? null : _from,
            child: child!,
          ),
          child: child,
        );

  bool _held = false;

  /// Moved by a finger, and since then it slides instead of shrinking into its
  /// button.
  bool _pulled = false;

  /// Has arrived, and is not leaving by a button.
  bool get _settled => controller!.value >= _low && isActive;

  void _moveTo(double stop) {
    if (_held || !isCurrent || _stop == stop || _low == 1) return;
    _stop = stop;
    controller!.animateWith(_spring(stop, 0)).whenCompleteOrCancel(() {});
  }

  /// Gives the sheet that [context] is on its full height, so that something
  /// urgent has room. Does nothing on any other page.
  static void raise(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route is SheetRoute) route._moveTo(1);
  }

  void _toggleHeight() {
    if (_low == 1) return;
    _moveTo(_stop == 1 ? _low : 1);
  }

  void _pull(double part) {
    if (!isCurrent) return;
    if (!_held) {
      _held = _pulled = true;
      navigator!.didStartUserGesture();
    }
    controller!.value = (controller!.value - part).clamp(0.0, 1.0);
  }

  /// [speed] is in screens per second, down. Where the finger was heading
  /// decides between the heights.
  void _letGo(double speed, Future<void> Function() close, bool asks) {
    if (!_held) return;
    _held = false;
    final aim = controller!.value - speed * 0.2;
    final leaves = aim < _low * 0.6;
    if (leaves && !asks) {
      close();
      navigator?.didStopUserGesture();
      return;
    }
    _stop = !leaves && _low < 1 && aim > (1 + _low) / 2 ? 1 : _low;
    final context = navigator!.context;
    controller!.animateWith(_spring(_stop, -speed)).whenCompleteOrCancel(() {
      if (!_held) {
        _pulled = false;
        if (isCurrent && context.mounted) Haptics.soft(context);
      }
      navigator?.didStopUserGesture();
    });
    if (leaves) close();
  }
}

/// Typing needs the full height above the keyboard.
class _KeyboardWatch extends StatefulWidget {
  const _KeyboardWatch({required this.onOpen, required this.child});
  final VoidCallback onOpen;
  final Widget child;
  @override
  State<_KeyboardWatch> createState() => _KeyboardWatchState();
}

class _KeyboardWatchState extends State<_KeyboardWatch> {
  bool _open = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final open = MediaQuery.viewInsetsOf(context).bottom > 0;
    if (open && !_open) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) widget.onOpen();
      });
    }
    _open = open;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

class _Sheet extends StatelessWidget {
  const _Sheet({
    required this.height,
    required this.low,
    required this.from,
    required this.child,
  });
  final double height;
  final double low;

  /// The button it grows out of. Null while it slides or stands.
  final Rect? from;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final media = MediaQuery.of(context);
    final p = Palette.of(context);
    // Below its lowest height it slides and keeps its layout.
    final shown = math.max(height, low);
    final below = (shown - height) * media.size.height;
    final risen = low == 1 ? 1.0 : (shown - low) / (1 - low);
    final sheet = Rect.fromLTWH(
      0,
      media.size.height * (1 - shown),
      media.size.width,
      media.size.height * shown,
    );
    final t = from == null ? 1.0 : (height / low).clamp(0.0, 1.0);
    final box = from == null
        ? sheet.translate(0, below)
        : Rect.lerp(from, sheet, t)!;
    final top = low == 1 && from == null
        ? Corner.card * (1 - height)
        : Corner.card * (1 - risen);
    final radius = from == null
        ? BorderRadius.vertical(top: Radius.circular(top))
        : BorderRadius.lerp(
            BorderRadius.circular(from!.height / 2),
            BorderRadius.vertical(top: Radius.circular(top)),
            t,
          )!;
    // The same widgets all the way, or the page would lose what was typed.
    return Stack(
      children: [
        Positioned.fromRect(
          rect: box,
          child: ClipRRect(
            borderRadius: radius,
            child: Stack(
              fit: StackFit.expand,
              children: [
                ColoredBox(
                  color: Color.lerp(
                    p.period.fill,
                    p.page,
                    from == null ? 1 : t,
                  )!,
                ),
                OverflowBox(
                  alignment: Alignment.topLeft,
                  minWidth: sheet.width,
                  maxWidth: sheet.width,
                  minHeight: sheet.height,
                  maxHeight: sheet.height,
                  // Each part is uncovered where it will stay.
                  child: Transform.translate(
                    offset: Offset(-box.left, 0),
                    child: Opacity(
                      opacity: from == null
                          ? 1
                          : const Interval(0.35, 0.85).transform(t),
                      child: MediaQuery(
                        data: media.copyWith(
                          padding: media.padding.copyWith(
                            top: media.padding.top * risen,
                          ),
                        ),
                        child: child,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (from case final from? when t < 1)
          _PlusToClose(
            from: from.center,
            to: Offset(
              Space.side + Space.smallButton / 2,
              sheet.top +
                  Space.s16 +
                  media.padding.top * risen +
                  Space.smallButton / 2,
            ),
            t: t,
          ),
      ],
    );
  }
}

/// The plus of the button turns into the close button of the sheet.
class _PlusToClose extends StatelessWidget {
  const _PlusToClose({required this.from, required this.to, required this.t});
  final Offset from;
  final Offset to;
  final double t;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final at = Offset.lerp(from, to, t)!;
    const size = 28.0;
    return Positioned(
      left: at.dx - size / 2,
      top: at.dy - size / 2,
      child: IgnorePointer(
        child: ExcludeSemantics(
          child: Opacity(
            opacity: 1 - const Interval(0.7, 1).transform(t),
            child: Transform.rotate(
              angle: math.pi / 4 * t,
              child: GlyphIcon(
                Glyphs.plus,
                size: size,
                color: Color.lerp(p.period.onFill, p.ink, t)!,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Lets a finger move the [SheetRoute] that [child] is on by it. A tap beside
/// the buttons changes the height too. Any other page stays as it is.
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

  /// The room the small bar takes from the space above the header.
  static double barHeight(BuildContext context) {
    final route = ModalRoute.of(context);
    return route is SheetRoute && route._low < 1 ? Space.s12 : 0;
  }

  @override
  Widget build(BuildContext context) {
    final route = ModalRoute.of(context);
    if (route is! SheetRoute || Motion.reduced(context)) return child;
    double height() => MediaQuery.sizeOf(context).height;
    final bar = barHeight(context);
    return GestureDetector(
      behavior: HitTestBehavior.translucent,
      excludeFromSemantics: true,
      onTap: bar == 0 ? null : route._toggleHeight,
      onVerticalDragUpdate: (details) =>
          route._pull(details.primaryDelta! / height()),
      onVerticalDragEnd: (details) => route._letGo(
        (details.primaryVelocity ?? 0) / height(),
        onClose,
        asks,
      ),
      onVerticalDragCancel: () => route._letGo(0, () async {}, true),
      child: bar == 0
          ? child
          : Column(
              children: [
                Semantics(
                  button: true,
                  label: 'Change the height of this page',
                  onTap: route._toggleHeight,
                  child: SizedBox(
                    width: Space.s48,
                    height: bar,
                    child: Align(
                      alignment: Alignment.topCenter,
                      child: Container(
                        width: Space.s32,
                        height: Space.s4,
                        decoration: BoxDecoration(
                          color: Palette.of(context).idle,
                          borderRadius: BorderRadius.circular(Corner.round),
                        ),
                      ),
                    ),
                  ),
                ),
                child,
              ],
            ),
    );
  }
}
