// The wheel for choosing a number: a year of birth, a length in days.
import 'package:material_ui/material_ui.dart';

import 'haptics.dart';
import 'tokens.dart';

/// Numbers one above the other. The one in the middle is chosen: it is dark
/// and full size, and the others fade. A tap on another number brings it to
/// the middle.
class NumberWheel extends StatefulWidget {
  const NumberWheel({
    super.key,
    required this.first,
    required this.last,
    required this.value,
    required this.onChanged,
    required this.label,
    this.unit,
    this.rows = 5,
  });
  final int first;
  final int last;

  /// In the middle at the start, and whenever it changes from outside.
  final int value;

  /// Called only once the person moves the wheel.
  final ValueChanged<int> onChanged;

  /// What is chosen, for a screen reader.
  final String label;

  /// Beside the middle number, such as "days".
  final String? unit;

  /// How many numbers are in view.
  final int rows;

  @override
  State<NumberWheel> createState() => _NumberWheelState();
}

class _NumberWheelState extends State<NumberWheel> {
  late int _value = widget.value.clamp(widget.first, widget.last);
  late final _wheel = FixedExtentScrollController(
    initialItem: _value - widget.first,
  );

  @override
  void didUpdateWidget(NumberWheel old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && widget.value != _value) {
      _value = widget.value.clamp(widget.first, widget.last);
      _wheel.jumpToItem(_value - widget.first);
    }
  }

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  void _onItem(int index) {
    final next = widget.first + index;
    if (next == _value) return;
    // Flutter's wheel is silent on both kinds of phone, so this is the only
    // tick there is, and the switch in You turns it off.
    Haptics.tick(context);
    setState(() => _value = next);
    widget.onChanged(next);
  }

  void _goTo(int value) {
    if (value < widget.first || value > widget.last) return;
    final item = value - widget.first;
    Motion.reduced(context)
        ? _wheel.jumpToItem(item)
        : _wheel.animateToItem(
            item,
            duration: Motion.quick.settling,
            curve: Motion.quick.curve,
          );
  }

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final scaler = MediaQuery.textScalerOf(context).clamp(maxScaleFactor: 1.5);
    final height = scaler.scale(48);
    String say(int value) =>
        widget.unit == null ? '$value' : '$value ${widget.unit}';
    return Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: say(_value),
      increasedValue: _value < widget.last ? say(_value + 1) : null,
      decreasedValue: _value > widget.first ? say(_value - 1) : null,
      onIncrease: _value < widget.last ? () => _goTo(_value + 1) : null,
      onDecrease: _value > widget.first ? () => _goTo(_value - 1) : null,
      excludeSemantics: true,
      child: SizedBox(
        height: height * widget.rows,
        child: Stack(
          alignment: Alignment.center,
          children: [
            Container(
              height: height,
              decoration: BoxDecoration(
                color: p.inset,
                borderRadius: BorderRadius.circular(Corner.control),
              ),
            ),
            LayoutBuilder(
              builder: (context, constraints) => GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTapUp: (tap) => _goTo(
                  _value +
                      ((tap.localPosition.dy - constraints.maxHeight / 2) /
                              height)
                          .round(),
                ),
                child: ListWheelScrollView.useDelegate(
                  controller: _wheel,
                  itemExtent: height,
                  // Flat: the numbers fade instead of turning away.
                  diameterRatio: 100,
                  physics: const FixedExtentScrollPhysics(),
                  onSelectedItemChanged: _onItem,
                  childDelegate: ListWheelChildBuilderDelegate(
                    childCount: widget.last - widget.first + 1,
                    builder: (context, index) => _Number(
                      wheel: _wheel,
                      index: index,
                      height: height,
                      text: '${widget.first + index}',
                      unit: index == _value - widget.first ? widget.unit : null,
                      scaler: scaler,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Number extends StatelessWidget {
  const _Number({
    required this.wheel,
    required this.index,
    required this.height,
    required this.text,
    required this.unit,
    required this.scaler,
  });
  final FixedExtentScrollController wheel;
  final int index;
  final double height;
  final String text;
  final String? unit;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final style = TypeScale.number(34);
    return AnimatedBuilder(
      animation: wheel,
      builder: (context, _) {
        final at = wheel.hasClients && wheel.position.hasContentDimensions
            ? wheel.offset / height
            : wheel.initialItem.toDouble();
        final away = (index - at).abs();
        final near = (1 - away).clamp(0.0, 1.0);
        return Opacity(
          opacity: (1 - away * 0.32).clamp(0.12, 1.0),
          child: Transform.scale(
            scale: 0.72 + 0.28 * near,
            child: Center(
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  Text(
                    text,
                    textScaler: scaler,
                    style: style.copyWith(
                      fontWeight: near > 0.5
                          ? FontWeight.w700
                          : FontWeight.w600,
                      color: p.ink,
                    ),
                  ),
                  // Beside the number, which itself stays in the middle.
                  if (unit case final unit?)
                    Positioned(
                      left: scaler.scale(34) * text.length * 0.62 + Space.s8,
                      top: 0,
                      bottom: 0,
                      child: Center(
                        child: Text(
                          unit,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.visible,
                          textScaler: scaler,
                          style: TypeScale.heading.copyWith(color: p.soft),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
