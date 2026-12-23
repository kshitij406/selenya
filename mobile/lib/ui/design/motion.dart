// Small movements that several screens share. With reduced motion they show
// their end at once.
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// One small bounce when [on] turns true, and a shrink back when it ends.
class Bounce extends StatefulWidget {
  const Bounce({super.key, required this.on, required this.child});
  final bool on;
  final Widget child;

  @override
  State<Bounce> createState() => _BounceState();
}

class _BounceState extends State<Bounce> with SingleTickerProviderStateMixin {
  late final _scale = AnimationController.unbounded(vsync: this, value: 1);

  @override
  void didUpdateWidget(Bounce old) {
    super.didUpdateWidget(old);
    if (old.on == widget.on || Motion.reduced(context)) return;
    // A push outwards or inwards that the spring takes back.
    _scale.animateWith(
      SpringSimulation(
        Motion.quick.description,
        _scale.value,
        1,
        widget.on ? 5 : -2.5,
        snapToEnd: true,
      ),
    );
  }

  @override
  void dispose() {
    _scale.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      ScaleTransition(scale: _scale, child: widget.child);
}

/// Fades its new content in when [index] changes, as between tabs.
class FadeOnChange extends StatefulWidget {
  const FadeOnChange({super.key, required this.index, required this.child});
  final int index;
  final Widget child;

  @override
  State<FadeOnChange> createState() => _FadeOnChangeState();
}

class _FadeOnChangeState extends State<FadeOnChange>
    with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(
    vsync: this,
    duration: Motion.fade,
    // A fade stays with reduced motion.
    animationBehavior: AnimationBehavior.preserve,
    value: 1,
  );

  @override
  void didUpdateWidget(FadeOnChange old) {
    super.didUpdateWidget(old);
    if (old.index != widget.index) _fade.forward(from: 0.2);
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _fade, child: widget.child);
}

/// Bars that grow from the bottom one after the other, the first time [id] is
/// seen since the app started and never again.
class GrowOnce extends StatefulWidget {
  const GrowOnce({super.key, required this.id, required this.builder});
  final String id;

  /// Gets how far each bar is, by its place from the left.
  final Widget Function(BuildContext context, double Function(int) grown)
  builder;

  static final _seen = <String>{};
  @visibleForTesting
  static void forget() => _seen.clear();

  @override
  State<GrowOnce> createState() => _GrowOnceState();
}

class _GrowOnceState extends State<GrowOnce>
    with SingleTickerProviderStateMixin {
  static const _length = 450;
  late final _time = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: _length),
    value: 1,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    // A tab is built before it is first shown.
    if (!TickerMode.valuesOf(context).enabled) return;
    if (GrowOnce._seen.add(widget.id) && !Motion.reduced(context)) {
      _time.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _time,
    builder: (context, _) => widget.builder(context, (index) {
      final start = index.clamp(0, 6) * 30;
      return Motion.easeOut.transform(
        ((_time.value * _length - start) / (_length - 180)).clamp(0.0, 1.0),
      );
    }),
  );
}

/// Fills a day's petal from the bottom when a period is added to it, and
/// drains it when that is taken away. [builder] draws the petal either way.
class FillFromBottom extends StatefulWidget {
  const FillFromBottom({
    super.key,
    required this.filled,
    required this.builder,
  });
  final bool filled;
  final Widget Function(BuildContext context, {required bool filled}) builder;

  @override
  State<FillFromBottom> createState() => _FillFromBottomState();
}

class _FillFromBottomState extends State<FillFromBottom>
    with SingleTickerProviderStateMixin {
  AnimationController? _level;

  @override
  void didUpdateWidget(FillFromBottom old) {
    super.didUpdateWidget(old);
    if (old.filled == widget.filled || Motion.reduced(context)) return;
    final level = _level ??= AnimationController(
      vsync: this,
      duration: Motion.standard.settling,
      value: old.filled ? 1 : 0,
    )..addStatusListener((_) => setState(() {}));
    widget.filled ? level.forward() : level.reverse();
  }

  @override
  void dispose() {
    _level?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final level = _level;
    if (level == null || !level.isAnimating) {
      return widget.builder(context, filled: widget.filled);
    }
    return Stack(
      alignment: Alignment.center,
      children: [
        ExcludeSemantics(child: widget.builder(context, filled: false)),
        ClipRect(
          clipper: _Bottom(level.drive(CurveTween(curve: Motion.easeOut))),
          child: widget.builder(context, filled: true),
        ),
      ],
    );
  }
}

class _Bottom extends CustomClipper<Rect> {
  _Bottom(this.level) : super(reclip: level);
  final Animation<double> level;

  // Room at the sides and below for the line round a chosen day.
  @override
  Rect getClip(Size size) => Rect.fromLTRB(
    -4,
    size.height * (1 - level.value) - (level.value == 1 ? 4 : 0),
    size.width + 4,
    size.height + 4,
  );

  @override
  bool shouldReclip(_Bottom old) => old.level != level;
}

/// Swaps with a short fade when [id] changes. Other changes, such as a number
/// during a drag, show at once.
class CrossFade extends StatelessWidget {
  const CrossFade({super.key, required this.id, required this.child});
  final String id;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.fade,
    // Screen readers get only the new words.
    transitionBuilder: (child, animation) => ExcludeSemantics(
      excluding: animation.status == AnimationStatus.reverse,
      child: FadeTransition(opacity: animation, child: child),
    ),
    child: KeyedSubtree(key: ValueKey(id), child: child),
  );
}

/// Closes up when [open] turns false and opens again when it turns true.
class Closing extends StatefulWidget {
  const Closing({
    super.key,
    required this.open,
    required this.child,
    this.onClosed,
  });
  final bool open;
  final VoidCallback? onClosed;
  final Widget child;

  @override
  State<Closing> createState() => _ClosingState();
}

class _ClosingState extends State<Closing> with SingleTickerProviderStateMixin {
  late final _size =
      AnimationController(vsync: this, value: widget.open ? 1 : 0)
        ..addStatusListener((status) {
          if (status.isDismissed) widget.onClosed?.call();
        });

  @override
  void didUpdateWidget(Closing old) {
    super.didUpdateWidget(old);
    if (old.open == widget.open) return;
    final duration = Motion.time(context, Motion.quick);
    widget.open
        ? _size.animateTo(1, duration: duration, curve: Motion.easeOut)
        : _size.animateBack(0, duration: duration, curve: Motion.easeOut);
  }

  @override
  void dispose() {
    _size.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => SizeTransition(
    sizeFactor: _size,
    alignment: Alignment.topCenter,
    child: FadeTransition(
      opacity: _size,
      child: ExcludeSemantics(excluding: !widget.open, child: widget.child),
    ),
  );
}
