import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Rises 22 px into place and fades in, after the opening. The parts of a page
/// follow each other, 45 ms apart.
class Arrive extends StatelessWidget {
  const Arrive({
    super.key,
    required this.entrance,
    required this.index,
    required this.child,
  });

  /// Runs for [_length]. Null leaves [child] as it is.
  final Animation<double>? entrance;
  final int index;
  final Widget child;

  static const _length = 780.0;

  static Animatable<double> _part(int index, double length, Curve curve) {
    // What is further down is not on screen yet, so it need not wait.
    final start = index.clamp(0, 8) * 45.0;
    return CurveTween(
      curve: Interval(
        start / _length,
        (start + length) / _length,
        curve: curve,
      ),
    );
  }

  static Animatable<double> fade(int index) =>
      _part(index, 280, Curves.easeOut);

  /// Wraps each part of a page, except those from [itself].
  static List<Widget> each(Animation<double> entrance, List<Widget> children) =>
      [
        for (final (index, child) in children.indexed)
          child is _Itself
              ? child
              : Arrive(entrance: entrance, index: index, child: child),
      ];

  /// A part that sees to its own arrival.
  static Widget itself(Widget child) => _Itself(child);

  @override
  Widget build(BuildContext context) {
    final entrance = this.entrance;
    if (entrance == null) return child;
    return FadeTransition(
      opacity: entrance.drive(fade(index)),
      child: AnimatedBuilder(
        animation: entrance,
        builder: (context, child) => Transform.translate(
          offset: Offset(
            0,
            22 * (1 - _part(index, 420, Motion.easeOut).evaluate(entrance)),
          ),
          child: child,
        ),
        child: child,
      ),
    );
  }
}

class _Itself extends StatelessWidget {
  const _Itself(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) => child;
}
