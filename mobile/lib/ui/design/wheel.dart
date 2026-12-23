// The wheel for choosing a number: a year of birth, a length in days.
import 'package:material_ui/material_ui.dart';

import 'haptics.dart';
import 'tokens.dart';

/// Numbers one above the other. The one in the middle is chosen: it is dark
/// and full size, and the others fade. A tap on another number brings it to
/// the middle. With a [prompt] it can start without a number.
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
    this.prompt,
    this.onPrompt,
  }) : assert(value != null || prompt != null, 'Nothing to start on');
  final int first;
  final int last;

  /// In the middle at the start, and whenever it changes from outside. Null
  /// starts on the [prompt].
  final int? value;

  /// Called only once the person moves the wheel.
  final ValueChanged<int> onChanged;

  /// What is chosen, for a screen reader.
  final String label;

  /// Beside the middle number, such as "days".
  final String? unit;

  /// How many numbers are in view.
  final int rows;

  /// Stands below the last number and is no answer.
  final String? prompt;

  /// Called when the person goes back to the [prompt].
  final VoidCallback? onPrompt;

  @override
  State<NumberWheel> createState() => _NumberWheelState();
}

class _NumberWheelState extends State<NumberWheel> {
  late int _item = _itemOf(widget.value);
  late final _wheel = FixedExtentScrollController(initialItem: _item);

  int get _numbers => widget.last - widget.first + 1;
  int get _items => _numbers + (widget.prompt == null ? 0 : 1);

  int _itemOf(int? value) => value == null
      ? _numbers
      : value.clamp(widget.first, widget.last) - widget.first;

  @override
  void didUpdateWidget(NumberWheel old) {
    super.didUpdateWidget(old);
    if (widget.value != old.value && _itemOf(widget.value) != _item) {
      _item = _itemOf(widget.value);
      _wheel.jumpToItem(_item);
    }
  }

  @override
  void dispose() {
    _wheel.dispose();
    super.dispose();
  }

  void _onItem(int item) {
    if (item == _item) return;
    // Flutter's wheel is silent on both kinds of phone, so this is the only
    // tick there is, and the switch in You turns it off.
    Haptics.tick(context);
    setState(() => _item = item);
    item < _numbers
        ? widget.onChanged(widget.first + item)
        : widget.onPrompt?.call();
  }

  void _goTo(int item) {
    if (item < 0 || item >= _items) return;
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
    final unit = widget.unit;
    String say(int item) => [
      if (item == _numbers) widget.prompt! else '${widget.first + item}',
      if (item < _numbers) ?unit,
    ].join(' ');
    final more = _item < _items - 1;
    final less = _item > 0;
    return Semantics(
      container: true,
      slider: true,
      label: widget.label,
      value: say(_item),
      increasedValue: more ? say(_item + 1) : null,
      decreasedValue: less ? say(_item - 1) : null,
      onIncrease: more ? () => _goTo(_item + 1) : null,
      onDecrease: less ? () => _goTo(_item - 1) : null,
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
                  _item +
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
                    childCount: _items,
                    builder: (context, index) => _Number(
                      wheel: _wheel,
                      index: index,
                      height: height,
                      text: index < _numbers
                          ? '${widget.first + index}'
                          : widget.prompt!,
                      words: index == _numbers,
                      unit: index == _item && index < _numbers ? unit : null,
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
    required this.words,
    required this.unit,
    required this.scaler,
  });
  final FixedExtentScrollController wheel;
  final int index;
  final double height;
  final String text;

  /// The prompt, which is words and not a number.
  final bool words;
  final String? unit;
  final TextScaler scaler;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final style = words ? TypeScale.heading : TypeScale.number(34);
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
                    maxLines: 1,
                    softWrap: false,
                    style: words
                        ? style.copyWith(color: p.soft)
                        : style.copyWith(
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
