// The new Cycles screen: length, history and what repeats. Only used by the
// gallery until it replaces the current reports.
import 'dart:math' as math;

import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/router.dart' show Routes;
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/stats.dart';
import '../../domain/taxonomy.dart';
import 'card.dart';
import 'floating_tab_bar.dart';
import 'glyphs.dart';
import 'petal.dart';
import 'summary_model.dart';
import 'summary_modes.dart';
import 'tokens.dart';

class CyclesScreen extends StatelessWidget {
  const CyclesScreen({
    super.key,
    required this.model,
    required this.onOpen,
    required this.onLog,
    required this.onTab,
    required this.onSafetyCheck,
    this.readOnly = false,
  });
  final SummaryModel model;
  final ValueChanged<String> onOpen;
  final ValueChanged<ISODate> onLog;
  final ValueChanged<MainTab> onTab;

  /// Opens Log with the safety questions open.
  final VoidCallback onSafetyCheck;
  final bool readOnly;

  static const _window = 6;

  @override
  Widget build(BuildContext context) {
    final cycles = completedCycles(model.starts).reversed
        .take(_window)
        .toList();
    return Scaffold(
      body: Stack(
        children: [
          Positioned.fill(
            child: DesignPage(
              bottomSpace: 112,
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
                      statistics: cycleWindowStatistics(model.starts, _window),
                      cycles: cycles.reversed.toList(),
                    ),
                  if (model.starts.isNotEmpty)
                    _HistoryCard(model: model, cycles: cycles),
                  _repeats(),
                ],
                DesignCard(
                  title: 'More',
                  child: Column(
                    children: [
                      // Both are about averages and patterns.
                      if (!model.plain) ...[
                        CardRow(
                          title: 'Cycle report',
                          glyph: Glyphs.report,
                          onTap: () => onOpen(Routes.cycleReport),
                        ),
                        CardRow(
                          title: 'Graphs',
                          glyph: Glyphs.graphs,
                          onTap: () => onOpen(Routes.graphs),
                        ),
                      ],
                      CardRow(
                        title: 'Doctor summary',
                        glyph: Glyphs.care,
                        onTap: () => onOpen(Routes.doctorReport),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: FloatingTabBar(
              active: MainTab.cycles,
              logLabel: readOnly ? 'See today’s log' : 'Log today',
              onSelect: onTab,
              onLog: () => onLog(model.today),
            ),
          ),
        ],
      ),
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
      child: patterns.isEmpty
          ? const Text(
              'Patterns need at least three entries across two completed cycles. Selenya does not turn one unusual day into a conclusion.',
            )
          : Column(
              children: [
                for (final (index, pattern)
                    in patterns.values.take(4).indexed) ...[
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
                    tone: moods.contains(pattern.signal)
                        ? Tone.mood
                        : Tone.body,
                    onTap: () => onOpen(Routes.cycleReport),
                  ),
                ],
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
  const _LengthCard({required this.statistics, required this.cycles});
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
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              for (final cycle in cycles)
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
                        Container(
                          width: 22,
                          height: 40 + (cycle.length - short) * 44 / spread,
                          decoration: BoxDecoration(
                            color: p.period.fill,
                            borderRadius: BorderRadius.circular(11),
                          ),
                        ),
                        FittedBox(
                          child: Text(
                            DateFormat.MMM(locale).format(dateOf(cycle.start)),
                            style: TypeScale.caption.copyWith(color: p.soft),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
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
                  _HistoryRow(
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

class _HistoryRow extends StatelessWidget {
  const _HistoryRow({
    required this.name,
    required this.length,
    required this.days,
    required this.slots,
  });
  final String name;
  final String length;
  final List<DayMark> days;

  /// Places in the row. Those after [days] stay empty.
  final int slots;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 6,
    children: [
      MergeSemantics(
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(
              name,
              style: TypeScale.small.copyWith(fontWeight: FontWeight.w600),
            ),
            Text(
              length,
              style: TypeScale.small.copyWith(color: Palette.of(context).soft),
            ),
          ],
        ),
      ),
      ExcludeSemantics(
        child: Row(
          spacing: slots > 45 ? 1 : 3,
          children: [
            for (var i = 0; i < slots; i++)
              Expanded(
                child: i < days.length
                    ? DayCapsule(
                        days[i],
                        width: double.infinity,
                        height: 24,
                        radius: slots > 45 ? 2 : 4,
                        outline: slots > 45 ? 1 : 1.5,
                        showIdle: true,
                      )
                    : const SizedBox(),
              ),
          ],
        ),
      ),
    ],
  );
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
        ),
      for (final cycle in cycles)
        // A gap this long is missing data, not a cycle.
        if (cycle.length <= maxPlausibleCycleDay)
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
            _HistoryRow(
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
