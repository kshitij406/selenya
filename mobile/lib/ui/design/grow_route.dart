// Pages that grow out of the card or button that opened them, and go back into
// it. The back gestures of both systems stay as they are.
import 'package:clock/clock.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Where the last tap was, so that what it opens can come from there.
abstract final class TapSource {
  static RenderBox? _box;
  static DateTime? _at;

  static void remember(BuildContext context) {
    final box = context.findRenderObject();
    _box = box is RenderBox ? box : null;
    _at = clock.now();
  }

  /// Null when what opens now has nothing to do with a tap.
  static Rect? take() {
    final box = _box, at = _at;
    _box = _at = null;
    if (box == null || at == null || !box.attached || !box.hasSize) return null;
    if (clock.now().difference(at).inMilliseconds.abs() > 300) return null;
    final rect = box.localToGlobal(Offset.zero) & box.size;
    return rect.isEmpty || !rect.isFinite ? null : rect;
  }
}

mixin Grows<T> on MaterialRouteTransitionMixin<T> {
  final Rect? from = TapSource.take();
  CurvedAnimation? _curved;

  @override
  Duration get transitionDuration =>
      from == null ? super.transitionDuration : Motion.standard.settling;
  @override
  Duration get reverseTransitionDuration =>
      from == null ? super.reverseTransitionDuration : Motion.standard.duration;

  /// The page below stays where it is while another grows over it.
  @override
  bool canTransitionTo(TransitionRoute<dynamic> nextRoute) =>
      !(nextRoute is Grows && nextRoute.from != null) &&
      super.canTransitionTo(nextRoute);

  @override
  void dispose() {
    _curved?.dispose();
    super.dispose();
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // The system's own movement follows a finger that goes back.
    final pulled = popGestureInProgress;
    final from = this.from;
    final reduced = Motion.reduced(context);
    if (from == null && !reduced) {
      return super.buildTransitions(
        context,
        animation,
        secondaryAnimation,
        child,
      );
    }
    final page = super.buildTransitions(
      context,
      pulled ? animation : kAlwaysCompleteAnimation,
      secondaryAnimation,
      child,
    );
    if (reduced) {
      return FadeTransition(
        opacity: pulled ? kAlwaysCompleteAnimation : animation,
        child: page,
      );
    }
    final curve = Motion.standard.curve;
    return _Growing(
      progress: pulled
          ? kAlwaysCompleteAnimation
          : _curved ??= CurvedAnimation(
              parent: animation,
              curve: curve,
              reverseCurve: curve.flipped,
            ),
      from: from!,
      child: page,
    );
  }
}

class GrowRoute<T> extends MaterialPageRoute<T> with Grows<T> {
  GrowRoute({required super.builder});
}

/// The same for a page of the router.
class GrowPage extends Page<void> {
  const GrowPage({super.key, super.name, super.arguments, required this.child});
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _GrowPageRoute(this);
}

class _GrowPageRoute extends PageRoute<void>
    with MaterialRouteTransitionMixin<void>, Grows<void> {
  _GrowPageRoute(GrowPage page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as GrowPage).child;
  @override
  bool get maintainState => true;
}

class _Growing extends StatelessWidget {
  const _Growing({
    required this.progress,
    required this.from,
    required this.child,
  });
  final Animation<double> progress;
  final Rect from;
  final Widget child;

  static const _fade = Interval(0.05, 0.45);

  @override
  Widget build(BuildContext context) {
    final color = Palette.of(context).card;
    return LayoutBuilder(
      builder: (context, constraints) {
        final whole = Offset.zero & constraints.biggest;
        return AnimatedBuilder(
          animation: progress,
          builder: (context, child) {
            final t = progress.value.clamp(0.0, 1.0);
            final rect = Rect.lerp(from, whole, t)!;
            final shape = BorderRadius.circular(
              (from.shortestSide / 2).clamp(0.0, Corner.card) * (1 - t),
            );
            // The same widgets all the way, or the page would lose its state.
            return ClipRRect(
              clipper: _At(rect, shape),
              clipBehavior: t == 1 ? Clip.none : Clip.antiAlias,
              child: ColoredBox(
                color: color.withValues(
                  alpha: t == 1 ? 0 : (t / 0.15).clamp(0.0, 1.0),
                ),
                child: Transform(
                  transform: Matrix4.identity()
                    ..translateByDouble(rect.left, rect.top, 0, 1)
                    ..scaleByDouble(
                      rect.width / whole.width,
                      rect.width / whole.width,
                      1,
                      1,
                    ),
                  child: Opacity(opacity: _fade.transform(t), child: child),
                ),
              ),
            );
          },
          child: child,
        );
      },
    );
  }
}

class _At extends CustomClipper<RRect> {
  const _At(this.rect, this.shape);
  final Rect rect;
  final BorderRadius shape;

  @override
  RRect getClip(Size size) => shape.toRRect(rect);
  @override
  bool shouldReclip(_At old) => old.rect != rect || old.shape != shape;
}
