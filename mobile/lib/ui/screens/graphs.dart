// The Trends tab. Port of app/src/screens/Graphs.tsx.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../app/router.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/stats.dart';
import '../../domain/js_math.dart';
import '../../domain/js_text.dart';
import '../components/basics.dart';
import '../components/icons.dart';
import '../theme.dart';
import 'graphs_painters.dart';

typedef _Trends = ({
  List<CompletedCycle> cycles,
  List<SignalCount> symptoms,
  CycleReport report,
});

final _trendsProvider = Provider.autoDispose<_Trends?>((ref) {
  final logs = ref.watch(logsProvider).value;
  if (logs == null) return null;
  final starts = periodStartsFromLogs(logs);
  return (
    cycles: takeLast(completedCycles(starts), 12),
    symptoms: symptomFrequency(logs).take(6).toList(),
    report: buildCycleReport(logs, starts, ref.watch(todayProvider)),
  );
});

const _noteColor = Color(0xFF85727B);
const _sampleColor = Color(0xFF8A747E);

String _short(BuildContext context, String date) =>
    formatShort(date, Localizations.localeOf(context).toString());

class GraphsScreen extends ConsumerStatefulWidget {
  const GraphsScreen({super.key, this.scroll});
  final ScrollController? scroll;

  @override
  ConsumerState<GraphsScreen> createState() => _GraphsScreenState();
}

class _GraphsScreenState extends ConsumerState<GraphsScreen> {
  int _window = 6;

  @override
  Widget build(BuildContext context) {
    final data = ref.watch(_trendsProvider);
    if (data == null) return const LoadingPage(label: 'Loading trends');
    final report = data.report;
    final window = _window == 6 ? report.sixCycles : report.twelveCycles;
    return AppPage(
      controller: widget.scroll,
      gap: 18,
      children: [
        const PageTitleBlock(
          kicker: 'Your body, over time',
          title: 'Your patterns',
          text: 'Look for direction, not perfection. Every log adds a little more context.',
        ),
        _ReportCallout(onTap: () => context.push(Routes.doctorReport)),
        _metrics(window),
        _cycleLength(takeLast(data.cycles, _window), window),
        _bleeding(report.bleedingTrend),
        _symptoms(data.symptoms),
        _phases(report),
        _temperature(report.fertilitySignals),
        _Completeness(report.completeness),
      ],
    );
  }

  Widget _metrics(CycleWindowStatistics window) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Cycle summary',
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 11,
        children: [
          Expanded(
            child: _Metric(
              label: 'Average cycle',
              value: window.averageDays,
              color: AppColors.rose100,
              border: const Color(0x14D64B68),
            ),
          ),
          Expanded(
            child: _Metric(
              label: 'Recent variation',
              value: window.rangeDays,
              color: AppColors.teal100,
              border: const Color(0x142F8584),
            ),
          ),
        ],
      ),
    ),
  );

  Widget _cycleLength(
    List<CompletedCycle> cycles,
    CycleWindowStatistics window,
  ) {
    final trend = switch (window.trendDirection) {
      TrendDirection.insufficientData =>
        'More completed cycles are needed for a direction.',
      TrendDirection.stable => 'No clear length direction in this window.',
      final direction =>
        'Lengths have moved ${direction.id} by about '
            '${(window.trendDaysPerCycle ?? 0).abs().toStringAsFixed(1)} '
            'days per cycle in this window.',
    };
    return _ChartCard(
      label: 'Cycle length',
      title: 'One cycle at a time',
      trailing: _WindowSwitch(
        selected: _window,
        onSelect: (value) => setState(() => _window = value),
      ),
      children: cycles.length < 2
          ? const [
              _EmptyChart(
                title: 'Your rhythm will appear here',
                body: 'Log a couple of period starts to see how your cycle length moves.',
              ),
            ]
          : [
              _Bars(cycles),
              _Axis(_short(context, cycles.first.start), 'Most recent'),
              _Note('$trend ${window.methodology}'),
            ],
    );
  }

  Widget _bleeding(BleedingTrendSummary trend) => _ChartCard(
    label: 'Bleeding',
    title: 'Logged episode length',
    trailing: _Sample('${trend.sampleSize} episodes'),
    children: trend.episodes.length < 2
        ? const [
            _EmptyChart(
              title: 'Flow history will appear here',
              body: 'Log flow on each bleeding day to see episode length and the heaviest level selected.',
            ),
          ]
        : [_FlowStrip(trend.episodes), _Note(trend.methodology)],
  );

  Widget _symptoms(List<SignalCount> symptoms) {
    final most = symptoms.fold(1, (most, s) => math.max(most, s.count));
    return _ChartCard(
      label: 'Symptoms',
      title: 'What shows up most',
      trailing: const CustomPaint(
        size: Size.square(36),
        painter: BotanicalPainter(),
      ),
      children: symptoms.isEmpty
          ? const [
              _EmptyChart(
                title: 'No patterns yet',
                body: 'Symptoms you choose to log will gather here without judgment.',
              ),
            ]
          : [
              Padding(
                padding: const EdgeInsets.only(top: 21),
                child: Column(
                  spacing: 15,
                  children: [
                    for (final (index, symptom) in symptoms.indexed)
                      _SymptomRow(index + 1, symptom, symptom.count / most),
                  ],
                ),
              ),
            ],
    );
  }

  Widget _phases(CycleReport report) {
    final summaries = report.symptomPhaseSummaries.take(5).toList();
    return _ChartCard(
      label: 'Symptoms by phase',
      title: 'Complete check-ins only',
      trailing: _Sample('${report.completeness.completeCheckInDays} complete'),
      children: [
        if (summaries.isEmpty)
          const _EmptyChart(
            title: 'No comparable phase summary yet',
            body: 'Mark check-ins complete so missing days are never mistaken for symptom-free days.',
          )
        else
          Padding(
            padding: const EdgeInsets.only(top: 12),
            child: Column(
              children: [
                for (final (index, summary) in summaries.indexed)
                  _PhaseRow(summary, last: index == summaries.length - 1),
              ],
            ),
          ),
        const _Note(
          'Unlogged and partial days are excluded. These are associations in '
          'your entries, not proof that a phase caused a symptom.',
        ),
      ],
    );
  }

  Widget _temperature(List<FertilitySignalPoint> signals) {
    final series = takeLast(signals, 60);
    final bbt = takeLast(
      series.where((point) => point.bbtCelsius != null).toList(),
      30,
    );
    final values = [for (final point in bbt) point.bbtCelsius!.toDouble()];
    return _ChartCard(
      label: 'Basal temperature',
      title: 'Your latest readings',
      trailing: values.isEmpty
          ? null
          : Text(
              '${values.last.toStringAsFixed(2)}°',
              style: AppText.display(24, color: AppColors.teal700, tracking: 0),
            ),
      children: bbt.length < 3
          ? const [
              _EmptyChart(
                title: 'Three readings unlock the line',
                body: 'Measure after waking, before getting up, for a more readable pattern.',
              ),
            ]
          : [
              Semantics(
                image: true,
                label:
                    'Basal temperature readings from '
                    '${values.first.toStringAsFixed(2)} to '
                    '${values.last.toStringAsFixed(2)} degrees Celsius',
                child: Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: CustomPaint(
                    size: const Size(double.infinity, 145),
                    painter: BbtPainter(values),
                  ),
                ),
              ),
              _Axis(
                _short(context, bbt.first.date),
                _short(context, bbt.last.date),
              ),
              _OpkSummary(series.where((p) => p.opk == 'positive').length),
              const _Note(
                'BBT and OPK are plotted as observations. A chart alone does '
                'not confirm exact ovulation or pregnancy.',
              ),
            ],
    );
  }
}

class _ReportCallout extends StatelessWidget {
  const _ReportCallout({required this.onTap});
  final VoidCallback onTap;

  static const _kicker = 'For your next appointment';
  static const _title = 'Create a doctor-ready summary';
  static const _detail = 'A clear, printable view of what you logged';

  @override
  Widget build(BuildContext context) => Pressable(
    label: '$_kicker. $_title. $_detail',
    excludeChildSemantics: true,
    scale: 0.985,
    onTap: onTap,
    child: Container(
      constraints: const BoxConstraints(minHeight: 112),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.ink900,
        border: Border.all(color: const Color(0x14FFFFFF)),
        borderRadius: BorderRadius.circular(27),
        boxShadow: const [
          BoxShadow(
            color: Color(0x292B2024),
            offset: Offset(0, 18),
            blurRadius: 38,
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(1.1, -1.2),
            radius: 1.28,
            colors: [Color(0x5CF28B75), Color(0x00F28B75)],
          ),
        ),
        child: Stack(
          children: [
            Positioned(
              top: -43,
              right: -28,
              child: Container(
                width: 114,
                height: 114,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: const Color(0x1FFFFFFF)),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(18),
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 74),
                child: Row(
                  spacing: 13,
                  children: [
                    Container(
                      width: 44,
                      height: 52,
                      margin: const EdgeInsets.only(right: 2),
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0x14FFFFFF),
                        border: Border.all(color: const Color(0x1AFFFFFF)),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: const LineIcon(
                        'M7 3.5h7l4 4v13H7zM14 3.5v4h4M10 12h5M10 15.5h5',
                        size: 25,
                        strokeWidth: 1.5,
                        color: AppColors.rose200,
                      ),
                    ),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            _kicker.toUpperCase(),
                            style: AppText.sans(
                              8,
                              weight: 800,
                              color: AppColors.rose200,
                              tracking: 0.12,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            _title,
                            style: AppText.display(
                              19,
                              color: AppColors.paper50,
                              tracking: 0,
                            ),
                          ),
                          const SizedBox(height: 5),
                          Text(
                            _detail,
                            style: AppText.sans(
                              9,
                              color: const Color(0x99FFFAF7),
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(
                      width: 28,
                      child: Text(
                        '↗',
                        textAlign: TextAlign.right,
                        textScaler: TextScaler.noScaling,
                        style: AppText.sans(17, color: AppColors.paper50),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _Metric extends StatelessWidget {
  const _Metric({
    required this.label,
    required this.value,
    required this.color,
    required this.border,
  });
  final String label;
  final num? value;
  final Color color;
  final Color border;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      constraints: const BoxConstraints(minHeight: 118),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: color,
        border: Border.all(color: border),
        borderRadius: BorderRadius.circular(23),
      ),
      child: Stack(
        fit: StackFit.passthrough,
        children: [
          const Positioned(
            top: -30,
            right: -19,
            child: CustomPaint(size: Size.square(91), painter: RingsPainter()),
          ),
          Padding(
            padding: const EdgeInsets.all(15),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              spacing: 8,
              children: [
                Text(
                  label.toUpperCase(),
                  semanticsLabel: label,
                  style: AppText.sans(
                    9,
                    weight: 800,
                    color: AppColors.ink650,
                    tracking: 0.08,
                  ),
                ),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text.rich(
                    TextSpan(
                      text: value == null ? '—' : jsNumberText(value!),
                      children: [
                        if (value != null)
                          TextSpan(
                            text: ' DAYS',
                            semanticsLabel: ' days',
                            style: AppText.sans(9, weight: 800, tracking: 0.06),
                          ),
                      ],
                    ),
                    style: AppText.display(
                      36,
                      color: AppColors.ink900,
                      tracking: -0.04,
                      height: 1,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

class _ChartCard extends StatelessWidget {
  const _ChartCard({
    required this.label,
    required this.title,
    required this.children,
    this.trailing,
  });
  final String label;
  final String title;
  final Widget? trailing;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => AppCard(
    padding: const EdgeInsets.all(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 5,
                children: [
                  SectionLabel(label),
                  Semantics(
                    header: true,
                    child: Text(title, style: AppText.display(23)),
                  ),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
        ...children,
      ],
    ),
  );
}

class _Sample extends StatelessWidget {
  const _Sample(this.text);
  final String text;

  @override
  Widget build(BuildContext context) =>
      Text(text, style: AppText.sans(10, weight: 750, color: _sampleColor));
}

class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 13),
    child: Text(text, style: AppText.sans(10, color: _noteColor, height: 1.46)),
  );
}

class _Axis extends StatelessWidget {
  const _Axis(this.start, this.end);
  final String start;
  final String end;

  @override
  Widget build(BuildContext context) {
    final style = AppText.sans(9, color: AppColors.ink500);
    return Padding(
      padding: const EdgeInsets.only(top: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 8,
        children: [
          Flexible(child: Text(start, style: style)),
          Flexible(child: Text(end, style: style)),
        ],
      ),
    );
  }
}

class _WindowSwitch extends StatelessWidget {
  const _WindowSwitch({required this.selected, required this.onSelect});
  final int selected;
  final ValueChanged<int> onSelect;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    explicitChildNodes: true,
    label: 'Cycle history window',
    child: Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(
        color: const Color(0x0E34272E),
        border: Border.all(color: const Color(0x1734272E)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 3,
        children: [
          for (final cycles in const [6, 12]) _button(cycles),
        ],
      ),
    ),
  );

  Widget _button(int cycles) {
    final active = cycles == selected;
    return Pressable(
      toggled: active,
      onTap: () => onSelect(cycles),
      child: Container(
        constraints: const BoxConstraints(minWidth: 31, minHeight: 28),
        padding: const EdgeInsets.symmetric(horizontal: 6),
        decoration: BoxDecoration(
          color: active ? const Color(0xFF34272E) : null,
          borderRadius: BorderRadius.circular(999),
          boxShadow: active
              ? const [
                  BoxShadow(
                    color: Color(0x2E34272E),
                    offset: Offset(0, 5),
                    blurRadius: 13,
                  ),
                ]
              : null,
        ),
        child: Center(
          widthFactor: 1,
          heightFactor: 1,
          child: Text(
            '$cycles',
            style: AppText.sans(
              11,
              weight: 750,
              color: active ? Colors.white : const Color(0xFF76626D),
              height: 1,
            ),
          ),
        ),
      ),
    );
  }
}

class _Bars extends StatelessWidget {
  const _Bars(this.cycles);
  final List<CompletedCycle> cycles;

  static const _height = 164.0;

  @override
  Widget build(BuildContext context) {
    final longest = cycles.fold(28, (most, c) => math.max(most, c.length));
    final labelRoom = MediaQuery.textScalerOf(context).scale(12) + 9;
    final gap = (MediaQuery.sizeOf(context).width * 0.025).clamp(5.0, 10.0);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Recent cycle lengths',
      child: Container(
        margin: const EdgeInsets.only(top: 11),
        padding: const EdgeInsets.symmetric(horizontal: 3),
        decoration: const BoxDecoration(
          border: Border(bottom: BorderSide(color: AppColors.lineMedium)),
        ),
        // The border line sits below the bars.
        height: _height + labelRoom + 1,
        child: CustomPaint(
          painter: const BarGuidesPainter(_height),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: gap,
            children: [
              for (final (index, cycle) in cycles.indexed)
                Expanded(
                  child: _bar(
                    context,
                    cycle,
                    height: _height * math.max(cycle.length / longest, 0.12),
                    labelRoom: labelRoom,
                    latest: index == cycles.length - 1,
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _bar(
    BuildContext context,
    CompletedCycle cycle, {
    required double height,
    required double labelRoom,
    required bool latest,
  }) => Semantics(
    image: true,
    label: '${_short(context, cycle.start)} cycle: ${cycle.length} days',
    excludeSemantics: true,
    child: Column(
      mainAxisAlignment: MainAxisAlignment.end,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
          height: labelRoom,
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              '${cycle.length}',
              style: AppText.display(
                12,
                weight: 600,
                color: latest ? AppColors.rose700 : AppColors.ink650,
                tracking: 0,
              ),
            ),
          ),
        ),
        Container(
          height: height,
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: latest
                  ? const [AppColors.rose600, AppColors.coral400]
                  : const [AppColors.rose400, AppColors.rose200],
            ),
            border: Border.all(color: const Color(0x14B83E58)),
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(9),
              bottom: Radius.circular(2),
            ),
            boxShadow: const [
              BoxShadow(
                color: Color(0x14D64B68),
                offset: Offset(0, 5),
                blurRadius: 13,
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _FlowStrip extends StatelessWidget {
  const _FlowStrip(this.episodes);
  final List<PeriodEpisodeDetail> episodes;

  static const _gap = 7.0;

  @override
  Widget build(BuildContext context) {
    final minWidth = MediaQuery.textScalerOf(context).scale(52);
    return Semantics(
      container: true,
      explicitChildNodes: true,
      label: 'Recent logged bleeding episodes',
      child: Padding(
        padding: const EdgeInsets.only(top: 18),
        child: LayoutBuilder(
          builder: (context, box) {
            // CSS auto-fit: as many columns as fit, stretched when there are
            // fewer episodes than that.
            final columns = ((box.maxWidth + _gap) ~/ (minWidth + _gap)).clamp(
              1,
              episodes.length,
            );
            final width = (box.maxWidth - _gap * (columns - 1)) / columns;
            return Wrap(
              spacing: _gap,
              runSpacing: _gap,
              children: [
                for (final episode in episodes)
                  SizedBox(width: width, child: _episode(context, episode)),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _episode(BuildContext context, PeriodEpisodeDetail episode) =>
      MergeSemantics(
        child: Container(
          padding: const EdgeInsets.fromLTRB(5, 11, 5, 9),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment(-0.4, -1),
              end: Alignment(0.4, 1),
              colors: [Color(0xFFFFF8F7), Color(0xFFFFEDEF)],
            ),
            border: Border.all(color: const Color(0x1ACE5B77)),
            borderRadius: const BorderRadius.only(
              topLeft: Radius.circular(18),
              topRight: Radius.circular(18),
              bottomRight: Radius.circular(18),
              bottomLeft: Radius.circular(6),
            ),
          ),
          child: Column(
            spacing: 4,
            children: [
              CustomPaint(
                size: const Size(14, 18),
                painter: FlowDropPainter(episode.heaviestFlow),
              ),
              Text(
                '${episode.days}d',
                style: AppText.display(
                  17,
                  weight: 700,
                  color: const Color(0xFF49323C),
                  tracking: 0,
                  height: 1,
                ),
              ),
              Text(
                _short(context, episode.start),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppText.sans(8, color: const Color(0xFF9B7F89)),
              ),
            ],
          ),
        ),
      );
}

class _SymptomRow extends StatelessWidget {
  const _SymptomRow(this.rank, this.symptom, this.share);
  final int rank;
  final SignalCount symptom;
  final double share;

  @override
  Widget build(BuildContext context) {
    final badge = MediaQuery.textScalerOf(context).scale(19);
    return MergeSemantics(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            spacing: 8,
            children: [
              Container(
                width: badge,
                height: badge,
                alignment: Alignment.center,
                decoration: const BoxDecoration(
                  color: AppColors.clay100,
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '$rank',
                  style: AppText.display(
                    10,
                    color: AppColors.clay500,
                    tracking: 0,
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  symptom.name,
                  style: AppText.sans(12, weight: 650, color: AppColors.ink800),
                ),
              ),
              Text(
                '${symptom.count}×',
                style: AppText.sans(10, weight: 700, color: AppColors.ink500),
              ),
            ],
          ),
          Container(
            height: 6,
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: AppColors.paper200,
              borderRadius: BorderRadius.circular(99),
            ),
            child: FractionallySizedBox(
              widthFactor: share,
              heightFactor: 1,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [AppColors.clay500, AppColors.coral400],
                  ),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _PhaseRow extends StatelessWidget {
  const _PhaseRow(this.summary, {required this.last});
  final SymptomPhaseSummary summary;
  final bool last;

  @override
  Widget build(BuildContext context) {
    final phase = summary.phase.name;
    return MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 50),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: Color(0x1434272E))),
        ),
        child: Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 2,
                children: [
                  Text(
                    summary.signal,
                    style: AppText.sans(
                      12,
                      weight: 700,
                      color: const Color(0xFF3D3036),
                    ),
                  ),
                  Text(
                    '${phase[0].toUpperCase()}${phase.substring(1)}',
                    style: AppText.sans(9, color: const Color(0xFF937C86)),
                  ),
                ],
              ),
            ),
            Container(
              constraints: const BoxConstraints(minWidth: 48),
              padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
              decoration: BoxDecoration(
                color: const Color(0xFFE3F2EF),
                borderRadius: BorderRadius.circular(999),
              ),
              child: Text(
                '${summary.occurrences}/${summary.completedCheckInsInPhase}',
                textAlign: TextAlign.center,
                style: AppText.sans(
                  10,
                  weight: 800,
                  color: const Color(0xFF2C746A),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _OpkSummary extends StatelessWidget {
  const _OpkSummary(this.count);
  final int count;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      margin: const EdgeInsets.only(top: 13),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: const Color(0xFFEDF7F5),
        border: Border.all(color: const Color(0x1A227B70)),
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        spacing: 10,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  'Positive OPK logs',
                  style: AppText.sans(
                    10,
                    weight: 750,
                    color: const Color(0xFF436E68),
                  ),
                ),
                Text(
                  'in the displayed signal history',
                  style: AppText.sans(8, color: const Color(0xFF7B9894)),
                ),
              ],
            ),
          ),
          Text(
            '$count',
            style: AppText.display(
              22,
              weight: 700,
              color: const Color(0xFF217B70),
              tracking: 0,
              height: 1,
            ),
          ),
        ],
      ),
    ),
  );
}

class _Completeness extends StatelessWidget {
  const _Completeness(this.completeness);
  final TrackingCompleteness completeness;

  @override
  Widget build(BuildContext context) {
    Widget fill(int percent, Color color) => Positioned.fill(
      child: FractionallySizedBox(
        alignment: Alignment.centerLeft,
        widthFactor: percent / 100,
        child: DecoratedBox(
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(999),
          ),
        ),
      ),
    );
    return AppCard(
      padding: const EdgeInsets.all(20),
      borderColor: const Color(0x1434272E),
      gradient: const RadialGradient(
        center: Alignment.topRight,
        radius: 0.8,
        colors: [Color(0xFFFCF0DF), Color(0xFFFFFAF2)],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SectionLabel('Data completeness · 90 days'),
          const SizedBox(height: 4),
          Semantics(
            header: true,
            child: Text(
              '${completeness.completeCoveragePercent}% complete',
              style: AppText.display(
                28,
                weight: 600,
                color: const Color(0xFF43343A),
                height: 1,
              ),
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '${completeness.completeCheckInDays} complete check-ins · '
            '${completeness.daysWithAnyEntry} days with any entry',
            style: AppText.sans(10, color: const Color(0xFF7E6972)),
          ),
          Container(
            height: 9,
            margin: const EdgeInsets.only(top: 16),
            clipBehavior: Clip.antiAlias,
            decoration: BoxDecoration(
              color: const Color(0xFFEADFD6),
              borderRadius: BorderRadius.circular(999),
            ),
            child: Stack(
              children: [
                fill(
                  completeness.entryCoveragePercent,
                  const Color(0xFFE8B6A5),
                ),
                fill(
                  completeness.completeCoveragePercent,
                  const Color(0xFFCC6A79),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Text(
            completeness.methodology,
            style: AppText.sans(9, color: _sampleColor, height: 1.45),
          ),
        ],
      ),
    );
  }
}

class _EmptyChart extends StatelessWidget {
  const _EmptyChart({required this.title, required this.body});
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: CustomPaint(
      foregroundPainter: const DashedBorderPainter(),
      child: Container(
        constraints: const BoxConstraints(minHeight: 115),
        padding: const EdgeInsets.all(17),
        decoration: BoxDecoration(
          color: const Color(0x8FF7F0E8),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Row(
          spacing: 14,
          children: [
            const CustomPaint(size: Size.square(43), painter: OrbitPainter()),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                spacing: 4,
                children: [
                  Text(
                    title,
                    style: AppText.display(
                      16,
                      weight: 600,
                      color: AppColors.ink800,
                      tracking: 0,
                      height: 1.2,
                    ),
                  ),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.textScalerOf(context).scale(180),
                    ),
                    child: Text(
                      body,
                      style: AppText.sans(
                        10.5,
                        color: AppColors.ink650,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
