import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import 'tokens.dart';

/// Text whose digits roll to their new value when it changes, and whose other
/// characters fade. A change on the way goes on from where the digits are.
class RollingText extends StatefulWidget {
  const RollingText(this.text, {super.key, required this.style, this.after});
  final String text;
  final TextStyle style;

  /// Follows the text on the same line, such as a unit.
  final TextSpan? after;

  @override
  State<RollingText> createState() => _RollingTextState();
}

class _RollingTextState extends State<RollingText>
    with SingleTickerProviderStateMixin {
  late final _time = AnimationController(
    vsync: this,
    duration: Motion.quick.settling,
    value: 1,
  );

  /// Where each digit started, by its place. Null for one that fades in.
  List<double?> _from = const [];

  static int? _digit(String text, int place) =>
      place < text.length ? int.tryParse(text[place]) : null;

  double get _t => Motion.quick.curve.transform(_time.value);

  /// What stands at [place] now, between two digits while rolling.
  double? _at(String text, int place) {
    final to = _digit(text, place);
    if (to == null) return null;
    final from = place < _from.length ? _from[place] : null;
    return _time.value == 1 || from == null
        ? to.toDouble()
        : from + (to - from) * _t;
  }

  @override
  void didUpdateWidget(RollingText old) {
    super.didUpdateWidget(old);
    if (old.text == widget.text) return;
    if (Motion.reduced(context)) {
      _time.value = 1;
      return;
    }
    _from = [for (var i = 0; i < old.text.length; i++) _at(old.text, i)];
    _time
      ..duration = Motion.quick.settling
      ..forward(from: 0);
  }

  @override
  void dispose() {
    _time.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _time,
    builder: (context, _) {
      if (_time.value == 1) {
        return Text.rich(
          TextSpan(
            text: widget.text,
            style: widget.style,
            children: [?widget.after],
          ),
        );
      }
      return Semantics(
        label: '${widget.text}${widget.after?.toPlainText() ?? ''}',
        child: ExcludeSemantics(
          child: Row(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.baseline,
            textBaseline: TextBaseline.alphabetic,
            children: [
              for (var i = 0; i < widget.text.length; i++) _character(i),
              if (widget.after case final after?) Text.rich(after),
            ],
          ),
        ),
      );
    },
  );

  Widget _character(int place) {
    final at = _at(widget.text, place);
    if (at == null || place >= _from.length || _from[place] == null) {
      return Opacity(
        opacity: _t.clamp(0.0, 1.0),
        child: Text(widget.text[place], style: widget.style),
      );
    }
    final lower = at.floor().clamp(0, 9), part = at - lower;
    Widget digit(int value, double shift) => FractionalTranslation(
      translation: Offset(0, shift),
      child: Text('${math.min(value, 9)}', style: widget.style),
    );
    return ClipRect(
      child: Stack(
        // The digits all have one width. This one gives the line its place.
        children: [
          digit(lower, -part),
          if (part > 0) Positioned.fill(child: digit(lower + 1, 1 - part)),
        ],
      ),
    );
  }
}
