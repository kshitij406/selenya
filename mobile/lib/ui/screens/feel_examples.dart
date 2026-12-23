// One live example of each interaction, for the Feel lab. Made-up data only.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/engine/cycle.dart' show addDays, daysBetween;
import '../design/buttons.dart';
import '../design/cycle_ring.dart';
import '../design/haptics.dart';
import '../design/motion.dart';
import '../design/calendar_screen.dart';
import '../design/floating_tab_bar.dart';
import '../design/petal.dart';
import '../design/rolling_text.dart';
import '../design/tokens.dart';
import '../design/week_strip.dart';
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
    3,
    'Marking days',
    'Press a day for a moment and drag. Or tap “Mark a period” under the '
        'month in Calendar, and then the last day.',
    (_) => const _Month(),
  ),
  FeelExample(
    4,
    'Week strip',
    'Swipe to another week, or tap a day.',
    (_) => _Held(
      addDays(_start, _today),
      (date, set) => WeekStrip(
        selected: date,
        first: _start,
        last: addDays(_start, _cycle.length - 1),
        markOf: (date) {
          final day = daysBetween(_start, date);
          return day < 0 || day >= _cycle.length
              ? const DayMark.upcoming()
              : _cycle[day];
        },
        onSelected: set,
      ),
    ),
  ),
  FeelExample(
    5,
    'Tab bar',
    'Tap a tab. In the app a second tap goes to the top.',
    (_) => _Held(
      MainTab.summary,
      (tab, set) =>
          FloatingTabBar(active: tab, onSelect: set, onLog: () {}, blur: false),
    ),
  ),
  FeelExample(
    6,
    'Rolling numbers',
    'Tap the button.',
    (context) => _Held(
      9,
      (value, set) => Column(
        spacing: Space.s12,
        children: [
          RollingText('$value–${value + 10}', style: TypeScale.number(44)),
          PillButton(
            'Change it',
            small: true,
            look: ButtonLook.plain,
            onTap: () => set((value * 7 + 5) % 80 + 3),
          ),
        ],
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

class _Month extends StatefulWidget {
  const _Month();
  @override
  State<_Month> createState() => _MonthState();
}

class _MonthState extends State<_Month> {
  ({int from, int to})? _range;

  @override
  Widget build(BuildContext context) => MarkByDragging(
    enabled: true,
    weeks: () => [
      for (var week = 0; week < 2; week++)
        [for (var day = 0; day < 7; day++) addDays(_start, week * 7 + day)],
    ],
    onStart: (date) {
      Haptics.tick(context);
      final day = daysBetween(_start, date);
      setState(() => _range = (from: day, to: day));
    },
    onMove: (date) {
      final day = daysBetween(_start, date);
      if (day == _range?.to) return;
      Haptics.tick(context);
      setState(() => _range = (from: _range?.from ?? day, to: day));
    },
    child: Column(
      spacing: Space.s4,
      children: [
        for (var week = 0; week < 2; week++)
          SizedBox(
            height: MarkByDragging.row,
            child: Row(
              children: [
                for (var i = week * 7; i < week * 7 + 7; i++)
                  Expanded(
                    child: Center(
                      child: FillFromBottom(
                        filled: _in(i),
                        builder: (_, {required filled}) => DayCapsule(
                          filled
                              ? const DayMark.period()
                              : const DayMark.ordinary(),
                          label: '${i + 1}',
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
      ],
    ),
  );

  bool _in(int day) => switch (_range) {
    (:final from, :final to) =>
      day >= math.min(from, to) && day <= math.max(from, to),
    null => false,
  };
}
