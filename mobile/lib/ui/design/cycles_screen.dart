// The new Cycles screen: length, history and what repeats.
// ui/screens/cycles.dart gives it the stored data.
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart' show Routes;
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/safety.dart';
import '../../domain/engine/stats.dart';
import '../../domain/taxonomy.dart';
import '../components/safety_banner.dart';
import 'card.dart';
import 'glyphs.dart';
import 'motion.dart';
import 'history_row.dart';
import 'petal.dart';
import 'rows.dart';
import 'summary_model.dart';
import 'summary_modes.dart';
import 'tokens.dart';

class CyclesScreen extends StatelessWidget {
  const CyclesScreen({
    super.key,
    required this.model,
    required this.onOpen,
    required this.onLog,
    this.scroll,
    required this.onSafetyCheck,
    this.onPattern,
    this.contraception,
    this.readOnly = false,
  });
  final SummaryModel model;
  final ValueChanged<String> onOpen;
  final ValueChanged<ISODate> onLog;
  final ScrollController? scroll;

  /// Opens Log with the safety questions open.
  final VoidCallback onSafetyCheck;
  final bool readOnly;

  /// Opens the page that says why a pattern appeared.
  final ValueChanged<PatternInsight>? onPattern;

  /// The methods used lately, in words.
  final String? contraception;

  static const _window = 6;

  @override
  Widget build(BuildContext context) {
    final cycles = model.cycles.reversed.take(_window).toList();
    return DesignPage(
      scroll: scroll,
      children: [
        PageHeader(
          above: switch (cycles.length) {
            _ when model.plain => 'Your history',
            0 => 'Your history',
            1 => 'Last cycle',
            final count => 'Last $count cycles',
          },
          title: 'Cycles',
        ),
        ?_safetyNotice(context),
        if (model.plain) ...[
          safetyRow(onSafetyCheck),
          _BleedingCard(model.bleeding.take(_window).toList()),
        ] else ...[
          if (cycles.isEmpty)
            const NoticeCard(
              title: 'No completed cycle yet',
              text: 'Two period starts create the first cycle-length observation.',
              glyph: Glyphs.cycles,
            )
          else
            _LengthCard(
              statistics: cycleLengthStatistics([
                for (final cycle in model.cycles) cycle.length,
              ], _window),
              cycles: cycles.reversed.toList(),
              onMore: () => onOpen(Routes.cycleLength),
            ),
          if (contraception != null)
            NoticeCard(
              title: 'Contraception',
              text: contraception!,
              glyph: Glyphs.contraception,
            ),
          if (model.starts.isNotEmpty)
            _HistoryCard(model: model, cycles: cycles),
          _repeats(),
        ],
        DesignCard(
          title: 'More',
          child: Column(
            children: [
              // All but the last are about averages and patterns.
              if (!model.plain) ...[
                if (cycles.isEmpty)
                  _row(
                    'Cycle length',
                    Glyphs.cycles,
                    Routes.cycleLength,
                    Tone.period,
                  ),
                _row('Bleeding', Glyphs.drop, Routes.bleeding, Tone.period),
                _row('Symptoms', Glyphs.cramps, Routes.symptoms, Tone.body),
                _row(
                  'Symptoms by phase',
                  Glyphs.graphs,
                  Routes.symptomsByPhase,
                  Tone.body,
                ),
                _row(
                  'Temperature',
                  Glyphs.temperature,
                  Routes.temperature,
                  Tone.fertile,
                ),
                _row(
                  'Ovulation tests',
                  Glyphs.test,
                  Routes.ovulationTests,
                  Tone.fertile,
                ),
                _row('Data completeness', Glyphs.done, Routes.completeness),
              ],
              _row('Doctor summary', Glyphs.care, Routes.doctorReport),
            ],
          ),
        ),
        if (!model.plain)
          const DesignCard(
            padding: EdgeInsets.fromLTRB(14, 2, 14, 4),
            child: TextRow(
              title: 'How this is counted',
              text:
                  'Cycle statistics use completed cycles. Symptom-phase '
                  'comparisons use only check-ins explicitly marked complete. '
                  'Missing days are never filled in or treated as '
                  'symptom-free. Associations describe your logs; they do not '
                  'establish a cause or diagnose a condition. Bring the '
                  'original dates and details, not only this summary, to a '
                  'healthcare appointment.',
            ),
          ),
      ],
    );
  }

  Widget _row(String title, Glyph glyph, String route, [Tone? tone]) => CardRow(
    title: title,
    glyph: glyph,
    tone: tone,
    onTap: () => onOpen(route),
  );

  /// The days in the last 90 whose safety answers asked for care.
  Widget? _safetyNotice(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final flagged = <(ISODate, SafetyTriageResult)>[];
    for (var back = 0; back < 90; back++) {
      final date = addDays(model.today, -back);
      final answers = model.logOf(date)?.safetyCheckIn;
      if (answers == null) continue;
      final result = evaluateSafetyTriage(buildSafetyTriageInput(answers));
      if (result.urgency != SafetyUrgency.none) flagged.add((date, result));
    }
    if (flagged.isEmpty) return null;
    var highest = flagged.first.$2;
    for (final (_, result) in flagged) {
      if (result.urgency.index > highest.urgency.index) highest = result;
    }
    return SafetyBanner(
      highest,
      detailLines: [
        for (final (date, result) in flagged)
          '${DateFormat.MMMd(locale).format(dateOf(date))}: '
              '${result.headline}',
      ],
    );
  }

  /// One row for each signal, and only what the pattern rules support.
  Widget _repeats() {
    final patterns = <String, PatternInsight>{};
    for (final pattern in model.model.patterns) {
      if (pattern.kind != PatternKind.coOccurrence) {
        patterns.putIfAbsent(pattern.signal, () => pattern);
      }
    }
    return DesignCard(
      title: 'What repeats',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (patterns.isEmpty)
            const Text(
              'Patterns need at least three entries across two completed cycles. Selenya does not turn one unusual day into a conclusion.',
            ),
          for (final (index, pattern) in patterns.values.take(4).indexed) ...[
            if (index > 0) const _Line(),
            CardRow(
              title: pattern.title,
              text:
                  '${pattern.evidence.occurrences} complete check-ins in '
                  '${pattern.evidence.cyclesObserved} cycles. '
                  'Association only.',
              glyph:
                  Glyphs.moods[pattern.signal] ??
                  Glyphs.symptoms[pattern.signal] ??
                  Glyphs.info,
              tone: moods.contains(pattern.signal) ? Tone.mood : Tone.body,
              onTap: () => onPattern == null
                  ? onOpen(Routes.repeats)
                  : onPattern!(pattern),
            ),
          ],
          const _Line(),
          _row('All patterns', Glyphs.cycles, Routes.repeats),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  const _Line();

  @override
  Widget build(BuildContext context) =>
      Divider(height: 1, thickness: 1, color: Palette.of(context).line);
}

class _LengthCard extends StatelessWidget {
  const _LengthCard({
    required this.statistics,
    required this.cycles,
    required this.onMore,
  });
  final VoidCallback onMore;
  final CycleWindowStatistics statistics;

  /// The oldest first.
  final List<CompletedCycle> cycles;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final short = statistics.shortestDays!, long = statistics.longestDays!;
    // Small changes stay small, and long cycles still fit.
    final spread = math.max(4, long - short);
    return DesignCard(
      title: 'Cycle length',
      glyph: Glyphs.flow,
      tone: Tone.period,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BigNumber(
            '${statistics.averageDays!.round()}',
            size: 38,
            unit: cycles.length == 1 ? 'days' : 'days on average',
            note: short == long
                ? 'Every one $short days'
                : 'From $short to $long days',
          ),
          const SizedBox(height: 14),
          GrowOnce(
            id: 'cycles',
            builder: (context, grown) => Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                for (final (index, cycle) in cycles.indexed)
                  Expanded(
                    child: Semantics(
                      label:
                          '${DateFormat.MMMM(locale).format(dateOf(cycle.start))}, '
                          '${cycle.length} days',
                      excludeSemantics: true,
                      child: Column(
                        spacing: 5,
                        children: [
                          FittedBox(
                            child: Text(
                              '${cycle.length}',
                              style: TypeScale.number(16),
                            ),
                          ),
                          SizedBox(
                            width: 22,
                            height: 40 + (cycle.length - short) * 44 / spread,
                            child: FractionallySizedBox(
                              alignment: Alignment.bottomCenter,
                              heightFactor: grown(index),
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: p.period.fill,
                                  borderRadius: BorderRadius.circular(11),
                                ),
                              ),
                            ),
                          ),
                          FittedBox(
                            child: Text(
                              DateFormat.MMM(locale)
                                  .format(dateOf(cycle.start)),
                              style: TypeScale.caption.copyWith(color: p.soft),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          const RowLine(),
          CardRow(
            title: 'More about cycle length',
            glyph: Glyphs.cycles,
            onTap: onMore,
          ),
        ],
      ),
    );
  }
}

/// What was logged, without counting cycles.
class _BleedingCard extends StatelessWidget {
  const _BleedingCard(this.episodes);

  /// The latest first.
  final List<PeriodEpisode> episodes;

  static const _slots = 28;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    return DesignCard(
      title: 'Past bleeding',
      child: episodes.isEmpty
          ? const Text('No bleeding logged.')
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 13,
              children: [
                for (final episode in episodes)
                  HistoryRow(
                    name: DateFormat.MMMMd(locale)
                        .format(dateOf(episode.start)),
                    length:
                        '${episode.days} ${episode.days == 1 ? 'day' : 'days'}',
                    days: List.filled(episode.days, const DayMark.period()),
                    slots: math.max(_slots, episode.days),
                  ),
              ],
            ),
    );
  }
}

class _HistoryCard extends StatelessWidget {
  const _HistoryCard({required this.model, required this.cycles});
  final SummaryModel model;

  /// The latest first.
  final List<CompletedCycle> cycles;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    String name(ISODate date) => DateFormat.MMMMd(locale).format(dateOf(date));
    final rows = [
      if (model.cycleStart case final start?)
        (
          name: 'Now, from ${name(start)}',
          length: 'Day ${model.todayIndex + 1}',
          days: model.days,
        )
      // No day is counted, in a pregnancy or after a long gap, but the last
      // period is still history.
      else if (model.lastPeriod case final period?)
        (
          name: name(period.start),
          length: 'Last period',
          days: [
            for (
              var day = 0;
              day <= daysBetween(period.start, period.end);
              day++
            )
              model.markOf(addDays(period.start, day)),
          ],
        ),
      for (final cycle in cycles)
        (
          name: name(cycle.start),
          length: '${cycle.length} days',
          days: [
            for (var day = 0; day < cycle.length; day++)
              model.markOf(addDays(cycle.start, day)),
          ],
        ),
    ];
    if (rows.isEmpty) return const SizedBox.shrink();
    // A short history keeps petals of the usual width.
    final slots = rows.map((row) => row.days.length).fold(28, math.max);
    return DesignCard(
      title: 'History',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 13,
        children: [
          for (final row in rows)
            HistoryRow(
              name: row.name,
              length: row.length,
              days: row.days,
              slots: slots,
            ),
        ],
      ),
    );
  }
}
