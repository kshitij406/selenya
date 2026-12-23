// The new Calendar screen: one month of petals and a panel for the chosen day.
// ui/screens/calendar.dart gives it the stored data.
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/gestures.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/week.dart';
import 'buttons.dart';
import 'card.dart';
import 'chip_flow.dart';
import 'glyphs.dart';
import 'motion.dart';
import 'haptics.dart';
import 'petal.dart';
import 'summary_model.dart';
import 'summary_modes.dart';
import 'tappable.dart';
import 'tokens.dart';
import 'week_start.dart';

class CalendarScreen extends StatefulWidget {
  const CalendarScreen({
    super.key,
    required this.model,
    required this.onTogglePeriod,
    required this.onLogPeriod,
    required this.onLog,
    this.scroll,
    required this.onSafetyCheck,
    this.readOnly = false,
  });
  final SummaryModel model;

  /// Adds a period to a day, or takes it away.
  final ValueChanged<ISODate> onTogglePeriod;

  /// Adds a period to every day between two, from pressing and dragging.
  final ValueChanged<List<ISODate>> onLogPeriod;
  final ValueChanged<ISODate> onLog;
  final ScrollController? scroll;

  /// Opens Log with the safety questions open.
  final VoidCallback onSafetyCheck;

  /// On a phone that shows someone else's data.
  final bool readOnly;

  @override
  State<CalendarScreen> createState() => _CalendarScreenState();
}

/// Months from year 0, so they can be compared and stepped through.
int _monthOf(ISODate date) {
  final day = dateOf(date);
  return day.year * 12 + day.month - 1;
}

DateTime _start(int month) => DateTime(month ~/ 12, month % 12 + 1);

class _CalendarScreenState extends State<CalendarScreen> {
  static const _monthsBack = 60;
  static const _monthsAhead = 24;

  late ISODate _day = widget.model.today;
  late int _month = _monthOf(widget.model.today);

  /// The year is open to pick a month from.
  bool _picking = false;

  SummaryModel get _model => widget.model;

  /// The first and the latest day of a period being marked, in the order they
  /// were touched. Nothing is saved before Save.
  (ISODate, ISODate)? _marking;

  List<ISODate> get _marked {
    final (from, to) = _marking!;
    final first = from.compareTo(to) <= 0 ? from : to;
    return [
      for (var i = 0; i <= daysBetween(from, to).abs(); i++) addDays(first, i),
    ];
  }

  bool _isMarked(ISODate date) {
    if (_marking == null) return false;
    final marked = _marked;
    return date.compareTo(marked.first) >= 0 &&
        date.compareTo(marked.last) <= 0;
  }

  /// A period still to come cannot be logged.
  ISODate _notAfterToday(ISODate date) =>
      date.compareTo(_model.today) > 0 ? _model.today : date;

  void _startMarking(ISODate date) {
    Haptics.tick(context);
    final day = _notAfterToday(date);
    setState(() => _marking = (day, day));
  }

  void _markTo(ISODate date) {
    // The press began beside the days.
    if (_marking == null) return _startMarking(date);
    final (from, to) = _marking!;
    final day = _notAfterToday(date);
    if (day == to) return;
    Haptics.tick(context);
    setState(() => _marking = (from, day));
  }

  void _saveMarked() {
    final days = _marked;
    _model.plain ? Haptics.tick(context) : Haptics.periodLogged(context);
    setState(() {
      _day = days.last;
      _marking = null;
    });
    widget.onLogPeriod(days);
  }

  /// No estimates at all in a pregnancy and after one.
  bool get _estimates => !_model.plain && _model.model.goal != 'pregnancy';
  int get _thisMonth => _monthOf(_model.today);

  /// Five years back, or further when something was logged before that.
  int get _first => math.min(
    _thisMonth - _monthsBack,
    _monthOf(_model.firstLogged ?? _model.today),
  );
  int get _last => _thisMonth + _monthsAhead;
  String get _locale => Localizations.localeOf(context).toString();

  void _goTo(int month) =>
      setState(() => _month = month.clamp(_first, _last).toInt());

  void _today() => setState(() {
    _marking = null;
    _day = _model.today;
    _month = _thisMonth;
    _picking = false;
  });

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final start = _start(_month);
    final step = _picking ? 12 : 1;
    final unit = _picking ? 'year' : 'month';
    final soft = TypeScale.caption.copyWith(color: p.soft);
    Widget arrow(Glyph glyph, String label, int target, bool possible) =>
        RoundButton(
          glyph: glyph,
          label: label,
          iconSize: 20,
          color: p.card,
          onTap: possible ? () => _goTo(target) : null,
        );
    return DesignPage(
      scroll: widget.scroll,
      tab: 'calendar',
      smallTitle: _picking
          ? '${start.year}'
          : DateFormat.yMMMM(_locale).format(start),
      children: [
        PageHeader(
          above: _picking ? 'Choose a month' : '${start.year}',
          title: _picking
              ? '${start.year}'
              : DateFormat.LLLL(_locale).format(start),
          onTitle: () => setState(() => _picking = !_picking),
          titleHint: _picking ? 'Shows the month' : 'Shows the year',
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: Space.s8,
            children: [
              arrow(
                Glyphs.back,
                'Previous $unit',
                _month - step,
                _month > _first,
              ),
              arrow(Glyphs.next, 'Next $unit', _month + step, _month < _last),
            ],
          ),
        ),
        if (_model.plain) safetyRow(widget.onSafetyCheck),
        if (_picking) _year(start.year) else _monthCard(start),
        if (!_picking) _marking == null ? _dayCard() : _markingCard(),
        if (_estimates && _model.cycleStart != null)
          if (_model.model.forecast.fertileRange case final range?)
            Padding(
              padding: EdgeInsets.zero,
              child: Text(
                fertileRangeText(
                  range,
                  (date) => DateFormat.MMMd(_locale).format(dateOf(date)),
                ),
                textAlign: TextAlign.center,
                style: soft,
              ),
            ),
        if (_estimates)
          Padding(
            padding: EdgeInsets.zero,
            child: Text(
              'Fertility estimates must not be used as contraception.',
              textAlign: TextAlign.center,
              style: soft,
            ),
          ),
      ],
    );
  }

  /// The month's days in rows of seven. Null where another month has the day.
  List<List<ISODate?>> _weeks(DateTime start) {
    final lead = daysIntoWeek(start.weekday, weekStart(context));
    final count = DateTime(start.year, start.month + 1, 0).day;
    return [
      for (var first = 1 - lead; first <= count; first += 7)
        [
          for (var day = first; day < first + 7; day++)
            day < 1 || day > count
                ? null
                : isoDateOf(DateTime(start.year, start.month, day)),
        ],
    ];
  }

  Widget _monthCard(DateTime start) {
    final p = Palette.of(context);
    // 1 January 2024 was a Monday.
    final first = weekStart(context);
    return DesignCard(
      child: Column(
        spacing: Space.s4,
        children: [
          ExcludeSemantics(
            child: Row(
              children: [
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        DateFormat.E(_locale)
                            .format(DateTime(2024, 1, first + i)),
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(maxScaleFactor: 1.2),
                        style: TypeScale.label.copyWith(color: p.soft),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          MarkByDragging(
            enabled: !widget.readOnly,
            weeks: () => _weeks(start),
            onStart: _startMarking,
            onMove: _markTo,
            child: _MonthPager(
              month: _month,
              first: _first,
              last: _last,
              onMonth: (month) => setState(() => _month = month),
              rowsOf: (month) => _weeks(_start(month)).length,
              builder: (month) => Column(
                spacing: Space.s4,
                children: [
                  for (final week in _weeks(_start(month)))
                    SizedBox(
                      height: _MonthPager.row,
                      child: Row(
                        children: [
                          for (final date in week)
                            Expanded(
                              child: date == null
                                  ? const SizedBox()
                                  : _petal(date),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s4),
          _Legend(estimates: _estimates),
          if (_month != _thisMonth)
            PillButton(
              'Today',
              small: true,
              look: ButtonLook.plain,
              onTap: _today,
            ),
        ],
      ),
    );
  }

  Widget _petal(ISODate date) {
    final marked = _isMarked(date);
    final mark = marked ? const DayMark.period() : _model.markOf(date);
    return Tappable(
      label: [
        if (marked) 'marked',
        DateFormat.MMMMEEEEd(_locale).format(dateOf(date)),
        if (date == _model.today) 'today',
        mark.description,
      ].join(', '),
      selected: _marking == null && date == _day,
      focusRadius: Corner.round,
      onTap: () {
        if (_marking != null) return _markTo(date);
        Haptics.tick(context);
        setState(() => _day = date);
      },
      child: FillFromBottom(
        filled: mark.tone == Tone.period && !mark.estimate,
        builder: (_, {required filled}) => DayCapsule(
          // While it fills or drains, the day without its period.
          filled || mark.tone != Tone.period || mark.estimate
              ? (filled && (mark.tone != Tone.period || mark.estimate)
                    ? const DayMark.period()
                    : mark)
              : DayMark.ordinary(noted: mark.noted),
          label: '${dateOf(date).day}',
          selected: _marking == null && date == _day,
        ),
      ),
    );
  }

  Widget _markingCard() {
    final days = _marked;
    String name(ISODate date) => DateFormat.MMMEd(_locale).format(dateOf(date));
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s12,
        children: [
          Semantics(
            liveRegion: true,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.titleText,
              children: [
                Text(
                  days.length == 1
                      ? name(days.single)
                      : '${name(days.first)} to ${name(days.last)}',
                  style: TypeScale.cardTitle,
                ),
                Text(
                  days.length == 1
                      ? 'Drag or tap to the last day'
                      : '${days.length} days',
                  style: TypeScale.small.copyWith(
                    color: Palette.of(context).soft,
                  ),
                ),
              ],
            ),
          ),
          PillButton('Save period', onTap: _saveMarked),
          PillButton(
            'Cancel',
            look: ButtonLook.plain,
            small: true,
            onTap: () => setState(() => _marking = null),
          ),
        ],
      ),
    );
  }

  Widget _dayCard() {
    final p = Palette.of(context);
    final mark = _model.markOf(_day);
    final log = _model.logOf(_day);
    final logged = log?.flow != null;
    final cycleDay = _model.cycleDayOf(_day);
    final state = switch ((mark.tone, mark.estimate)) {
      (Tone.period, false) => 'Period logged',
      (Tone.period, true) => 'Period may start, estimate only',
      (Tone.fertile, _) => 'May be fertile, estimate only',
      (_, true) => 'No estimate',
      _ => 'No period logged',
    };
    final name = DateFormat.MMMEd(_locale).format(dateOf(_day));
    final tags = [
      for (final symptom in log?.symptoms ?? const <String>[])
        LoggedTag(
          label: symptom,
          glyph: Glyphs.symptoms[symptom] ?? Glyphs.info,
          tone: Tone.body,
        ),
      for (final mood in log?.moods ?? const <String>[])
        LoggedTag(
          label: mood,
          glyph: Glyphs.moods[mood] ?? Glyphs.good,
          tone: Tone.mood,
        ),
    ];
    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s12,
        children: [
          Row(
            spacing: Space.s12,
            children: [
              Expanded(
                child: Semantics(
                  liveRegion: true,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _day == _model.today ? 'Today, $name' : name,
                        style: TypeScale.cardTitle,
                      ),
                      Text(
                        '${cycleDay == null ? '' : 'Day $cycleDay. '}$state',
                        style: TypeScale.smallStrong.copyWith(
                          color: mark.tone == null
                              ? p.soft
                              : p.tone(mark.tone!).text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // A period still to come cannot be logged. One entered by mistake
              // can be taken away.
              if (!widget.readOnly &&
                  (logged || _day.compareTo(_model.today) <= 0))
                RoundButton(
                  glyph: Glyphs.drop,
                  label: logged
                      ? 'Remove period from this day'
                      : 'Log period on this day',
                  size: 52,
                  iconSize: 26,
                  look: logged ? ButtonLook.main : ButtonLook.tinted,
                  onTap: () {
                    _model.plain
                        ? Haptics.tick(context)
                        : logged
                        ? Haptics.empty(context)
                        : Haptics.periodLogged(context);
                    widget.onTogglePeriod(_day);
                  },
                ),
            ],
          ),
          if (tags.isNotEmpty)
            Wrap(spacing: Space.s8, runSpacing: Space.s8, children: tags),
          ChipFlow(
            children: [
              PillButton(
                widget.readOnly
                    ? 'See this day'
                    : log == null
                    ? 'Log this day'
                    : 'Edit this day',
                small: true,
                look: ButtonLook.plain,
                onTap: () => widget.onLog(_day),
              ),
              if (!widget.readOnly && _day.compareTo(_model.today) <= 0)
                PillButton(
                  'Mark a period',
                  small: true,
                  look: ButtonLook.plain,
                  onTap: () => _startMarking(_day),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _year(int year) => DesignCard(
    child: ChoiceGrid(
      columns: 3,
      minWidth: 90,
      children: [
        for (var month = year * 12; month < year * 12 + 12; month++)
          PillButton(
            DateFormat.LLL(_locale).format(_start(month)),
            small: true,
            look: month == _thisMonth ? ButtonLook.tinted : ButtonLook.plain,
            onTap: month < _first || month > _last
                ? null
                : () => setState(() {
                    _month = month;
                    _picking = false;
                  }),
          ),
      ],
    ),
  );
}

class _Legend extends StatelessWidget {
  const _Legend({required this.estimates});
  final bool estimates;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: Space.s16,
      runSpacing: Space.s8,
      children: [
        for (final (mark, label) in [
          (const DayMark.period(), 'Period'),
          if (estimates) ...const [
            (DayMark.expectedPeriod(), 'Expected'),
            (DayMark.fertile(), 'May be fertile'),
          ],
        ])
          Row(
            mainAxisSize: MainAxisSize.min,
            spacing: Space.s8,
            children: [
              DayCapsule(mark, width: 10, height: 18),
              Flexible(child: Text(label, style: TypeScale.label)),
            ],
          ),
      ],
    ),
  );
}

/// Pressing for a moment and then dragging marks the days under the finger.
/// Before that moment a movement turns the month or scrolls the page.
class MarkByDragging extends StatelessWidget {
  const MarkByDragging({
    super.key,
    required this.enabled,
    required this.weeks,
    required this.onStart,
    required this.onMove,
    required this.child,
  });
  final bool enabled;

  /// The height of a week. [Space.s4] lies between two.
  static const row = 62.0;

  /// The month in view.
  final List<List<ISODate?>> Function() weeks;
  final ValueChanged<ISODate> onStart;
  final ValueChanged<ISODate> onMove;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    if (!enabled) return child;
    ISODate? at(Offset point) {
      final width = context.size!.width;
      final rows = weeks();
      final week = point.dy ~/ (row + Space.s4);
      final column = point.dx ~/ (width / 7);
      return rows[week.clamp(0, rows.length - 1)][column.clamp(0, 6)];
    }

    return RawGestureDetector(
      excludeFromSemantics: true,
      gestures: {
        LongPressGestureRecognizer:
            GestureRecognizerFactoryWithHandlers<LongPressGestureRecognizer>(
              () => LongPressGestureRecognizer(
                duration: const Duration(milliseconds: 300),
              ),
              (press) => press
                ..onLongPressStart = (details) {
                  if (at(details.localPosition) case final date?) onStart(date);
                }
                ..onLongPressMoveUpdate = (details) {
                  if (at(details.localPosition) case final date?) onMove(date);
                },
            ),
      },
      child: child,
    );
  }
}

/// The months side by side. They follow the finger, and the card grows or
/// shrinks on the way to a month with another number of weeks.
class _MonthPager extends StatefulWidget {
  const _MonthPager({
    required this.month,
    required this.first,
    required this.last,
    required this.onMonth,
    required this.rowsOf,
    required this.builder,
  });
  final int month;
  final int first;
  final int last;
  final ValueChanged<int> onMonth;
  final int Function(int month) rowsOf;
  final Widget Function(int month) builder;

  static const row = MarkByDragging.row;

  @override
  State<_MonthPager> createState() => _MonthPagerState();
}

class _MonthPagerState extends State<_MonthPager> {
  late final _pages = PageController(initialPage: widget.month - widget.first);

  /// Where an arrow sent the pages. The months passed on the way do not count.
  int? _target;

  double _height(int month) {
    final rows = widget.rowsOf(month.clamp(widget.first, widget.last));
    return rows * _MonthPager.row + (rows - 1) * Space.s4;
  }

  @override
  void didUpdateWidget(_MonthPager old) {
    super.didUpdateWidget(old);
    final to = widget.month - widget.first;
    if (old.first == widget.first &&
        (old.month == widget.month ||
            to == (_target ?? _pages.page?.round()))) {
      return;
    }
    // More than a neighbour is too far to slide.
    final slides =
        old.first == widget.first &&
        !Motion.reduced(context) &&
        (to - _pages.page!).abs() <= 1.5;
    _target = to;
    // Moving the pages tells the calendar, which is still being built.
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      if (slides) {
        await _pages.animateToPage(
          to,
          duration: Motion.standard.settling,
          curve: Motion.easeOut,
        );
      } else {
        _pages.jumpToPage(to);
      }
      if (_target == to) _target = null;
    });
  }

  @override
  void dispose() {
    _pages.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _pages,
    builder: (context, pages) {
      final page = _pages.hasClients && _pages.position.hasContentDimensions
          ? _pages.page!
          : (widget.month - widget.first).toDouble();
      final before = page.floor();
      return SizedBox(
        height: lerpDouble(
          _height(widget.first + before),
          _height(widget.first + before + 1),
          page - before,
        ),
        child: ClipRect(clipper: const _Room(), child: pages),
      );
    },
    child: PageView.builder(
      controller: _pages,
      clipBehavior: Clip.none,
      itemCount: widget.last - widget.first + 1,
      onPageChanged: (page) {
        if (_target == null) widget.onMonth(widget.first + page);
      },
      itemBuilder: (_, page) => OverflowBox(
        alignment: Alignment.topCenter,
        minHeight: 0,
        maxHeight: double.infinity,
        child: widget.builder(widget.first + page),
      ),
    ),
  );
}

/// Lets the line round a chosen day go a little past the edge.
class _Room extends CustomClipper<Rect> {
  const _Room();
  @override
  Rect getClip(Size size) =>
      Rect.fromLTRB(-8, -4, size.width + 8, size.height + 4);
  @override
  bool shouldReclip(_Room old) => false;
}
