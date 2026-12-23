// How strong a logged symptom is, on a track with three clear stops.
import 'package:flutter/physics.dart';
import 'package:material_ui/material_ui.dart';

import 'haptics.dart';
import 'motion.dart';
import 'petal.dart';
import 'tokens.dart';

/// Drag along it or tap a stop. The fill stays under the finger and comes to
/// rest at the nearest stop, which is already chosen then.
class StrengthSlider extends StatefulWidget {
  const StrengthSlider({
    super.key,
    required this.name,
    required this.strength,
    required this.onChanged,
  });
  final String name;

  /// [Strength.unrated] shows an empty track, never a guess.
  final Strength strength;
  final ValueChanged<Strength> onChanged;

  static const stops = [Strength.mild, Strength.medium, Strength.strong];

  @override
  State<StrengthSlider> createState() => _StrengthSliderState();
}

class _StrengthSliderState extends State<StrengthSlider>
    with SingleTickerProviderStateMixin {
  static const _stops = StrengthSlider.stops;

  /// How much of the track is filled.
  late final _fill = AnimationController.unbounded(
    vsync: this,
    value: _place(widget.strength),
  );
  bool _held = false;

  static double _place(Strength strength) =>
      (_stops.indexOf(strength) + 1) / _stops.length;

  Strength _at(double part) =>
      _stops[(part * _stops.length).ceil().clamp(1, _stops.length) - 1];

  @override
  void didUpdateWidget(StrengthSlider old) {
    super.didUpdateWidget(old);
    if (old.name != widget.name) {
      _held = false;
      _fill.value = _place(widget.strength);
    } else if (!_held && old.strength != widget.strength) {
      _settle(0);
    }
  }

  void _settle(double speed) {
    final to = _place(widget.strength);
    if (Motion.reduced(context)) {
      _fill.value = to;
      return;
    }
    _fill.animateWith(
      SpringSimulation(
        Motion.quick.description,
        _fill.value,
        to,
        speed,
        snapToEnd: true,
      ),
    );
  }

  void _choose(Strength strength) {
    if (strength == widget.strength) return;
    Haptics.tick(context);
    widget.onChanged(strength);
  }

  void _drag(double part) {
    _held = true;
    _fill.value = part.clamp(0.0, 1.0);
    _choose(_at(part));
  }

  @override
  void dispose() {
    _fill.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final index = _stops.indexOf(widget.strength);
    final next = index + 1 < _stops.length ? _stops[index + 1] : null;
    final before = index > 0 ? _stops[index - 1] : null;
    return Semantics(
      container: true,
      slider: true,
      label: 'How strong: ${widget.name}',
      value: index < 0 ? 'Not rated' : widget.strength.word,
      increasedValue: next?.word,
      decreasedValue: before?.word,
      onIncrease: next == null ? null : () => _choose(next),
      onDecrease: before == null ? null : () => _choose(before),
      excludeSemantics: true,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          CrossFade(
            id: 'strength of ${widget.name}',
            child: Text(
              widget.name,
              textAlign: TextAlign.center,
              style: TypeScale.smallStrong,
            ),
          ),
          LayoutBuilder(
            builder: (context, constraints) {
              final width = constraints.maxWidth;
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (tap) => _choose(_at(tap.localPosition.dx / width)),
                onHorizontalDragUpdate: (drag) =>
                    _drag(drag.localPosition.dx / width),
                onHorizontalDragEnd: (drag) {
                  _held = false;
                  _settle((drag.primaryVelocity ?? 0) / width);
                },
                onHorizontalDragCancel: () {
                  if (!_held) return;
                  _held = false;
                  _settle(0);
                },
                child: SizedBox(
                  height: Space.smallButton,
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(Corner.round),
                    child: ColoredBox(
                      color: p.body.tint,
                      child: AnimatedBuilder(
                        animation: _fill,
                        builder: (context, stops) {
                          final fill = _fill.value.clamp(0.0, 1.0);
                          return Stack(
                            fit: StackFit.expand,
                            children: [
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  width: fill == 0
                                      ? 0
                                      : (fill * width).clamp(
                                          Space.smallButton,
                                          width,
                                        ),
                                  decoration: BoxDecoration(
                                    color: p.body.fill,
                                    borderRadius: BorderRadius.circular(
                                      Corner.round,
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  for (final (i, _) in _stops.indexed)
                                    Expanded(
                                      child: Center(
                                        child: Container(
                                          width: Space.s8,
                                          height: Space.s8,
                                          decoration: BoxDecoration(
                                            shape: BoxShape.circle,
                                            color:
                                                fill > (i + 0.5) / _stops.length
                                                ? p.body.onFill
                                                : p.body.text,
                                          ),
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
          Row(
            children: [
              for (final stop in _stops)
                Expanded(
                  child: FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      stop.word,
                      style: TypeScale.label.copyWith(
                        fontWeight: stop == widget.strength
                            ? FontWeight.w700
                            : null,
                        color: stop == widget.strength ? p.ink : p.soft,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
