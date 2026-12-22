// Port of app/src/screens/CycleReportScreen.tsx and its styles in health.css
// and reports.css.
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/contraception.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/safety.dart';
import '../../domain/engine/stats.dart';
import '../../domain/js_math.dart';
import '../../domain/js_text.dart';
import '../../domain/taxonomy.dart';
import '../components/basics.dart';
import '../components/safety_banner.dart';
import '../theme.dart';
import 'cycle_report_export.dart';

const _ink = Color(0xFF34272E);
const _softInk = Color(0xFF75626C);
const _coral = Color(0xFFF1617D);
const _coralSoft = Color(0xFFFFE1E6);
const _moss = Color(0xFF217B70);
const _mossSoft = Color(0xFFDCEFEB);
const _gold = Color(0xFFD99A24);
const _line = Color(0x1C46333C);
const _shadow = [
  BoxShadow(color: Color(0x0E3F2D36), offset: Offset(0, 12), blurRadius: 32),
];

class CycleReportScreen extends ConsumerStatefulWidget {
  const CycleReportScreen({super.key});

  @override
  ConsumerState<CycleReportScreen> createState() => _CycleReportScreenState();
}

class _CycleReportScreenState extends ConsumerState<CycleReportScreen>
    with ReportExport {
  String? _openEvidence;

  @override
  String get reportTitle => 'Selenya private cycle report';

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value;
    final regimens = ref.watch(regimensProvider).value;
    final available = ref.watch(reportsProvider).available;
    final data = logs == null || regimens == null
        ? null
        : _ReportModel(logs, regimens, today);

    return Scaffold(
      body: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [Color(0xFFFFF8F7), Color(0xFFFFFAF6), Color(0xFFFFFFFF)],
            stops: [0, 0.36, 1],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment.topRight,
              radius: 0.75,
              colors: [Color(0x1CF1617D), Color(0x00F1617D)],
            ),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _topBar(context, available),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(
                      18,
                      6,
                      18,
                      34 + MediaQuery.paddingOf(context).bottom,
                    ),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 540),
                        child: DefaultTextStyle.merge(
                          style: const TextStyle(color: _ink),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            spacing: 16,
                            children: [
                              if (exportError case final error?)
                                ReportExportError(error),
                              if (data == null)
                                const _Empty(
                                  'Building your report',
                                  'Your entries stay on this device while Selenya calculates the summary.',
                                )
                              else
                                ..._report(data, today, available),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _topBar(BuildContext context, bool available) => Container(
    constraints: const BoxConstraints(minHeight: 58),
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
    child: Row(
      spacing: 8,
      children: [
        _IconButton(
          '‹',
          label: 'Close cycle report',
          onTap: () => Navigator.of(context).maybePop(),
        ),
        Expanded(
          child: Semantics(
            header: true,
            child: Text(
              'Private cycle report',
              textAlign: TextAlign.center,
              style: AppText.sans(14, weight: 750, color: _ink, tracking: 0.02),
            ),
          ),
        ),
        // Android's print dialog already saves as PDF, so only iOS gets a
        // second button.
        if (defaultTargetPlatform == TargetPlatform.iOS)
          _IconButton(
            '↗',
            label: 'Share report',
            onTap: available ? shareReport : null,
          ),
        _IconButton(
          null,
          label: 'Export report',
          onTap: available ? printReport : null,
        ),
      ],
    ),
  );

  List<Widget> _report(_ReportModel data, ISODate today, bool available) {
    final report = data.report;
    final fertility = report.fertilitySignals;
    final highest = data.highestSafety;
    return [
      if (highest != null)
        Semantics(
          container: true,
          label: 'Safety notice',
          child: SafetyBanner(
            highest,
            detailLines: [
              for (final (date, result) in data.flagged)
                '${formatShort(date)}: ${result.headline}',
            ],
          ),
        ),
      _Hero(today: today, averageDays: report.averageCycleDays),
      if (data.regimens.isNotEmpty)
        _Note(
          'Contraception context for this window: '
          '${data.regimens.map(_regimenText).join(', ')}. Hormonal methods can '
          'suppress or reshape the bleeding pattern below — interpret '
          'accordingly.',
        ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 11,
        children: [
          _SectionHead(
            'At a glance',
            '${report.completedCycleCount} completed cycles',
            top: 8,
          ),
          _MetricGrid([
            (
              report.shortestCycleDays == null
                  ? '—'
                  : '${report.shortestCycleDays}–${report.longestCycleDays}',
              'cycle-length range · days',
            ),
            (
              _number(report.averageBleedingDays),
              'average logged bleeding days',
            ),
            (
              '${report.completeness.completeCheckInDays}',
              'complete check-ins · last 90',
            ),
            (
              '${report.completeness.completeCoveragePercent}%',
              'complete-check-in coverage',
            ),
          ]),
        ],
      ),
      _Panel(
        title: 'Six vs twelve cycles',
        aside: 'completed cycles only',
        children: [
          const SizedBox(height: 13),
          _MetricGrid([
            for (final window in [report.sixCycles, report.twelveCycles])
              (
                _number(window.averageDays),
                'latest ${window.windowCycles} · ${window.sampleSize} '
                    'available · ${window.trendDirection.id}',
              ),
          ]),
          const _MethodNote(
            'The window stays fixed to the requested number and never fills missing cycles. Direction is descriptive, not a forecast.',
          ),
        ],
      ),
      _Panel(
        title: 'Cycle rhythm',
        aside: 'most recent',
        children: [
          if (data.cycles.isEmpty) ...const [
            SizedBox(height: 12),
            _Empty(
              'No completed cycle yet',
              'Two period starts create the first cycle-length observation.',
            ),
          ] else
            _Spark(data.cycles),
        ],
      ),
      _Panel(
        title: 'Bleeding history',
        aside: '${report.bleedingTrend.sampleSize} logged episodes',
        children: [
          if (report.bleedingTrend.episodes.isEmpty) ...const [
            SizedBox(height: 12),
            _Empty(
              'No flow episodes logged yet',
              'Log a flow level on each bleeding day to make this summary useful.',
            ),
          ] else ...[
            const SizedBox(height: 18),
            _Episodes(report.bleedingTrend.episodes),
            _MethodNote(report.bleedingTrend.methodology),
          ],
        ],
      ),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          _SectionHead(
            'Patterns in your entries',
            '${report.patterns.length} found',
            top: 8,
          ),
          const SizedBox(height: 11),
          if (report.patterns.isEmpty)
            const _Empty(
              'No repeatable pattern yet',
              'Patterns need at least three entries across two completed cycles. Selenya does not turn one unusual day into a conclusion.',
            )
          else
            Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 10,
              children: [
                for (final pattern in report.patterns)
                  _PatternCard(
                    pattern,
                    open: _openEvidence == pattern.id,
                    onTap: () => setState(
                      () => _openEvidence = _openEvidence == pattern.id
                          ? null
                          : pattern.id,
                    ),
                  ),
              ],
            ),
        ],
      ),
      _Panel(
        title: 'Symptoms by phase',
        aside: 'complete check-ins only',
        children: [
          const SizedBox(height: 12),
          if (report.symptomPhaseSummaries.isEmpty)
            const _Empty(
              'No comparable phase summary yet',
              'Mark check-ins complete so an unlogged day is never treated as symptom-free.',
            )
          else
            for (final (index, summary) in report.symptomPhaseSummaries.indexed)
              _PhaseRow(
                summary,
                last: index == report.symptomPhaseSummaries.length - 1,
              ),
          const _MethodNote(
            'These are associations in your entries. They do not show that a phase caused a symptom and they do not diagnose a condition.',
          ),
        ],
      ),
      _Panel(
        title: 'Most logged',
        aside: 'all time',
        children: [
          if (report.topSignals.isEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Symptoms, moods, and events will appear here after you log them.',
              style: AppText.sans(14, color: _softInk, height: 1.55),
            ),
          ] else ...[
            const SizedBox(height: 3),
            for (final signal in report.topSignals)
              _Meter(signal, max: report.topSignals.first.count),
          ],
        ],
      ),
      _Panel(
        title: 'Fertility observations',
        aside: 'plotting data, not confirmation',
        children: [
          const SizedBox(height: 13),
          _MetricGrid([
            (
              '${fertility.where((p) => p.bbtCelsius != null).length}',
              'BBT readings',
            ),
            (
              '${fertility.where((p) => p.opk == 'positive').length}',
              'positive OPK logs',
            ),
          ]),
          const _MethodNote(
            'BBT and OPK entries are shown as observations. Neither series identifies an exact ovulation moment or confirms pregnancy.',
          ),
        ],
      ),
      _Note(
        '${report.methodology} Bring the original dates and details—not only '
        'this summary—to a healthcare appointment.',
      ),
      _PrintButton(onTap: available ? printReport : null),
      if (!available) const ReportUnavailableNote(),
    ];
  }
}

/// Everything the report shows, worked out from the stored entries.
class _ReportModel {
  _ReportModel(
    List<DailyLog> logs,
    List<ContraceptionRegimen> entries,
    ISODate today,
  ) {
    final periodStarts = periodStartsFromLogs(logs);
    final windowStart = addDays(today, -89);
    bool inWindow(ISODate date) =>
        date.compareTo(windowStart) >= 0 && date.compareTo(today) <= 0;

    report = buildCycleReport(logs, periodStarts, today);
    cycles = takeLast(completedCycles(periodStarts), 12);
    regimens = sortRegimens([
      for (final entry in entries)
        if (entry.startDate.compareTo(today) <= 0 &&
            (entry.endDate == null ||
                entry.endDate!.isEmpty ||
                entry.endDate!.compareTo(windowStart) >= 0))
          entry,
    ]);
    flagged = [
      for (final log in logs)
        if (inWindow(log.date) && log.safetyCheckIn != null)
          (
            log.date,
            evaluateSafetyTriage(buildSafetyTriageInput(log.safetyCheckIn)),
          ),
    ].where((entry) => entry.$2.urgency != SafetyUrgency.none).toList();
    flagged.sort((a, b) => b.$1.compareTo(a.$1));
    for (final (_, result) in flagged) {
      if (highestSafety == null ||
          result.urgency.index > highestSafety!.urgency.index) {
        highestSafety = result;
      }
    }
  }

  late final CycleReport report;
  late final List<CompletedCycle> cycles;
  late final List<ContraceptionRegimen> regimens;
  late final List<(ISODate, SafetyTriageResult)> flagged;
  SafetyTriageResult? highestSafety;
}

String _regimenText(ContraceptionRegimen entry) {
  final end = entry.endDate;
  final until = end == null || end.isEmpty ? 'present' : formatShort(end);
  return '${contraceptionMethodLabels[entry.method]} '
      '(${formatShort(entry.startDate)}–$until)';
}

String _number(num? value) => value == null ? '—' : jsNumberText(value);

TextStyle _serif(double size, {double height = 1, double tracking = 0}) =>
    AppText.display(
      size,
      weight: 600,
      color: _ink,
      height: height,
      tracking: tracking,
    );

class _IconButton extends StatelessWidget {
  const _IconButton(this.glyph, {required this.label, required this.onTap});

  /// A printer when null.
  final String? glyph;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    excludeChildSemantics: true,
    scale: 0.94,
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Container(
        width: 40,
        height: 40,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: const Color(0xC7FFFFFF),
          border: Border.all(color: _line),
          boxShadow: const [
            BoxShadow(
              color: Color(0x0F46333C),
              offset: Offset(0, 8),
              blurRadius: 20,
            ),
          ],
        ),
        child: switch (glyph) {
          null => const PrinterIcon(),
          final glyph => Text(
            glyph,
            textScaler: TextScaler.noScaling,
            style: AppText.sans(20, color: _ink, height: 1),
          ),
        },
      ),
    ),
  );
}

class _Hero extends StatelessWidget {
  const _Hero({required this.today, required this.averageDays});
  final ISODate today;
  final int? averageDays;

  @override
  Widget build(BuildContext context) {
    final titleSize = (MediaQuery.sizeOf(context).width * 0.1).clamp(
      34.0,
      48.0,
    );
    const shape = BorderRadius.only(
      topLeft: Radius.circular(30),
      topRight: Radius.circular(30),
      bottomRight: Radius.circular(30),
      bottomLeft: Radius.circular(9),
    );
    return Container(
      constraints: const BoxConstraints(minHeight: 188),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xF5FFFFFF), Color(0xE6FFEDED)],
        ),
        border: Border.all(color: const Color(0x24F1617D)),
        borderRadius: shape,
        boxShadow: const [
          BoxShadow(
            color: Color(0x175C3A46),
            offset: Offset(0, 20),
            blurRadius: 46,
          ),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            right: -62,
            top: -68,
            child: Container(
              width: 156,
              height: 156,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: const Color(0x1AF1617D), width: 30),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Generated ${formatShort(today)}'.toUpperCase(),
                  semanticsLabel: 'Generated ${formatShort(today)}',
                  style: AppText.sans(
                    11,
                    weight: 800,
                    color: _coral,
                    tracking: 0.14,
                  ),
                ),
                const SizedBox(height: 2),
                ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: titleSize * 7.5),
                  child: Semantics(
                    header: true,
                    child: Text(
                      'Your cycle, in context.',
                      style: _serif(titleSize, height: 0.96, tracking: -0.045),
                    ),
                  ),
                ),
                const SizedBox(height: 13),
                MergeSemantics(
                  child: Wrap(
                    crossAxisAlignment: WrapCrossAlignment.end,
                    spacing: 6,
                    children: [
                      Text(
                        _number(averageDays),
                        style: AppText.display(
                          60,
                          weight: 400,
                          color: _ink,
                          height: 0.9,
                          tracking: -0.05,
                        ),
                      ),
                      Text(
                        'average days',
                        style: AppText.sans(13, color: _softInk),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The amber aside with a gold bar down its left edge.
class _Note extends StatelessWidget {
  const _Note(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => ClipRRect(
    borderRadius: const BorderRadius.horizontal(
      left: Radius.circular(4),
      right: Radius.circular(14),
    ),
    child: Container(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: const BoxDecoration(
        color: Color(0xB3FFF4D5),
        border: Border(left: BorderSide(color: _gold, width: 3)),
      ),
      child: Text(
        text,
        style: AppText.sans(12, color: const Color(0xFF695126), height: 1.5),
      ),
    ),
  );
}

class _SectionHead extends StatelessWidget {
  const _SectionHead(this.title, this.aside, {this.top = 0});
  final String title;
  final String aside;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(2, top, 2, 0),
    child: LayoutBuilder(
      builder: (context, constraints) => Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        spacing: 16,
        children: [
          Expanded(
            child: Semantics(
              header: true,
              child: Text(
                title,
                style: _serif(25, height: 1.05, tracking: -0.025),
              ),
            ),
          ),
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: constraints.maxWidth * 0.36),
            child: Text(aside, style: AppText.sans(11, color: _softInk)),
          ),
        ],
      ),
    ),
  );
}

class _Panel extends StatelessWidget {
  const _Panel({
    required this.title,
    required this.aside,
    required this.children,
  });
  final String title;
  final String aside;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(
      color: const Color(0xD1FFFFFF),
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(22),
      boxShadow: _shadow,
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [_SectionHead(title, aside), ...children],
    ),
  );
}

/// Two metrics to a row, separated by hairlines.
class _MetricGrid extends StatelessWidget {
  const _MetricGrid(this.metrics);
  final List<(String, String)> metrics;

  Widget _cell((String, String) metric) => Expanded(
    child: MergeSemantics(
      child: Container(
        constraints: const BoxConstraints(minHeight: 106),
        padding: const EdgeInsets.all(17),
        color: const Color(0xE6FFFFFF),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          spacing: 8,
          children: [
            Text(metric.$1, style: _serif(30)),
            Text(
              metric.$2,
              style: AppText.sans(11, color: _softInk, height: 1.25),
            ),
          ],
        ),
      ),
    ),
  );

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      color: _line,
      border: Border.all(color: _line),
      borderRadius: BorderRadius.circular(22),
    ),
    child: Column(
      spacing: 1,
      children: [
        for (var i = 0; i < metrics.length; i += 2)
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 1,
              children: [_cell(metrics[i]), _cell(metrics[i + 1])],
            ),
          ),
      ],
    ),
  );
}

class _MethodNote extends StatelessWidget {
  const _MethodNote(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 13),
    child: Text(
      text,
      style: AppText.sans(10, color: const Color(0xFF85727B), height: 1.46),
    ),
  );
}

class _Empty extends StatelessWidget {
  const _Empty(this.title, this.text);
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) => CustomPaint(
    painter: const _DashedPainter(Color(0x2E46333C), radius: 22),
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
      child: Column(
        children: [
          Text(
            title,
            textAlign: TextAlign.center,
            style: _serif(22, height: 1.15),
          ),
          const SizedBox(height: 7),
          Text(
            text,
            textAlign: TextAlign.center,
            style: AppText.sans(13, color: _softInk, height: 1.45),
          ),
        ],
      ),
    ),
  );
}

/// A dashed rounded outline, or only a dashed top edge without a [radius].
class _DashedPainter extends CustomPainter {
  const _DashedPainter(this.color, {this.radius});
  final Color color;
  final double? radius;

  @override
  void paint(Canvas canvas, Size size) {
    final path = Path();
    if (radius case final radius?) {
      path.addRRect(
        RRect.fromRectAndRadius(
          (Offset.zero & size).deflate(0.5),
          Radius.circular(radius),
        ),
      );
    } else {
      path
        ..moveTo(0, 0.5)
        ..lineTo(size.width, 0.5);
    }
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke;
    for (final metric in path.computeMetrics()) {
      for (var at = 0.0; at < metric.length; at += 6) {
        canvas.drawPath(metric.extractPath(at, at + 3), paint);
      }
    }
  }

  @override
  bool shouldRepaint(_DashedPainter old) =>
      old.color != color || old.radius != radius;
}

/// One bar per completed cycle, on a scale of 45 days.
class _Spark extends StatelessWidget {
  const _Spark(this.cycles);
  final List<CompletedCycle> cycles;

  static const _barSpace = 88.0;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label:
        'Recent cycle lengths: '
        '${cycles.map((cycle) => '${cycle.length} days').join(', ')}',
    excludeSemantics: true,
    child: Container(
      height: _barSpace + 16,
      padding: const EdgeInsets.only(top: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [
          for (final cycle in cycles)
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 6,
                children: [
                  Flexible(
                    child: FractionallySizedBox(
                      widthFactor: 0.7,
                      child: Align(
                        heightFactor: 1,
                        child: Container(
                          width: 24,
                          height: math.max(
                            3,
                            math.min(cycle.length / 45, 1) * _barSpace,
                          ),
                          decoration: const BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.topCenter,
                              end: Alignment.bottomCenter,
                              colors: [_coral, Color(0xFFF5A37F)],
                            ),
                            borderRadius: BorderRadius.vertical(
                              top: Radius.circular(10),
                              bottom: Radius.circular(3),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      '${cycle.length}d',
                      style: AppText.sans(8, color: _softInk),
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

class _Episodes extends StatelessWidget {
  const _Episodes(this.episodes);
  final List<PeriodEpisodeDetail> episodes;

  @override
  Widget build(BuildContext context) {
    final minWidth = MediaQuery.textScalerOf(context).scale(52);
    return LayoutBuilder(
      builder: (context, constraints) {
        final columns = math.max(
          1,
          math.min(
            episodes.length,
            (constraints.maxWidth + 7) ~/ (minWidth + 7),
          ),
        );
        final width = (constraints.maxWidth - 7 * (columns - 1)) / columns;
        return Wrap(
          spacing: 7,
          runSpacing: 7,
          children: [
            for (final episode in episodes)
              SizedBox(width: width.floorToDouble(), child: _tile(episode)),
          ],
        );
      },
    );
  }

  Widget _tile(PeriodEpisodeDetail episode) {
    final flow = episode.heaviestFlow;
    return Semantics(
      container: true,
      label:
          '${formatShort(episode.start)}: ${episode.days} days, '
          'heaviest flow $flow',
      excludeSemantics: true,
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
            CustomPaint(size: const Size(14, 18), painter: _DropPainter(flow)),
            Text(
              '${episode.days}d',
              style: AppText.display(
                17,
                weight: 700,
                color: const Color(0xFF49323C),
                height: 1,
              ),
            ),
            Text(
              formatShort(episode.start),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AppText.sans(8, color: const Color(0xFF9B7F89)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The tilted drop, darker for heavier flow.
class _DropPainter extends CustomPainter {
  const _DropPainter(this.flow);
  final String flow;

  @override
  void paint(Canvas canvas, Size size) {
    final (w, h) = (size.width, size.height);
    canvas
      ..translate(w / 2, h / 2)
      ..rotate(42 * math.pi / 180)
      ..translate(-w / 2, -h / 2);
    final shape = RRect.fromRectAndCorners(
      Offset.zero & size,
      topLeft: Radius.elliptical(w * 0.7, h * 0.72),
      topRight: Radius.elliptical(w * 0.3, h * 0.37),
      bottomRight: Radius.elliptical(w * 0.62, h * 0.63),
      bottomLeft: Radius.elliptical(w * 0.38, h * 0.28),
    );
    final color = switch (flow) {
      'medium' => const Color(0xFFEC6F89),
      'heavy' => const Color(0xFFC84263),
      'clots' => const Color(0xFFBD3B60),
      _ => const Color(0xFFF29AAA),
    };
    canvas.drawRRect(shape, Paint()..color = color);
    if (flow == 'clots') {
      canvas.drawCircle(
        Offset(w * 0.35, h * 0.38),
        w * 0.2,
        Paint()..color = const Color(0xFF8D2F4D),
      );
    }
  }

  @override
  bool shouldRepaint(_DropPainter old) => old.flow != flow;
}

class _PatternCard extends StatelessWidget {
  const _PatternCard(this.pattern, {required this.open, required this.onTap});
  final PatternInsight pattern;
  final bool open;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final body = AppText.sans(12, color: _softInk, height: 1.5);
    return MergeSemantics(
      child: Semantics(
        expanded: open,
        child: Pressable(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            decoration: BoxDecoration(
              color: const Color(0xDBFFFFFF),
              border: Border.all(color: _line),
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(22),
                topRight: Radius.circular(22),
                bottomRight: Radius.circular(22),
                bottomLeft: Radius.circular(7),
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 14,
                  children: [
                    Expanded(
                      child: Text(
                        pattern.title,
                        style: AppText.sans(
                          15,
                          weight: 700,
                          color: _ink,
                          height: 1.35,
                        ),
                      ),
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: _mossSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        pattern.confidence.name.toUpperCase(),
                        semanticsLabel: pattern.confidence.name,
                        style: AppText.sans(
                          9,
                          weight: 800,
                          color: _moss,
                          tracking: 0.08,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Text(pattern.summary, style: body),
                if (open) ...[
                  const SizedBox(height: 8),
                  CustomPaint(
                    painter: const _DashedPainter(_line),
                    child: Padding(
                      padding: const EdgeInsets.only(top: 10),
                      child: Text.rich(
                        TextSpan(
                          children: [
                            const TextSpan(
                              text: 'Why this appeared\n',
                              style: TextStyle(fontWeight: FontWeight.w700),
                            ),
                            TextSpan(text: pattern.explanation),
                          ],
                        ),
                        style: body,
                      ),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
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
                    '${phase[0].toUpperCase()}${phase.substring(1)} · '
                    '${summary.cyclesObserved} Cycles',
                    semanticsLabel: '$phase · ${summary.cyclesObserved} cycles',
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

class _Meter extends StatelessWidget {
  const _Meter(this.signal, {required this.max});
  final SignalCount signal;
  final int max;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Padding(
      padding: const EdgeInsets.only(top: 13),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            spacing: 8,
            children: [
              Flexible(
                child: Text(
                  signal.name,
                  style: AppText.sans(11, weight: 700, color: _ink),
                ),
              ),
              Text(
                '${signal.count} days',
                style: AppText.sans(11, color: _ink),
              ),
            ],
          ),
          ClipRRect(
            borderRadius: BorderRadius.circular(999),
            child: Container(
              height: 7,
              color: _coralSoft,
              alignment: Alignment.centerLeft,
              child: FractionallySizedBox(
                widthFactor: signal.count / max,
                heightFactor: 1,
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    color: _coral,
                    borderRadius: BorderRadius.circular(999),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

class _PrintButton extends StatelessWidget {
  const _PrintButton({required this.onTap});
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    onTap: onTap,
    child: Opacity(
      opacity: onTap == null ? 0.35 : 1,
      child: Container(
        constraints: const BoxConstraints(minHeight: 52),
        alignment: Alignment.center,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
        decoration: BoxDecoration(
          color: _ink,
          borderRadius: BorderRadius.circular(17),
        ),
        child: Text(
          'Print or save as PDF',
          textAlign: TextAlign.center,
          style: AppText.sans(14, weight: 750, color: const Color(0xFFFFFFFF)),
        ),
      ),
    ),
  );
}
