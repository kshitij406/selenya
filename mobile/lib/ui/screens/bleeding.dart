import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/dates.dart';
import '../../domain/engine/stats.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/petal_chart.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'cycle_details.dart';

class BleedingScreen extends StatelessWidget {
  const BleedingScreen({super.key});

  @override
  Widget build(BuildContext context) => DetailPage(
    title: 'Bleeding',
    counted: (data) => data.report.bleedingTrend.methodology,
    content: (context, data) {
      final trend = data.report.bleedingTrend;
      final average = data.report.averageBleedingDays;
      if (trend.episodes.isEmpty) return const [_Empty()];
      final locale = Localizations.localeOf(context).toString();
      return [
        DesignCard(
          title: 'Logged periods',
          glyph: Glyphs.drop,
          tone: Tone.period,
          trailing: counted(trend.sampleSize, 'logged episode'),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s12,
            children: [
              BigNumber(
                NumberFormat('0.#', locale).format(average),
                size: 44,
                unit: average == 1 ? 'day' : 'days',
                note: 'average logged bleeding days, over all logged periods',
              ),
              _Episodes(
                read: [
                  for (final episode in trend.episodes)
                    _spoken(context, episode, data),
                ],
                petals: [
                  for (final episode in trend.episodes)
                    ChartPetal(
                      value: episode.days,
                      label: DateFormat(
                        trend.episodes.length > 8 ? 'LLLLL' : 'MMM',
                        locale,
                      ).format(dateOf(episode.start)),
                      description: _spoken(context, episode, data),
                    ),
                ],
              ),
            ],
          ),
        ),
        _episodes(context, data, trend.episodes),
      ];
    },
    plain: (context, data) => data.report.bleedingTrend.episodes.isEmpty
        ? const [_Empty()]
        : [_episodes(context, data, data.report.bleedingTrend.episodes)],
  );

  static String _spoken(
    BuildContext context,
    PeriodEpisodeDetail episode,
    CycleDetails data,
  ) =>
      '${dayText(context, episode.start, data.summary.today)}: '
      '${counted(episode.days, 'day')}, heaviest flow: ${episode.heaviestFlow}';

  /// The latest first.
  Widget _episodes(
    BuildContext context,
    CycleDetails data,
    List<PeriodEpisodeDetail> episodes,
  ) => RowsCard(
    rows: [
      for (final episode in episodes.reversed)
        CardRow(
          title:
              'Started ${dayText(context, episode.start, data.summary.today)}',
          text:
              '${counted(episode.days, 'day')}, heaviest flow: '
              '${episode.heaviestFlow}',
          glyph: episode.heaviestFlow == 'clots' ? Glyphs.clots : Glyphs.drop,
          tone: Tone.period,
        ),
    ],
  );
}

class _Empty extends StatelessWidget {
  const _Empty();

  @override
  Widget build(BuildContext context) => const NoticeCard(
    title: 'No flow episodes logged yet',
    text: 'Log a flow level on each bleeding day to make this summary useful.',
    glyph: Glyphs.drop,
  );
}

/// The chart, and below it the period that was picked.
class _Episodes extends StatefulWidget {
  const _Episodes({required this.petals, required this.read});
  final List<ChartPetal> petals;
  final List<String> read;

  @override
  State<_Episodes> createState() => _EpisodesState();
}

class _EpisodesState extends State<_Episodes> {
  int? _picked;

  @override
  Widget build(BuildContext context) {
    final picked = _picked;
    final shown = picked != null && picked < widget.petals.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s8,
      children: [
        PetalChart(
          tone: Tone.period,
          fromZero: true,
          selected: shown ? picked : null,
          onSelect: (index) => setState(() => _picked = index),
          petals: widget.petals,
        ),
        // Read out with the petal itself.
        ExcludeSemantics(
          child: Text(
            shown
                ? widget.read[picked]
                : 'Drag along the chart to read a period',
            textAlign: TextAlign.center,
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        ),
      ],
    );
  }
}
