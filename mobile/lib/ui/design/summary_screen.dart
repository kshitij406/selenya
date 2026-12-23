// The Summary screen. It gets its data and actions from outside: from
// screens/summary.dart in the app and from made-up data in the gallery.
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/safety.dart';
import '../../domain/taxonomy.dart';
import '../../app/router.dart' show Routes;
import 'arrive.dart';
import 'buttons.dart';
import 'card.dart';
import 'cycle_ring.dart';
import 'glyphs.dart';
import 'info.dart';
import 'rows.dart';
import 'motion.dart';
import 'safety_check.dart';
import 'summary_model.dart';
import 'summary_modes.dart';
import 'tokens.dart';
import 'week_or_month.dart';
import 'week_strip.dart';

const disclaimerText =
    'Selenya is not a medical device. Predictions are estimates and are not contraception.';

class SummaryScreen extends StatefulWidget {
  const SummaryScreen({
    super.key,
    required this.model,
    required this.onTogglePeriod,
    required this.onLog,
    required this.onSettings,
    this.scroll,
    required this.onOpen,
    required this.onSafetyCheck,
    this.partnerLabel,
    this.onAnswer,
    this.onCloseQuestion,
    this.enters = false,
  });
  final SummaryModel model;

  /// Turns true when the opening hands over: the petals on the ring become the
  /// user's own days and the rest of the page rises into place.
  final bool enters;

  /// Logs a period for today, or takes it away again.
  final VoidCallback onTogglePeriod;
  final ValueChanged<ISODate> onLog;
  final VoidCallback onSettings;
  final ScrollController? scroll;

  /// Opens another page of the app, by its route.
  final ValueChanged<String> onOpen;

  /// Opens Log with the safety questions open.
  final VoidCallback onSafetyCheck;

  /// Whose data this phone shows, when it is not the user's own. Nothing can
  /// be logged then.
  final String? partnerLabel;

  /// Opens the question about contraception. Null when it is not to be asked.
  final VoidCallback? onAnswer;
  final VoidCallback? onCloseQuestion;

  @override
  State<SummaryScreen> createState() => _SummaryScreenState();
}

class _SummaryScreenState extends State<SummaryScreen>
    with SingleTickerProviderStateMixin {
  late int _day = widget.model.todayIndex;

  SummaryModel get _model => widget.model;

  /// The week over the ring, and whether it is open as a month.
  final _month = GlobalKey<WeekOrMonthState>();
  bool _monthOpen = false;

  /// At its end except while the page takes over from the opening.
  late final _entrance = AnimationController(
    vsync: this,
    duration: Motion.entry,
    value: widget.enters ? 0 : 1,
  );
  @override
  void initState() {
    super.initState();
    if (widget.enters) _enter();
  }

  void _enter() => _entrance.forward(from: 0);

  @override
  void dispose() {
    _entrance.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(SummaryScreen old) {
    super.didUpdateWidget(old);
    if (widget.enters && !old.enters) _enter();
    // Logging can start or remove a cycle, which gives every day a new number.
    if (old.model.cycleStart != _model.cycleStart ||
        old.model.today != _model.today) {
      _day = _model.todayIndex;
    } else {
      _day = _day.clamp(0, math.max(0, _model.days.length - 1));
    }
  }

  String get _locale => Localizations.localeOf(context).toString();
  String _short(ISODate date) => formatShort(date, _locale);

  @override
  Widget build(BuildContext context) => PullToMonth(
    month: _month,
    child: DesignPage(
      scroll: widget.scroll,
      smallTitle: 'Summary',
      children: Arrive.each(_entrance, [
        PageHeader(
          above: DateFormat.MMMMEEEEd(_locale).format(dateOf(_model.today)),
          title: 'Summary',
          trailing: RoundButton(
            glyph: Glyphs.settings,
            label: 'Settings',
            color: Palette.of(context).card,
            onTap: widget.onSettings,
          ),
        ),
        if (widget.partnerLabel case final label?) partnerNotice(label),
        if (_model.model.safety.urgency != SafetyUrgency.none)
          SafetyNotice(_model.model.safety),
        if (_model.ended case final ended?)
          ...pregnancyEndedCards(
            ended,
            onSafetyCheck: widget.onSafetyCheck,
            onLog: () => widget.onLog(_model.today),
            onSettings: widget.onSettings,
          )
        else ...[
          if (_goal == 'pregnancy')
            ...pregnancyCards(
              context,
              _model,
              readOnly: _readOnly,
              onOpen: widget.onOpen,
              onLog: () => widget.onLog(_model.today),
              onSettings: widget.onSettings,
            )
          else
            ..._cycleCards(),
          libraryCard(widget.onOpen),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Space.s12),
            child: Text(
              disclaimerText,
              textAlign: TextAlign.center,
              style: TypeScale.caption.copyWith(
                color: Palette.of(context).soft,
              ),
            ),
          ),
        ],
      ]),
    ),
  );

  String get _goal => _model.model.goal;
  bool get _readOnly => widget.partnerLabel != null;

  List<Widget> _cycleCards() => [
    _cycle(),
    if (_model.cycleStart == null && _model.model.paused) _paused(),
    if (widget.onAnswer != null) _question(),
    if (_model.daysLate > 0) _late(),
    if (_goal == 'ttc') tryingCard(widget.onOpen),
    if (_goal == 'peri') periCard(_model.model.periScore, widget.onOpen),
    ...switch ((_fertile(), _lastPeriod())) {
      (final fertile?, final last?) => [CardPair(fertile, last)],
      (final fertile, final last) => [?fertile, ?last],
    },
    if (_model.highlights.isNotEmpty) ...[
      const SectionTitle('Highlights'),
      for (final highlight in _model.highlights) _HighlightCard(highlight),
    ],
    if (_model.periodWindow != null)
      SectionTitle.explained(
        'Your estimates',
        info: _basis(),
        child: _estimates(),
      ),
    const SectionTitle('Read more'),
    readingCard(_model.model, widget.onOpen),
  ];

  /// The opening becomes its ring, so it does not rise like the other cards.
  Widget _cycle() => Arrive.itself(_cycleCard());

  Widget _cycleCard() {
    final entrance = _entrance;
    final known = _model.cycleStart != null;
    final selected = known ? _model.dateAt(_day) : _model.today;
    return DesignCard(
      reveal: entrance.drive(Arrive.fade(0)),
      title: 'Cycle',
      glyph: Glyphs.flow,
      tone: Tone.period,
      // Why the ring is empty although periods were logged.
      info: !known && !_model.model.paused && _model.model.diagnostics.stale
          ? Info(_model.model.startNotice.title, _model.model.startNotice.body)
          : null,
      onTrailing: () => _month.currentState?.toggle(),
      trailingOpen: _monthOpen,
      trailingLabel: _monthOpen ? 'Show the week' : 'Show the month',
      trailing: _monthOpen
          ? DateFormat.MMMM(_locale).format(dateOf(selected))
          : !known
          ? 'Month'
          : selected == _model.today
          ? 'Day ${_day + 1}'
          : DateFormat.MMMEd(_locale).format(dateOf(selected)),
      child: Column(
        children: [
          Arrive(
            entrance: entrance,
            index: 1,
            child: WeekOrMonth(
              key: _month,
              onOpen: (open) => setState(() => _monthOpen = open),
              strip: WeekStrip(
                selected: selected,
                markOf: _model.markOf,
                first: known ? _model.cycleStart : null,
                last: known ? _model.dateAt(_model.days.length - 1) : null,
                onSelected: (date) => setState(
                  () => _day = daysBetween(_model.cycleStart!, date),
                ),
              ),
            ),
          ),
          const SizedBox(height: Space.s8),
          RingHero(
            child: CycleRing(
              days: _model.days,
              slots: _model.slots,
              selected: known ? _day : 0,
              today: known ? _model.todayIndex : null,
              onSelected: (day) => setState(() => _day = day),
              dateOf: (day) =>
                  DateFormat.MMMMd(_locale).format(dateOf(_model.dateAt(day))),
              centre: CrossFade(
                id: '${known ? _model.answer(_day, _short).top : null}',
                child: ringCentre(_model, _day, _short),
              ),
              entrance: entrance,
            ),
          ),
          if (!_readOnly) const SizedBox(height: Space.s12),
          if (!_readOnly)
            Arrive(
              entrance: entrance,
              index: 2,
              child: LiquidButton(
                filled: _model.loggedToday,
                label: 'Log period',
                filledLabel: 'Period logged',
                onTap: () {
                  setState(() => _day = _model.todayIndex);
                  widget.onTogglePeriod();
                },
              ),
            ),
        ],
      ),
    );
  }

  /// Why nothing is estimated, and what starts it again.
  Widget _paused() {
    final notice = NoticeCard(
      title: _model.model.startNotice.title,
      text: _model.model.startNotice.body,
      glyph: Glyphs.calendar,
    );
    if (_readOnly || _model.model.forecast.pause?.code != 'method-unclear') {
      return notice;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.gap,
      children: [
        notice,
        PillButton(
          'Open Medicine',
          look: ButtonLook.dark,
          onTap: () => widget.onOpen(Routes.contraception),
        ),
      ],
    );
  }

  Widget _question() => DesignCard(
    title: 'Do you use contraception?',
    glyph: Glyphs.contraception,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s12,
      children: [
        const Text(
          'Selenya hides fertile days until it knows. Some methods also change '
          'when periods come.',
        ),
        PillButton('Answer', look: ButtonLook.dark, onTap: widget.onAnswer),
        PillButton(
          'Close this question',
          look: ButtonLook.plain,
          onTap: widget.onCloseQuestion,
        ),
      ],
    ),
  );

  Widget _late() {
    final days = _model.daysLate;
    return NoticeCard(
      title: 'A late estimate is not a diagnosis',
      text:
          'This date is $days ${days == 1 ? 'day' : 'days'} beyond the upper end of the displayed estimate. '
          'Cycles shift for many reasons. If pregnancy is possible, follow your test instructions.',
    );
  }

  /// "21–27" and "Dec", or the whole of "28 Dec–3 Jan".
  (String, String?) _range(DateWindow window) {
    final start = dateOf(window.start), end = dateOf(window.end);
    final month = DateFormat.MMM(_locale);
    return start.month == end.month
        ? (
            start == end ? '${start.day}' : '${start.day}–${end.day}',
            month.format(start),
          )
        : ('${_short(window.start)}–${_short(window.end)}', null);
  }

  /// The days, or why there are none. Null while there is nothing to say.
  Widget? _fertile() {
    final window = _model.namedFertile;
    final pause = _model.model.forecast.pause;
    if (window == null && (pause == null || _model.starts.isEmpty)) return null;
    final range = _model.model.forecast.fertileRange;
    final (value, unit) = window == null
        ? (_model.model.paused ? 'Paused' : 'Hidden', null)
        : _range(window);
    return DesignCard(
      title: 'Fertile days',
      glyph: Glyphs.fertile,
      tone: Tone.fertile,
      child: BigNumber(
        value,
        unit: unit,
        size: window != null && unit == null ? 22 : 28,
        note: window == null
            ? (_model.model.paused
                  ? 'No estimate for now'
                  : switch (pause!.code) {
                      'sterilization' => 'Sterilization',
                      'method-unanswered' => 'Contraception not answered',
                      'method-private' => 'You chose not to say',
                      _ => 'Hormonal contraception',
                    })
            : _model.learning
            ? 'Still learning your cycle'
            : range == null
            ? 'Estimate only'
            : 'Could be ${[_range(range).$1, ?_range(range).$2].join(' ')}',
      ),
    );
  }

  Widget? _lastPeriod() {
    final period = _model.lastPeriod;
    if (period == null) return null;
    final days = daysBetween(period.start, period.end) + 1;
    return DesignCard(
      title: 'Last period',
      glyph: Glyphs.flow,
      tone: Tone.period,
      child: BigNumber(
        '$days',
        unit: days == 1 ? 'day' : 'days',
        note: days == 1 ? _short(period.start) : _span(period),
      ),
    );
  }

  String _span(DateWindow window) =>
      '${_short(window.start)} to ${_short(window.end)}';

  /// What the estimate rests on.
  Info _basis() => Info(
    'How this is estimated',
    [
      '${_model.model.predictionBasis}.',
      for (final reason in _model.model.context.reasons) reason.message,
    ].join('\n\n'),
  );

  Widget _estimates() {
    final (days, month) = _range(_model.periodWindow!);
    return RowsCard(
      rows: [
        CardRow(
          title: 'Period estimate ${[days, ?month].join(' ')}',
          rolls: true,
          // A caution about the estimate itself stays in view.
          text:
              _model.model.forecast.pause?.message ??
              _model.model.predictionBasis,
          glyph: Glyphs.calendar,
          onTap: () =>
              widget.onOpen(_goal == 'ttc' ? Routes.ttc : Routes.cycleLength),
        ),
      ],
    );
  }
}

/// The words in the middle of the ring for the day at [index].
RingCentre ringCentre(
  SummaryModel summary,
  int index,
  String Function(ISODate) short,
) {
  if (summary.cycleStart == null) {
    return summary.model.paused
        ? const RingCentre(top: 'Estimates are', value: 'Paused', unit: '')
        : summary.model.diagnostics.stale
        ? const RingCentre(
            top: 'Estimates are',
            value: 'Paused',
            unit: 'log your last period',
          )
        : const RingCentre(
            top: 'Log your first',
            value: 'period',
            unit: 'to start the ring',
          );
  }
  final answer = summary.answer(index, short);
  return RingCentre(
    top: answer.top,
    value: answer.value,
    unit: answer.unit,
    note: answer.note == DayNote.none ? null : answer.note.text,
    tone: switch (answer.note) {
      DayNote.fertile => Tone.fertile,
      DayNote.symptoms => Tone.body,
      _ => Tone.period,
    },
  );
}

class _HighlightCard extends StatelessWidget {
  const _HighlightCard(this.highlight);
  final Highlight highlight;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final signal = highlight.pattern.signal;
    final tone = moods.contains(signal) ? Tone.mood : Tone.body;
    final evidence = highlight.pattern.evidence;
    final counts = highlight.perDay;
    final peak = math.max(3, counts.fold(0, math.max));
    final ends = TypeScale.caption.copyWith(color: p.soft);
    return DesignCard(
      title: signal,
      glyph: Glyphs.moods[signal] ?? Glyphs.symptoms[signal] ?? Glyphs.info,
      tone: tone,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(highlight.pattern.title, style: TypeScale.heading),
          const SizedBox(height: Space.titleText),
          Text(
            '${evidence.occurrences} complete check-ins in '
            '${evidence.cyclesObserved} cycles. Association only.',
            style: TypeScale.small.copyWith(color: p.soft),
          ),
          const SizedBox(height: Space.s12),
          ExcludeSemantics(
            child: SizedBox(
              height: 46,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  for (final count in counts)
                    Expanded(
                      child: Center(
                        heightFactor: 1,
                        child: FractionallySizedBox(
                          widthFactor: 0.64,
                          child: Container(
                            height: 7 + 37.5 * count / peak,
                            decoration: BoxDecoration(
                              color: count == 0 ? p.idle : p.tone(tone).fill,
                              borderRadius: BorderRadius.circular(Corner.round),
                            ),
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          const SizedBox(height: Space.s8),
          ExcludeSemantics(
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text('Day 1', style: ends),
                Text('Day ${counts.length}', style: ends),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
