import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'chip_flow.dart';
import 'drawn_tick.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'tappable.dart';
import 'tokens.dart';

enum ButtonLook {
  /// The one main action of a page.
  main,

  /// The same action in a quiet place.
  tinted,

  /// The main action of a neutral page: settings, medicine, sharing.
  dark,

  /// Anything else.
  plain,
}

/// A full capsule. Large by default, [small] inside headers and rows.
class PillButton extends StatelessWidget {
  const PillButton(
    this.label, {
    super.key,
    required this.onTap,
    this.glyph,
    this.look = ButtonLook.main,
    this.small = false,
    this.selected,
  });
  final String label;

  /// Null turns the button off.
  final VoidCallback? onTap;
  final Glyph? glyph;
  final ButtonLook look;
  final bool small;
  final bool? selected;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final (fill, ink) = switch (look) {
      _ when onTap == null => (p.line, p.soft),
      ButtonLook.main => (p.period.fill, p.period.onFill),
      ButtonLook.tinted => (p.period.tint, p.period.text),
      ButtonLook.dark => (p.ink, p.card),
      ButtonLook.plain => (p.inset, p.ink),
    };
    return Tappable(
      onTap: onTap,
      onDown: look == ButtonLook.main ? () => Haptics.press(context) : null,
      selected: selected,
      focusRadius: Corner.round,
      child: _Capsule(
        height: small ? Space.smallButton : Space.button,
        width: small && !ChipFlow.fills(context) ? null : double.infinity,
        color: fill,
        child: _Label(label, glyph: glyph, color: ink, small: small),
      ),
    );
  }
}

/// One of several words to pick. A chosen one is dark and has a tick.
class ChoicePill extends StatelessWidget {
  const ChoicePill(
    this.label, {
    super.key,
    required this.selected,
    required this.onTap,
    this.still = false,
    this.hint,
  });
  final String label;
  final bool selected;
  final VoidCallback onTap;

  /// Does not move when pressed, for the safety questions.
  final bool still;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final ink = selected ? p.card : p.ink;
    return Tappable(
      onTap: () {
        if (!still) Haptics.chip(context, on: !selected);
        onTap();
      },
      scale: still ? 1 : Motion.pressed,
      hint: hint,
      selected: selected,
      focusRadius: Corner.round,
      child: Container(
        width: ChipFlow.fills(context) ? double.infinity : null,
        constraints: const BoxConstraints(minHeight: Space.smallButton),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s8,
        ),
        decoration: ShapeDecoration(
          color: selected ? p.ink : p.inset,
          shape: const StadiumBorder(),
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          // The tick stands in the room beside the words, so that choosing one
          // does not move the others.
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              Positioned(
                left: -Space.s16,
                top: 0,
                bottom: 0,
                child: Center(
                  child: DrawnTick(on: selected, size: 12, color: ink),
                ),
              ),
              Text(
                label,
                textAlign: TextAlign.center,
                style: TypeScale.smallStrong.copyWith(color: ink),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Capsule extends StatelessWidget {
  const _Capsule({
    required this.height,
    required this.width,
    required this.color,
    required this.child,
  });
  final double height;
  final double? width;
  final Color color;
  final Widget child;

  @override
  Widget build(BuildContext context) => Container(
    width: width,
    constraints: BoxConstraints(minHeight: height),
    clipBehavior: Clip.antiAlias,
    decoration: ShapeDecoration(color: color, shape: const StadiumBorder()),
    child: child,
  );
}

class _Label extends StatelessWidget {
  const _Label(
    this.text, {
    this.glyph,
    required this.color,
    this.small = false,
  });
  final String text;
  final Glyph? glyph;
  final Color color;
  final bool small;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.symmetric(horizontal: Space.s16, vertical: Space.s12),
    child: Row(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      spacing: Space.s8,
      children: [
        if (glyph != null) GlyphIcon(glyph!, color: color),
        Flexible(
          child: Text(
            text,
            textAlign: TextAlign.center,
            style: TypeScale.heading.copyWith(color: color),
          ),
        ),
      ],
    ),
  );
}

/// A round button that holds only an icon.
class RoundButton extends StatelessWidget {
  const RoundButton({
    super.key,
    required this.glyph,
    required this.label,
    required this.onTap,
    this.size = Space.smallButton,
    this.iconSize = 21,
    this.look = ButtonLook.plain,
    this.color,
  });
  final Glyph glyph;
  final String label;
  final VoidCallback? onTap;
  final double size;
  final double iconSize;
  final ButtonLook look;

  /// The fill, where the button is not on a card.
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final (fill, ink) = switch (look) {
      ButtonLook.main => (p.period.fill, p.period.onFill),
      ButtonLook.tinted => (p.period.tint, p.period.text),
      ButtonLook.dark => (p.ink, p.card),
      ButtonLook.plain => (p.inset, p.ink),
    };
    return Tappable(
      onTap: onTap,
      onDown: look == ButtonLook.main ? () => Haptics.press(context) : null,
      label: label,
      focusRadius: size,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        decoration: BoxDecoration(color: color ?? fill, shape: BoxShape.circle),
        child: GlyphIcon(glyph, size: iconSize, color: ink),
      ),
    );
  }
}

/// Log period: a little liquid lies in it, and rises to fill it once logged.
class LiquidButton extends StatefulWidget {
  const LiquidButton({
    super.key,
    required this.filled,
    required this.label,
    required this.filledLabel,
    required this.onTap,
  });
  final bool filled;
  final String label;
  final String filledLabel;

  /// Save here. The liquid follows [filled] and never delays the save.
  final VoidCallback onTap;

  @override
  State<LiquidButton> createState() => _LiquidButtonState();
}

class _LiquidButtonState extends State<LiquidButton>
    with TickerProviderStateMixin {
  late final _level = AnimationController.unbounded(
    vsync: this,
    value: widget.filled ? 1 : 0,
  )..addListener(_moves);

  /// Runs only while a finger is on the button.
  late final _sway = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1200),
  );

  /// The words change when the liquid reaches them.
  late bool _covered = widget.filled;
  void _moves() {
    final covered = _level.value > 0.5;
    if (covered != _covered) setState(() => _covered = covered);
    _reachesTop();
  }

  /// The thud belongs to the moment the liquid reaches the top.
  bool _rising = false;
  void _reachesTop() {
    if (!_rising || _level.value < 0.98) return;
    _rising = false;
    _felt();
  }

  @override
  void didUpdateWidget(LiquidButton old) {
    super.didUpdateWidget(old);
    if (old.filled == widget.filled) return;
    final to = widget.filled ? 1.0 : 0.0;
    _rising = widget.filled && !Motion.reduced(context);
    if (!_rising) _felt();
    if (Motion.reduced(context)) {
      _level.value = to;
      return;
    }
    final spring = widget.filled ? Motion.lively : Motion.standard;
    _level.animateWith(
      SpringSimulation(
        spring.description,
        _level.value,
        to,
        _level.velocity,
        snapToEnd: true,
      ),
    );
  }

  void _felt() =>
      widget.filled ? Haptics.periodLogged(context) : Haptics.empty(context);

  @override
  void dispose() {
    _sway.dispose();
    _level.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Listener(
      onPointerDown: (_) {
        if (!Motion.reduced(context)) _sway.repeat();
      },
      onPointerUp: (_) => _sway.stop(),
      onPointerCancel: (_) => _sway.stop(),
      child: Tappable(
        label: widget.filled ? widget.filledLabel : widget.label,
        onTap: widget.onTap,
        onDown: () => Haptics.press(context),
        toggled: widget.filled,
        focusRadius: Corner.round,
        child: _Capsule(
          height: Space.button,
          width: double.infinity,
          color: p.period.tint,
          child: CustomPaint(
            painter: _LiquidPainter(_level, _sway, p.period.fill),
            child: _Label(
              _covered ? widget.filledLabel : widget.label,
              glyph: Glyphs.drop,
              color: _covered ? p.period.onFill : p.ink,
            ),
          ),
        ),
      ),
    );
  }
}

class _LiquidPainter extends CustomPainter {
  _LiquidPainter(this.level, this.sway, this.color)
    : super(repaint: Listenable.merge([level, sway]));
  final Animation<double> level;

  /// Moves the wave one whole length to the side.
  final Animation<double> sway;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final t = level.value;
    // At rest only the crests show. Full, the wave has just passed the top.
    final surface = (size.height - 8) * (1 - t) - 10 * t;
    // The wave runs one whole length to the side while it rises.
    var x = -240 + (180 * t + 180 * sway.value) % 180;
    final path = Path()..moveTo(x, surface);
    for (var up = true; x < size.width; up = !up, x += 90) {
      final bend = up ? -12.0 : 12.0;
      path.relativeCubicTo(30, bend, 60, bend, 90, 0);
    }
    path
      ..lineTo(x, size.height + 1)
      ..lineTo(-240, size.height + 1)
      ..close();
    canvas.drawPath(path, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LiquidPainter old) => old.color != color;
}
