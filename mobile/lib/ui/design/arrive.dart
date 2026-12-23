import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Rises into place and fades in. The parts of a page follow each other, and
/// all are there after [Motion.entry].
class Arrive extends StatelessWidget {
  const Arrive({
    super.key,
    required this.entrance,
    required this.index,
    required this.child,
  });

  /// Runs for [Motion.entry]. Null leaves [child] as it is.
  final Animation<double>? entrance;
  final int index;
  final Widget child;

  static Animatable<double> _part(int index, Curve curve) {
    final whole = Motion.entry.inMilliseconds;
    // What is further down is not on screen yet, so it need not wait.
    final start = index.clamp(0, 4) * Motion.apart.inMilliseconds;
    final length = whole - 4 * Motion.apart.inMilliseconds;
    return CurveTween(
      curve: Interval(start / whole, (start + length) / whole, curve: curve),
    );
  }

  static Animatable<double> fade(int index) => _part(index, Curves.easeOut);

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
            Motion.rise * (1 - _part(index, Motion.easeOut).evaluate(entrance)),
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

/// The parts of a tab come in one after the other the first time it is opened
/// since the app started, and never again.
class ArriveOnce extends StatefulWidget {
  const ArriveOnce({super.key, required this.id, required this.builder});

  /// Null leaves the page as it is.
  final String? id;
  final Widget Function(Animation<double>? entrance) builder;

  static final _seen = <String>{};
  @visibleForTesting
  static void forget() => _seen.clear();

  @override
  State<ArriveOnce> createState() => _ArriveOnceState();
}

class _ArriveOnceState extends State<ArriveOnce>
    with SingleTickerProviderStateMixin {
  late final _entrance = AnimationController(
    vsync: this,
    duration: Motion.entry,
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final id = widget.id;
    // A tab is built before it is first shown.
    if (id == null || !TickerMode.valuesOf(context).enabled) return;
    if (ArriveOnce._seen.add(id) && !Motion.reduced(context)) {
      _entrance.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      widget.builder(widget.id == null ? null : _entrance);
}
