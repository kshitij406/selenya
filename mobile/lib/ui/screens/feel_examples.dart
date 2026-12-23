// One live example of each interaction, for the Feel lab. Made-up data only.
import 'package:material_ui/material_ui.dart';

import '../../domain/engine/cycle.dart' show addDays;
import '../design/buttons.dart';
import '../design/cycle_ring.dart';
import '../design/petal.dart';
import '../design/wheel.dart';

class FeelExample {
  const FeelExample(this.number, this.name, this.how, this.build);
  final int number;
  final String name;

  /// What to do with it, by drag and by tap.
  final String how;
  final WidgetBuilder build;
}

final feelExamples = [
  FeelExample(
    1,
    'Ring',
    'Drag the round marker. Tap a day. Tap twice to go back to today.',
    (_) => const _Ring(),
  ),
  FeelExample(
    2,
    'Log period',
    'Tap, and tap again to take it back.',
    (_) => _Held(
      false,
      (on, set) => LiquidButton(
        filled: on,
        label: 'Log period',
        filledLabel: 'Period logged',
        onTap: () => set(!on),
      ),
    ),
  ),
  FeelExample(
    11,
    'Wheel',
    'Spin it, or tap a number.',
    (_) => _Held(
      28,
      (value, set) => NumberWheel(
        first: 15,
        last: 60,
        value: value,
        onChanged: set,
        label: 'Days',
        unit: 'days',
        rows: 3,
      ),
    ),
  ),
];

/// Keeps one value for an example.
class _Held<T> extends StatefulWidget {
  const _Held(this.first, this.builder);
  final T first;
  final Widget Function(T value, ValueChanged<T> set) builder;
  @override
  State<_Held<T>> createState() => _HeldState<T>();
}

class _HeldState<T> extends State<_Held<T>> {
  late T _value = widget.first;
  @override
  Widget build(BuildContext context) =>
      widget.builder(_value, (value) => setState(() => _value = value));
}

/// Days 1 to 5 are logged, the rest is an estimate.
final _cycle = [
  for (var day = 1; day <= 28; day++)
    day <= 5
        ? const DayMark.period()
        : day >= 10 && day <= 15
        ? const DayMark.fertile()
        : day <= 18
        ? const DayMark.ordinary()
        : const DayMark.expectedPeriod(),
];
const _start = '2026-01-01';
const _today = 12;

class _Ring extends StatefulWidget {
  const _Ring();
  @override
  State<_Ring> createState() => _RingState();
}

class _RingState extends State<_Ring> {
  int _day = _today;

  @override
  Widget build(BuildContext context) => CycleRing(
    days: _cycle,
    selected: _day,
    today: _today,
    onSelected: (day) => setState(() => _day = day),
    dateOf: (day) => addDays(_start, day),
    centre: RingCentre(top: 'Day', value: '${_day + 1}', unit: 'made up'),
  );
}
