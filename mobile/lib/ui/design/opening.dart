// The opening of a cold start: the drop falls, the moon draws itself round it,
// the logo pops, and then it becomes the ring of Summary or the logo of the
// lock. It shows nothing about the user, because it plays before unlocking.
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'cycle_ring.dart' show RingSize;
import 'haptics.dart';
import 'mark.dart';
import 'tokens.dart';

enum OpeningStyle {
  full,

  /// In a pregnancy: the drop fades in instead of falling, and all of it feels
  /// softer.
  soft,

  /// After a loss: the logo fades in and nothing vibrates.
  plain,
}

/// What the logo does when it has played.
enum OpeningExit {
  /// The moon opens into the ring.
  ring,

  /// It moves to the logo of the page behind it.
  mark,
  fade,
}

/// Where the opening hands over to a page: its ring or its logo.
class OpeningPlace extends StatefulWidget {
  const OpeningPlace.ring({super.key, required this.child}) : isRing = true;
  const OpeningPlace.mark({super.key, required this.child}) : isRing = false;
  final Widget child;
  final bool isRing;

  /// While the logo of the opening is on its way here, the one of the page is
  /// not drawn.
  static final markHidden = ValueNotifier(false);
  static final _places = <_OpeningPlaceState>[];

  /// On the screen. Null when no page has one.
  static Rect? find({required bool ring}) {
    for (final place in _places.reversed) {
      if (place.widget.isRing != ring) continue;
      final box = place.context.findRenderObject();
      if (box is! RenderBox || !box.attached || !box.hasSize) continue;
      return box.localToGlobal(Offset.zero) & box.size;
    }
    return null;
  }

  @override
  State<OpeningPlace> createState() => _OpeningPlaceState();
}

class _OpeningPlaceState extends State<OpeningPlace> {
  @override
  void initState() {
    super.initState();
    OpeningPlace._places.add(this);
  }

  @override
  void dispose() {
    OpeningPlace._places.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.isRing
      ? widget.child
      : ValueListenableBuilder(
          valueListenable: OpeningPlace.markHidden,
          builder: (context, hidden, child) =>
              Opacity(opacity: hidden ? 0 : 1, child: child),
          child: widget.child,
        );
}

class Opening extends StatefulWidget {
  const Opening({
    super.key,
    required this.style,
    required this.onDone,
    this.exit,
    this.onGone,
  }) : from = null,
       afterLock = false;

  /// After unlocking: the logo of the lock was at [from]. Null when it was not
  /// in view, and then the page only fades in.
  const Opening.afterLock({
    super.key,
    required this.from,
    required OpeningExit this.exit,
    required this.onGone,
  }) : style = null,
       onDone = null,
       afterLock = true;

  /// Null while the data is still loading: what plays depends on it.
  final OpeningStyle? style;

  /// The logo has played. Gets whether a tap cut it short.
  final ValueChanged<bool>? onDone;

  /// Null until [onDone] has been answered.
  final OpeningExit? exit;

  /// Nothing of the opening is left on the screen.
  final VoidCallback? onGone;
  final Rect? from;
  final bool afterLock;

  /// Until the logo stands, and until the ring has settled.
  static const length = Duration(milliseconds: 850);
  static const handOver = Duration(milliseconds: 350);

  /// Loading for longer than this shows the still logo.
  static const patience = Duration(milliseconds: 700);

  /// How long the still logo stays, once it has faded in.
  static const stillFor = Duration(milliseconds: 250);

  /// The colour of the phone's own launch screen, in LaunchBackground.colorset
  /// and in colors.xml.
  static const plum = Color(0xFF3A1230);
  static const logoSize = 112.0;

  @override
  State<Opening> createState() => _OpeningState();
}

class _OpeningState extends State<Opening> with TickerProviderStateMixin {
  late final _time = AnimationController(vsync: this, duration: Opening.length);
  late final _still = AnimationController(
    vsync: this,
    duration: Motion.fade,
    animationBehavior: AnimationBehavior.preserve,
  );
  late final _leave = AnimationController(
    vsync: this,
    duration: Opening.handOver,
    animationBehavior: AnimationBehavior.preserve,
  );
  Timer? _timer;
  late final Future<void> _ready;

  bool _skipped = false;
  bool _done = false;

  @override
  void initState() {
    super.initState();
    _time.addStatusListener((status) {
      if (status == AnimationStatus.completed) _finish();
    });
    _leave.addStatusListener((status) {
      if (status == AnimationStatus.completed) {
        _afterFrame(() => widget.onGone?.call());
      }
    });
    if (widget.exit != null) return _go();
    // The first tap would be lost on a motor that is still starting.
    _ready = Haptics.prepare();
    _timer = Timer(Opening.patience, () {
      if (mounted && widget.style == null) _still.forward();
    });
    if (widget.style != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _play());
    }
  }

  @override
  void didUpdateWidget(Opening old) {
    super.didUpdateWidget(old);
    if (old.exit != widget.exit && widget.exit != null) return _go();
    if (old.style == null && widget.style != null) _play();
  }

  Future<void> _play() async {
    if (!mounted || _done) return;
    if (_skipped) return _finish();
    // It took long. The logo is there already, so it only moves on.
    if (_still.value > 0) {
      if (_still.isAnimating) await _still.forward().orCancel.onError(_ignore);
      return _finish();
    }
    _timer?.cancel();
    final reduced = Motion.reduced(context);
    await _ready;
    // The page behind has just been built, which takes a slow phone longer than
    // a frame. Starting now would skip the fall of the drop.
    for (var i = 0; i < 2; i++) {
      await SchedulerBinding.instance.endOfFrame;
    }
    if (!mounted || _done) return;
    final plain = widget.style == OpeningStyle.plain;
    if (plain || reduced) {
      if (!plain) Haptics.soft();
      unawaited(_still.forward());
      _timer = Timer(Motion.fade + Opening.stillFor, _finish);
      return;
    }
    widget.style == OpeningStyle.soft
        ? Haptics.openingSoft()
        : Haptics.opening();
    unawaited(_time.forward());
  }

  static void _ignore(Object _, StackTrace _) {}

  void _go() {
    _time.stop();
    if (widget.exit == OpeningExit.fade) _leave.duration = Motion.fade;
    _leave.forward();
  }

  void _skip() {
    if (_done) return;
    if (_time.isAnimating) Haptics.stop();
    _skipped = true;
    if (widget.style != null) _finish();
  }

  void _finish() {
    if (_done || !mounted) return;
    _done = true;
    _timer?.cancel();
    _afterFrame(() => widget.onDone?.call(_skipped));
  }

  /// Not during a build.
  void _afterFrame(VoidCallback act) {
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted) act();
    });
    SchedulerBinding.instance.ensureVisualUpdate();
  }

  @override
  void dispose() {
    _timer?.cancel();
    _time.dispose();
    _still.dispose();
    _leave.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final leaves = widget.exit != null;
    final picture = CustomPaint(
      size: Size.infinite,
      painter: OpeningPainter(
        time: _time,
        still: _still,
        leave: _leave,
        falls: widget.style != OpeningStyle.soft,
        exit: widget.exit,
        from: widget.from,
        afterLock: widget.afterLock,
        palette: Palette.of(context),
      ),
    );
    // The page behind takes every touch from the moment it can be seen.
    if (leaves) {
      return IgnorePointer(child: ExcludeSemantics(child: picture));
    }
    return AnnotatedRegion(
      value: SystemUiOverlayStyle.light,
      child: Semantics(
        label: 'Loading Selenya',
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          excludeFromSemantics: true,
          onTap: _skip,
          child: picture,
        ),
      ),
    );
  }
}

/// One frame of the opening. The times are in milliseconds.
@visibleForTesting
class OpeningPainter extends CustomPainter {
  OpeningPainter({
    required this.time,
    required this.still,
    required this.leave,
    required this.falls,
    required this.exit,
    required this.from,
    required this.afterLock,
    required this.palette,
  }) : super(repaint: Listenable.merge([time, still, leave]));
  final Animation<double> time;

  /// The whole logo fading in, instead of [time].
  final Animation<double> still;
  final Animation<double> leave;
  final bool falls;
  final OpeningExit? exit;
  final Rect? from;
  final bool afterLock;
  final Palette palette;

  static const _landed = 250.0;
  static const _drawn = 600.0;
  static const _small = 0.9;
  static const _moonColor = Color(0xFFFFF1F4);
  static const _dropColor = Color(0xFFFF4468);

  double get _ms => time.value * Opening.length.inMilliseconds;

  double get _pop {
    if (still.value > 0) return 1;
    final since = _ms - _drawn;
    if (since <= 0) return _small;
    final spring = Motion.lively;
    final t = since / spring.settling.inMilliseconds;
    return _small + (1 - _small) * spring.curve.transform(math.min(1, t));
  }

  @override
  void paint(Canvas canvas, Size size) {
    // Starts gently, or the moon would be a ring before anyone saw it open.
    final t = Curves.easeInOut.transform(leave.value);
    final ground = afterLock ? palette.page : Opening.plum;
    if (exit == OpeningExit.fade) {
      final shown = 1 - leave.value;
      canvas.drawColor(ground.withValues(alpha: shown), BlendMode.srcOver);
      if (!afterLock) _logo(canvas, size, shown);
      return;
    }
    canvas.drawColor(ground.withValues(alpha: 1 - t), BlendMode.srcOver);
    if (exit == null) return _logo(canvas, size, 1);

    final start =
        from ??
        Rect.fromCenter(
          center: size.center(Offset.zero),
          width: Opening.logoSize * _pop,
          height: Opening.logoSize * _pop,
        );
    final dark = palette.brightness == Brightness.dark;
    final page = (moon: markMoonColor(dark), drop: markDropColor(dark));
    final moon = afterLock ? page.moon : _moonColor;
    final drop = afterLock ? page.drop : _dropColor;
    final target = OpeningPlace.find(ring: exit == OpeningExit.ring);
    if (target == null || !(Offset.zero & size).overlaps(target)) {
      _whole(canvas, start, moon, drop, 1 - t);
    } else if (exit == OpeningExit.mark) {
      _whole(
        canvas,
        Rect.lerp(start, target, t)!,
        Color.lerp(moon, page.moon, t)!,
        Color.lerp(drop, page.drop, t)!,
        1,
      );
    } else {
      _open(canvas, start, target, moon, drop, t);
    }
  }

  void _whole(Canvas canvas, Rect at, Color moon, Color drop, double shown) {
    canvas
      ..save()
      ..translate(at.left, at.top)
      ..scale(at.width / 100)
      ..drawPath(markMoon, Paint()..color = moon.withValues(alpha: shown))
      ..drawPath(markDrop, Paint()..color = drop.withValues(alpha: shown))
      ..restore();
  }

  /// The logo while it comes together, in the middle of the screen.
  void _logo(Canvas canvas, Size size, double shown) {
    final center = size.center(Offset.zero);
    final side = Opening.logoSize * _pop;
    final at = Rect.fromCenter(center: center, width: side, height: side);
    if (still.value > 0) {
      return _whole(canvas, at, _moonColor, _dropColor, shown * still.value);
    }
    final ms = _ms;
    if (ms <= 0) return;
    canvas
      ..save()
      ..translate(at.left, at.top)
      ..scale(side / 100);

    final fall = (ms / _landed).clamp(0.0, 1.0);
    // Seen at once, or it would seem to start halfway.
    final seen = falls ? (fall * 4).clamp(0.0, 1.0) : fall;
    canvas
      ..save()
      ..translate(0, falls ? -70 * (1 - Curves.easeIn.transform(fall)) : 0)
      ..drawPath(
        markDrop,
        Paint()..color = _dropColor.withValues(alpha: seen * shown),
      )
      ..restore();

    final drawn = Curves.easeInOut.transform(
      ((ms - _landed) / (_drawn - _landed)).clamp(0.0, 1.0),
    );
    if (drawn > 0) {
      // From its lower tip round to the upper one.
      final wedge = Path()
        ..moveTo(markCentre.dx, markCentre.dy)
        ..arcTo(
          Rect.fromCircle(center: markCentre, radius: 60),
          14 * math.pi / 180,
          254 * math.pi / 180 * drawn,
          false,
        )
        ..close();
      canvas
        ..save()
        ..clipPath(wedge)
        ..drawPath(
          markMoon,
          Paint()..color = _moonColor.withValues(alpha: shown),
        )
        ..restore();
    }
    canvas.restore();
  }

  /// The hollow of the moon moves to its middle, which makes it the groove of
  /// the ring, and the drop goes to the top where the bead starts.
  void _open(
    Canvas canvas,
    Rect start,
    Rect ring,
    Color moon,
    Color drop,
    double t,
  ) {
    double mix(double a, double b) => a + (b - a) * t;
    final unit = start.width / 100, ringUnit = ring.width / RingSize.size;
    const outer = RingSize.middle + RingSize.groove / 2;
    const inner = RingSize.middle - RingSize.groove / 2;
    final middle = Offset.lerp(
      start.topLeft + markCentre * unit,
      ring.center,
      t,
    )!;
    final radius = mix(markRadius * unit, outer * ringUnit);
    final hollow = middle + (markHollow - markCentre) * unit * (1 - t);
    final hollowRadius = mix(markHollowRadius * unit, inner * ringUnit);
    // The petals grow behind it, so it lets them through.
    final shown = 1 - const Interval(0.5, 1).transform(t);
    canvas.drawPath(
      Path.combine(
        PathOperation.difference,
        Path()..addOval(Rect.fromCircle(center: middle, radius: radius)),
        Path()..addOval(Rect.fromCircle(center: hollow, radius: hollowRadius)),
      ),
      Paint()
        ..color = Color.lerp(moon, palette.inset, t)!.withValues(alpha: shown),
    );
    final box = markDrop.getBounds();
    final top = ring.center + Offset(0, -RingSize.middle * ringUnit);
    final place = Offset.lerp(start.topLeft + box.center * unit, top, t)!;
    canvas
      ..save()
      ..translate(place.dx, place.dy)
      ..scale(mix(unit, 22 * ringUnit / box.height))
      ..translate(-box.center.dx, -box.center.dy)
      ..drawPath(
        markDrop,
        Paint()
          ..color = Color.lerp(
            drop,
            palette.period.fill,
            t,
          )!.withValues(alpha: shown),
      )
      ..restore();
  }

  @override
  bool shouldRepaint(OpeningPainter old) =>
      old.palette != palette || old.exit != exit || old.falls != falls;
}
