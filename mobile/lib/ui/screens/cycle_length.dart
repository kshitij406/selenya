import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/contraception.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/stats.dart';
import '../../domain/js_math.dart';
import '../../domain/taxonomy.dart';
import '../design/loading.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/info.dart';
import '../design/petal_chart.dart';
import '../design/rows.dart';
import '../design/segments.dart';
import '../design/summary_model.dart';
import '../design/tappable.dart';
import '../design/tokens.dart';
import 'summary.dart';

/// Days back that the check-in count and the contraception note cover.
const _recentDays = 90;

class CycleLengthScreen extends ConsumerStatefulWidget {
  const CycleLengthScreen({super.key});

  @override
  ConsumerState<CycleLengthScreen> createState() => _CycleLengthScreenState();
}

class _CycleLengthScreenState extends ConsumerState<CycleLengthScreen> {
  int _window = 6;

  /// Index of the tapped petal.
  int? _selected;

  @override
  Widget build(BuildContext context) {
    final summary = ref.watch(summaryProvider);
    final logs = ref.watch(logsProvider).value;
    if (summary == null || logs == null) {
      return const LoadingPage(label: 'Loading cycle length');
    }
    final regimens = ref.watch(regimensProvider).value ?? const [];
    return SubScreen(
      title: 'Cycle length',
      trailing: summary.plain || summary.cycles.isEmpty
          ? null
          : InfoButton(
              round: true,
              Info(
                'How this is counted',
                'From the first day of one period to the day before the next '
                    'one starts. A gap of more than $maxPlausibleCycleDay days '
                    'is missing data, not a cycle. Days you did not log are '
                    'never filled in, so a period can look shorter than it '
                    'was.\n\n'
                    'Completed cycles logged: ${summary.cycles.length}.',
              ),
            ),
      plain: summary.plain,
      children: summary.cycles.isEmpty
          ? const [
              NoticeCard(
                title: 'No completed cycle yet',
                text:
                    'Log your flow for two periods in a row, starting no more '
                    'than $maxPlausibleCycleDay days apart. The days from one '
                    'start to the next are one cycle.',
                glyph: Glyphs.cycles,
              ),
            ]
          : summary.plain
          ? [_PastCycles(summary)]
          : _content(summary, logs, regimens),
    );
  }

  List<Widget> _content(
    SummaryModel summary,
    List<DailyLog> logs,
    List<ContraceptionRegimen> regimens,
  ) {
    final cycles = takeLast(summary.cycles, _window);
    final statistics = cycleLengthStatistics([
      for (final cycle in summary.cycles) cycle.length,
    ], _window);
    final upToToday = [
      for (final log in logs)
        if (log.date.compareTo(summary.today) <= 0) log,
    ];
    final bleeding = bleedingTrend(upToToday, _window);
    final checkedIn = trackingCompleteness(
      upToToday,
      summary.today,
      _recentDays,
    );
    final from = addDays(summary.today, 1 - _recentDays);
    final contraception = sortRegimens([
      for (final entry in regimens)
        if (entry.startDate.compareTo(summary.today) <= 0 &&
            (entry.endDate == null ||
                entry.endDate!.isEmpty ||
                entry.endDate!.compareTo(from) >= 0))
          entry,
    ]);
    final periods = bleeding.sampleSize;

    return [
      if (summary.cycles.length > 1)
        Segments<int>(
          label: 'How many cycles',
          values: const {6: '6 cycles', 12: '12 cycles'},
          selected: _window,
          onSelect: (value) => setState(() {
            _window = value;
            _selected = null;
          }),
        ),
      _ChartCard(
        today: summary.today,
        cycles: cycles,
        statistics: statistics,
        selected: (_selected ?? cycles.length) < cycles.length
            ? _selected
            : null,
        onSelect: (index) => setState(() => _selected = index),
      ),
      if (contraception.isNotEmpty) _contraceptionNote(contraception),
      CardPair(
        DesignCard(
          title: 'Period',
          glyph: Glyphs.drop,
          tone: Tone.period,
          child: BigNumber(
            _number(context, bleeding.averageDays!),
            unit: bleeding.averageDays == 1 ? 'day' : 'days',
            note: periods == 1
                ? 'from 1 logged period'
                : 'average of the last $periods logged periods',
          ),
        ),
        DesignCard(
          title: 'Logged',
          glyph: Glyphs.done,
          child: BigNumber(
            '${checkedIn.completeCheckInDays}',
            unit: 'of $_recentDays',
            note: 'recent days marked complete',
          ),
        ),
      ),
    ];
  }

  Widget _contraceptionNote(List<ContraceptionRegimen> entries) {
    final locale = Localizations.localeOf(context).toString();
    String day(ISODate date) => DateFormat.yMMMd(locale).format(dateOf(date));
    final methods = [
      for (final entry in entries)
        '${contraceptionMethodName(entry.method)} (${day(entry.startDate)} '
            'to ${switch (entry.endDate) {
              null || '' => 'present',
              final end => day(end),
            }})',
    ];
    return NoticeCard(
      title: 'Contraception',
      glyph: Glyphs.contraception,
      text:
          'Contraception context for the last $_recentDays days: '
          '${methods.join(', ')}. Hormonal methods can suppress or reshape the '
          'bleeding pattern. Interpret accordingly.',
    );
  }
}

String _number(BuildContext context, num value) => NumberFormat(
  '0.#',
  Localizations.localeOf(context).toString(),
).format(value);

String _days(num count) => count == 1 ? 'day' : 'days';

/// "June 3", with the year once it is more than a year back.
String _date(BuildContext context, ISODate date, ISODate today) {
  final locale = Localizations.localeOf(context).toString();
  final format = daysBetween(date, today) > 365
      ? DateFormat.yMMMMd(locale)
      : DateFormat.MMMMd(locale);
  return format.format(dateOf(date));
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.today,
    required this.cycles,
    required this.statistics,
    required this.selected,
    required this.onSelect,
  });
  final ISODate today;

  /// The oldest first.
  final List<CompletedCycle> cycles;
  final CycleWindowStatistics statistics;
  final int? selected;
  final ValueChanged<int?> onSelect;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final soft = TypeScale.small.copyWith(color: p.soft);
    final one = cycles.length == 1;
    final short = statistics.shortestDays!, long = statistics.longestDays!;
    final tapped = selected == null ? null : cycles[selected!];
    final value = tapped?.length ?? statistics.averageDays!;

    final number = MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            tapped != null || one
                ? 'Started ${_date(context, (tapped ?? cycles.single).start, today)}'
                : 'Average',
            style: soft,
          ),
          BigNumber(_number(context, value), size: 44, unit: _days(value)),
        ],
      ),
    );
    final Widget? side = one
        ? null
        : tapped == null
        ? Text('Shortest $short, longest $long', style: soft)
        : Tappable(
            onTap: () => onSelect(null),
            label: 'Show average',
            focusRadius: Corner.control,
            child: Text('Tap again for average', style: soft),
          );

    return DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (side == null || TypeScale.isLarge(context)) ...[
            number,
            ?side,
          ] else
            Wrap(
              alignment: WrapAlignment.spaceBetween,
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: Space.s12,
              children: [number, side],
            ),
          const SizedBox(height: Space.s16),
          LayoutBuilder(
            builder: (context, constraints) {
              // Only the first letter of a month where the name does not fit.
              final size = cycles.length > 8 ? 12.0 : 14.0;
              final room = constraints.maxWidth / cycles.length;
              final month =
                  room < MediaQuery.textScalerOf(context).scale(size) * 2
                  ? DateFormat('LLLLL', locale)
                  : DateFormat.MMM(locale);
              return PetalChart(
                tone: Tone.period,
                selected: selected,
                onSelect: one ? null : onSelect,
                band: one ? null : (short, long),
                petals: [
                  for (final cycle in cycles)
                    ChartPetal(
                      value: cycle.length,
                      label: month.format(dateOf(cycle.start)),
                      description:
                          'Started ${_date(context, cycle.start, today)}, '
                          '${cycle.length} ${_days(cycle.length)}',
                    ),
                ],
              );
            },
          ),
          if (!one) ...[
            const SizedBox(height: Space.s12),
            BandLegend(
              short == long
                  ? 'Every one $short days'
                  : 'From $short to $long days',
            ),
          ],
          const SizedBox(height: Space.s12),
          const RowLine(),
          const SizedBox(height: Space.s12),
          Text(_direction(context), style: TypeScale.small),
        ],
      ),
    );
  }

  String _direction(BuildContext context) {
    final change = (statistics.trendDaysPerCycle ?? 0).abs();
    final by = 'by about ${_number(context, change)} ${_days(change)} a cycle';
    final words = switch (statistics.trendDirection) {
      TrendDirection.insufficientData =>
        'At least 3 completed cycles are needed to see a direction.',
      TrendDirection.stable => 'No clear change in length over these cycles.',
      TrendDirection.shorter => 'These cycles have been getting shorter, $by.',
      TrendDirection.longer => 'These cycles have been getting longer, $by.',
    };
    return '$words This describes past cycles. It is not a forecast or '
        'diagnosis.';
  }
}

/// After a pregnancy has ended: what was logged, with no averages or trends.
class _PastCycles extends StatelessWidget {
  const _PastCycles(this.summary);
  final SummaryModel summary;

  @override
  Widget build(BuildContext context) => RowsCard(
    title: 'Past cycles',
    rows: [
      for (final cycle in takeLast(summary.cycles, 12).reversed)
        TextRow(
          title: 'Started ${_date(context, cycle.start, summary.today)}',
          text: '${cycle.length} ${_days(cycle.length)}',
        ),
    ],
  );
}
