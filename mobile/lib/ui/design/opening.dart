// The opening: petals grow round an empty groove and the bead drops on top. It
// shows nothing about the user, because it may play before the app is unlocked.
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:material_ui/material_ui.dart';

import 'card.dart';
import 'cycle_ring.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'petal.dart';
import 'tokens.dart';
import 'week_strip.dart';

enum OpeningStyle {
  /// Petals, bead and haptics.
  full,

  /// A short fade: with reduced motion, in a pregnancy, after a loss and while
  /// tracking is paused. Nothing vibrates.
  plain,
}

/// Lies where the ring of Summary will be, so the app can take over in place.
class Opening extends StatefulWidget {
  const Opening({super.key, required this.style, required this.onDone});

  /// Null while the data is still loading: what plays depends on it. The empty
  /// groove waits, and breathes slowly if it takes long.
  final OpeningStyle? style;

  /// Gets whether a tap cut it short.
  final ValueChanged<bool> onDone;

  static const length = Duration(milliseconds: 1020);

  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> with TickerProviderStateMixin {
  late final _time = AnimationController(vsync: this, duration: Opening.length);
  late final _wait = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1600),
  );

  /// The launch screen has only the page's colour, so everything comes out of
  /// that.
  late final _appear = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 140),
    animationBehavior: AnimationBehavior.preserve,
  );

  /// Tapped before the data was there: then nothing plays at all.
  bool _skipped = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _time.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finish();
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _appear.forward();
      _next();
    });
  }

  @override
  void didUpdateWidget(Opening old) {
    super.didUpdateWidget(old);
    if (old.style != widget.style) _next();
  }

  void _next() {
    if (!mounted || _done) return;
    switch (widget.style) {
      case null:
        Haptics.prepare();
        if (!Motion.reduced(context)) _wait.repeat();
      case _ when _skipped:
        _finish();
      case OpeningStyle.full when !Motion.reduced(context):
        _wait.stop();
        Haptics.opening();
        _time.forward();
      case OpeningStyle.full || OpeningStyle.plain:
        _finish();
    }
  }

  void _skip() {
    if (_time.isAnimating) Haptics.stop();
    _skipped = true;
    if (widget.style != null) _finish();
  }

  void _finish() {
    if (_done) return;
    _done = true;
    _wait.stop();
    // Not during a build.
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDone(_skipped);
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _appear.dispose();
    _time.dispose();
    _wait.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: 'Loading Selenya',
    child: GestureDetector(
      behavior: HitTestBehavior.opaque,
      excludeFromSemantics: true,
      onTap: _skip,
      child: ExcludeSemantics(
        child: AbsorbPointer(
          child: Material(
            color: Palette.of(context).page,
            child: FadeTransition(
              opacity: _appear,
              child: DesignPage(
                children: [
                  // The same parts as on Summary, unseen, so that the ring gets
                  // its place whatever the text size.
                  const _Unseen(PageHeader(above: ' ', title: ' ')),
                  DesignCard(
                    title: ' ',
                    glyph: Glyphs.flow,
                    reveal: const AlwaysStoppedAnimation(0),
                    child: Column(
                      children: [
                        _Unseen(
                          WeekStrip(
                            selected: '2026-01-01',
                            markOf: (_) => const DayMark.ordinary(),
                            canSelect: (_) => false,
                            onSelected: (_) {},
                          ),
                        ),
                        const SizedBox(height: Space.s8),
                        LayoutBuilder(
                          builder: (context, constraints) => RepaintBoundary(
                            child: CustomPaint(
                              size: Size.square(
                                math.min(
                                  constraints.maxWidth,
                                  CycleRing.widest,
                                ),
                              ),
                              painter: OpeningPainter(
                                time: _time,
                                wait: _wait,
                                palette: Palette.of(context),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _Unseen extends StatelessWidget {
  const _Unseen(this.child);
  final Widget child;
  @override
  Widget build(BuildContext context) =>
      Visibility.maintain(visible: false, child: child);
}

/// One frame of the opening. The times are in milliseconds.
@visibleForTesting
class OpeningPainter extends CustomPainter {
  OpeningPainter({
    required this.time,
    required this.wait,
    required this.palette,
  }) : super(repaint: Listenable.merge([time, wait]));
  final Animation<double> time;
  final Animation<double> wait;
  final Palette palette;

  static const petals = 32;
  static const _apart = 18.0;
  static const _grow = 360.0;
  static const _bead = 660.0;
  static const _drop = 340.0;
  static const _ease = Cubic(0.3, 0.7, 0.3, 1);

  /// A value that goes through [frames], each a moment from 0 to 1 and a value.
  static double _through(double t, List<(double, double)> frames) {
    for (var i = 1; i < frames.length; i++) {
      final (from, start) = frames[i - 1];
      final (to, end) = frames[i];
      if (t <= to) {
        return start +
            (end - start) * _ease.transform((t - from) / (to - from));
      }
    }
    return frames.last.$2;
  }

  @override
  void paint(Canvas canvas, Size size) {
    final ms = time.value * Opening.length.inMilliseconds;
    // The groove comes out of the launch screen's plain colour.
    final breath = 0.5 - 0.5 * math.cos(wait.value * 2 * math.pi);
    canvas
      ..translate(size.width / 2, size.height / 2)
      ..scale(size.width / RingSize.size);
    paintGroove(canvas, Color.lerp(palette.inset, palette.idle, breath * 0.3)!);

    canvas.save();
    for (var i = 0; i < petals; i++) {
      final t = ((ms - i * _apart) / _grow).clamp(0.0, 1.0);
      if (t > 0) {
        canvas
          ..save()
          ..translate(0, -RingSize.petalInner)
          ..scale(
            _through(t, const [(0, 0.6), (0.6, 1), (1, 1)]),
            _through(t, const [(0, 0.12), (0.6, 1.14), (1, 1)]),
          );
        canvas
          ..drawRRect(
            openingPetal(petals).shift(const Offset(0, RingSize.petalInner)),
            Paint()
              ..color = palette.period.fill.withValues(
                alpha: _through(t, const [(0, 0), (0.6, 1), (1, 1)]),
              ),
          )
          ..restore();
      }
      canvas.rotate(2 * math.pi / petals);
    }
    canvas.restore();

    final t = ((ms - _bead) / _drop).clamp(0.0, 1.0);
    if (t == 0) return;
    paintBead(
      canvas,
      const Offset(0, -RingSize.middle),
      palette,
      palette.period.fill,
      scale: _through(t, const [(0, 1.9), (0.55, 0.86), (0.78, 1.07), (1, 1)]),
      opacity: _through(t, const [(0, 0), (0.55, 1), (1, 1)]),
    );
  }

  @override
  bool shouldRepaint(OpeningPainter old) => old.palette != palette;
}
