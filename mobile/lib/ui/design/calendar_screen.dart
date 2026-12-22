// The new Calendar screen: one month of petals and a panel for the chosen day.
// Only used by the gallery until it replaces the current calendar.
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import 'buttons.dart';
import 'card.dart';
import 'floating_tab_bar.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'petal.dart';
import 'summary_model.dart';
import 'summary_modes.dart';
import 'tappable.dart';
import 'tokens.dart';

class NewCalendarScreen extends StatefulWidget {
  const NewCalendarScreen({
    super.key,
    required this.model,
    required this.onTogglePeriod,
    required this.onLog,
    required this.onTab,
    required this.onSafetyCheck,
    this.readOnly = false,
  });
  final SummaryModel model;

  /// Adds a period to a day, or takes it away.
  final ValueChanged<ISODate> onTogglePeriod;
  final ValueChanged<ISODate> onLog;
  final ValueChanged<MainTab> onTab;

  /// Opens Log with the safety questions open.
  final VoidCallback onSafetyCheck;

  /// On a phone that shows someone else's data.
  final bool readOnly;

  @override
  State<NewCalendarScreen> createState() => _NewCalendarScreenState();
}

/// Months from year 0, so they can be compared and stepped through.
int _monthOf(ISODate date) {
  final day = dateOf(date);
  return day.year * 12 + day.month - 1;
}

DateTime _start(int month) => DateTime(month ~/ 12, month % 12 + 1);

class _NewCalendarScreenState extends State<NewCalendarScreen> {
  static const _monthsBack = 60;
  static const _monthsAhead = 24;

  late ISODate _day = widget.model.today;
  late int _month = _monthOf(widget.model.today);

  /// The year is open to pick a month from.
  bool _picking = false;

  SummaryModel get _model => widget.model;

  /// No estimates at all in a pregnancy and after one.
  bool get _estimates => !_model.plain && _model.model.goal != 'pregnancy';
  int get _thisMonth => _monthOf(_model.today);
  int get _first => _thisMonth - _monthsBack;
  int get _last => _thisMonth + _monthsAhead;
  String get _locale => Localizations.localeOf(context).toString();

  void _goTo(int month) =>
      setState(() => _month = month.clamp(_first, _last).toInt());

  void _today() => setState(() {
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
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DesignPage(
              bottomSpace: 112,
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
                    spacing: 8,
                    children: [
                      arrow(
                        Glyphs.back,
                        'Previous $unit',
                        _month - step,
                        _month > _first,
                      ),
                      arrow(
                        Glyphs.next,
                        'Next $unit',
                        _month + step,
                        _month < _last,
                      ),
                    ],
                  ),
                ),
                if (_model.plain) safetyRow(widget.onSafetyCheck),
                if (_picking) _year(start.year) else _monthCard(start),
                if (!_picking) _dayCard(),
                if (_estimates)
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: Text(
                      'Fertility estimates must not be used as contraception.',
                      textAlign: TextAlign.center,
                      style: soft,
                    ),
                  ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: FloatingTabBar(
              active: MainTab.calendar,
              logLabel: widget.readOnly ? 'See today’s log' : 'Log today',
              onSelect: widget.onTab,
              onLog: () => widget.onLog(_model.today),
            ),
          ),
        ],
      ),
    );
  }

  Widget _monthCard(DateTime start) {
    final p = Palette.of(context);
    final lead = start.weekday - 1;
    final count = DateTime(start.year, start.month + 1, 0).day;
    final monday = DateTime(2024);
    return DesignCard(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 14),
      child: Column(
        spacing: 5,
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
                            .format(monday.add(Duration(days: i))),
                        textScaler: MediaQuery.textScalerOf(context)
                            .clamp(maxScaleFactor: 1.2),
                        style: TypeScale.caption.copyWith(
                          fontWeight: FontWeight.w600,
                          color: p.soft,
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          for (var first = 1 - lead; first <= count; first += 7)
            SizedBox(
              height: 62,
              child: Row(
                children: [
                  for (var day = first; day < first + 7; day++)
                    Expanded(
                      child: day < 1 || day > count
                          ? const SizedBox()
                          : _petal(
                              isoDateOf(DateTime(start.year, start.month, day)),
                            ),
                    ),
                ],
              ),
            ),
          const SizedBox(height: 3),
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
    final mark = _model.markOf(date);
    return Tappable(
      label: [
        DateFormat.MMMMEEEEd(_locale).format(dateOf(date)),
        if (date == _model.today) 'today',
        mark.description,
      ].join(', '),
      selected: date == _day,
      focusRadius: 20,
      onTap: () {
        Haptics.tick();
        setState(() => _day = date);
      },
      child: DayCapsule(
        mark,
        label: '${dateOf(date).day}',
        selected: date == _day,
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
        spacing: 12,
        children: [
          Row(
            spacing: 12,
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
                        style: TypeScale.small.copyWith(
                          fontWeight: FontWeight.w600,
                          color: mark.tone == null
                              ? p.soft
                              : p.tone(mark.tone!).text,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              if (!widget.readOnly)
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
                        ? Haptics.tick()
                        : logged
                        ? Haptics.empty()
                        : Haptics.periodLogged();
                    widget.onTogglePeriod(_day);
                  },
                ),
            ],
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ...tags,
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
      spacing: 18,
      runSpacing: 6,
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
            spacing: 6,
            children: [
              DayCapsule(mark, width: 10, height: 18),
              Flexible(child: Text(label, style: TypeScale.label)),
            ],
          ),
      ],
    ),
  );
}
