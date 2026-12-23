// One live example of each interaction, for the Feel lab. Made-up data only.
import 'dart:math' as math;

import 'package:material_ui/material_ui.dart';

import '../../domain/engine/cycle.dart' show ISODate, addDays, daysBetween;
import '../design/arrive.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/closing_rows.dart';
import '../design/day_strip.dart';
import '../design/glyphs.dart';
import '../design/grow_route.dart';
import '../design/info.dart';
import '../design/note.dart';
import '../design/petal_chart.dart';
import '../design/rows.dart';
import '../design/sheet_route.dart';
import '../design/strength_slider.dart';
import '../design/week_or_month.dart';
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
import 'setup/frame.dart';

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
    7,
    'A card grows into its page',
    'Tap the row, then go back.',
    (context) => RowsCard(
      rows: [
        CardRow(
          title: 'Open a page',
          glyph: Glyphs.article,
          onTap: () => Navigator.of(context).push(
            GrowRoute<void>(
              builder: (_) => const SubScreen(
                title: 'A page',
                children: [DesignCard(child: Text('It goes back to its row.'))],
              ),
            ),
          ),
        ),
      ],
    ),
  ),
  FeelExample(
    8,
    'A sheet with two heights',
    'Drag its top up and down, flick it away, or tap beside its buttons.',
    (context) => PillButton(
      'Open a sheet',
      look: ButtonLook.dark,
      onTap: () => _openSheet(context),
    ),
  ),
  FeelExample(
    9,
    'Symptom and strength',
    'Tap the symptom, then drag along the slider or tap a stop.',
    (_) => _Held(
      Strength.off,
      (strength, set) => Column(
        children: [
          StrengthPetal(
            label: 'Example',
            glyph: Glyphs.cramps,
            strength: strength,
            onChanged: set,
          ),
          Closing(
            open: strength != Strength.off,
            child: StrengthSlider(
              name: 'Example',
              strength: strength,
              onChanged: set,
            ),
          ),
        ],
      ),
    ),
  ),
  FeelExample(
    10,
    'Reading a chart',
    'Drag along it, or tap a petal.',
    (_) => _Held<int?>(
      null,
      (at, set) => PetalChart(
        tone: Tone.period,
        selected: at,
        onSelect: set,
        petals: [
          for (final (index, days) in const [27, 29, 28, 31, 26, 28].indexed)
            ChartPetal(
              value: days,
              label: '${index + 1}',
              description: 'Made-up cycle ${index + 1}, $days days',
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
  FeelExample(
    12,
    'Cards come in',
    'Tap the button. In the app this is once for each tab.',
    (_) => const _Again(_cards),
  ),
  FeelExample(
    13,
    'A petal fills outwards',
    'Tap the button.',
    (_) => _Held(
      false,
      (on, set) => Column(
        spacing: Space.s12,
        children: [
          CycleRing(
            days: [
              for (final (index, day) in _cycle.indexed)
                on && index == _today ? const DayMark.period() : day,
            ],
            selected: _today,
            today: _today,
            onSelected: (_) {},
            dateOf: (day) => addDays(_start, day),
            centre: const RingCentre(top: 'Day', value: '13', unit: 'made up'),
          ),
          PillButton(
            on ? 'Take the day away' : 'Add a day',
            small: true,
            look: ButtonLook.plain,
            onTap: () => set(!on),
          ),
        ],
      ),
    ),
  ),
  FeelExample(
    14,
    'The plus turns into a sheet',
    'Tap it, then close the sheet.',
    (context) => RoundButton(
      glyph: Glyphs.plus,
      label: 'Open a sheet from the plus',
      look: ButtonLook.main,
      size: 60,
      iconSize: 28,
      onTap: () => _openSheet(context),
    ),
  ),
  FeelExample(
    15,
    'Switch and tick',
    'Hold the switch for a moment. Tap the choices.',
    (_) => _Held(
      (on: false, choice: 0),
      (value, set) => RowsCard(
        rows: [
          SwitchRow(
            title: 'A switch',
            glyph: Glyphs.settings,
            on: value.on,
            onChanged: (on) => set((on: on, choice: value.choice)),
          ),
          for (var i = 0; i < 2; i++)
            CheckRow(
              title: i == 0 ? 'First choice' : 'Second choice',
              selected: value.choice == i,
              onTap: () => set((on: value.on, choice: i)),
            ),
        ],
      ),
    ),
  ),
  FeelExample(
    16,
    'Setup tiles',
    'Tap a tile. The chosen one lifts and the others dim.',
    (_) => _Held<int?>(
      null,
      (at, set) => Column(
        spacing: Space.s8,
        children: [
          for (var i = 0; i < 3; i++)
            GoalTile(
              'Answer ${i + 1}',
              glyph: [Glyphs.flow, Glyphs.fertile, Glyphs.good][i],
              selected: at == i,
              dimmed: at != null && at != i,
              onTap: () => set(i),
            ),
        ],
      ),
    ),
  ),
  FeelExample(
    17,
    'An explanation',
    'Tap the button. Close it with a flick down or the button.',
    (_) => const InfoButton(
      Info('An explanation', 'It grows from the button and goes back to it.'),
      round: true,
    ),
  ),
  FeelExample(
    18,
    'Deleting',
    'Tap a row to delete it, then tap Undo.',
    (context) => _Held(
      const [1, 2, 3],
      (items, set) => ClosingRows(
        items: items,
        idOf: (item) => item,
        builder: (item) => CardRow(
          title: 'Row $item',
          glyph: Glyphs.delete,
          onTap: () {
            Haptics.warning(context);
            set([...items]..remove(item));
            showNote(context, 'Row deleted.', onUndo: () => set(items));
          },
        ),
      ),
    ),
  ),
  FeelExample(
    19,
    'PIN dots',
    'Tap to enter digits.',
    (_) => _Held(
      0,
      (count, set) => Column(
        spacing: Space.s12,
        children: [
          CodePetals(filled: count, of: 4),
          PillButton(
            count == 4 ? 'Start again' : 'Enter a digit',
            small: true,
            look: ButtonLook.plain,
            onTap: () => set((count + 1) % 5),
          ),
        ],
      ),
    ),
  ),
  FeelExample(
    20,
    'An estimate changes',
    'Tap the button. The dates roll to the new ones.',
    (_) => _Held(
      21,
      (day, set) => Column(
        spacing: Space.s12,
        children: [
          CardRow(
            title: 'Made-up estimate $day–${day + 6} Jan',
            glyph: Glyphs.calendar,
            rolls: true,
          ),
          PillButton(
            'Log something',
            small: true,
            look: ButtonLook.plain,
            onTap: () => set(day == 21 ? 18 : 21),
          ),
        ],
      ),
    ),
  ),
  FeelExample(
    21,
    'Week into month',
    'Tap the button, and push the month up to close it. On Summary you can '
        'also pull the page down.',
    (_) => const _Stretch(),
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

void _openSheet(BuildContext context) => Navigator.of(context).push(
  SheetRoute<void>(
    builder: (context) => Scaffold(
      body: DesignPage(
        headerTop: Space.s16 - SheetHandle.barHeight(context),
        header: SheetHandle(
          asks: false,
          onClose: () async => Navigator.of(context).pop(),
          child: Row(
            children: [
              RoundButton(
                glyph: Glyphs.close,
                label: 'Close',
                iconSize: 18,
                color: Palette.of(context).card,
                onTap: () => Navigator.of(context).pop(),
              ),
              Expanded(
                child: Text(
                  'A sheet',
                  textAlign: TextAlign.center,
                  style: TypeScale.heading,
                ),
              ),
              const SizedBox(width: Space.smallButton),
            ],
          ),
        ),
        children: [
          for (var i = 1; i < 8; i++) DesignCard(child: Text('Example $i')),
        ],
      ),
    ),
  ),
);

const _cards = Column(
  spacing: Space.s8,
  children: [
    DesignCard(
      child: SizedBox(width: double.infinity, child: Text('One')),
    ),
    DesignCard(
      child: SizedBox(width: double.infinity, child: Text('Two')),
    ),
    DesignCard(
      child: SizedBox(width: double.infinity, child: Text('Three')),
    ),
  ],
);

/// Lets [cards] come in again with each tap.
class _Again extends StatefulWidget {
  const _Again(this.cards);
  final Column cards;
  @override
  State<_Again> createState() => _AgainState();
}

class _AgainState extends State<_Again> with SingleTickerProviderStateMixin {
  late final _entrance = AnimationController(
    vsync: this,
    duration: Motion.entry,
    value: 1,
  );

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    spacing: Space.s12,
    children: [
      ...Arrive.each(_entrance, widget.cards.children),
      PillButton(
        'Again',
        small: true,
        look: ButtonLook.plain,
        onTap: () => Motion.reduced(context)
            ? _entrance.value = 1
            : _entrance.forward(from: 0),
      ),
    ],
  );
}

class _Stretch extends StatefulWidget {
  const _Stretch();
  @override
  State<_Stretch> createState() => _StretchState();
}

class _StretchState extends State<_Stretch> {
  final _month = GlobalKey<WeekOrMonthState>();
  ISODate _day = addDays(_start, _today);
  bool _open = false;

  @override
  Widget build(BuildContext context) => Column(
    spacing: Space.s12,
    children: [
      WeekOrMonth(
        key: _month,
        onOpen: (open) => setState(() => _open = open),
        strip: WeekStrip(
          selected: _day,
          first: _start,
          last: addDays(_start, _cycle.length - 1),
          markOf: (date) {
            final day = daysBetween(_start, date);
            return day < 0 || day >= _cycle.length
                ? const DayMark.upcoming()
                : _cycle[day];
          },
          onSelected: (date) => setState(() => _day = date),
        ),
      ),
      PillButton(
        _open ? 'Show the week' : 'Show the month',
        small: true,
        look: ButtonLook.plain,
        onTap: () => _month.currentState?.toggle(),
      ),
    ],
  );
}
