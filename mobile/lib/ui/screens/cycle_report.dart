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
import '../../services/report_document.dart';
import '../components/basics.dart';
import '../components/health.dart';
import '../components/safety_banner.dart';
import '../theme.dart';
import 'cycle_report_export.dart';

class CycleReportScreen extends ConsumerStatefulWidget {
  const CycleReportScreen({super.key});

  @override
  ConsumerState<CycleReportScreen> createState() => _CycleReportScreenState();
}

class _CycleReportScreenState extends ConsumerState<CycleReportScreen>
    with ReportExport {
  String? _openEvidence;

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value;
    final regimens = ref.watch(regimensProvider).value;
    final data = logs == null || regimens == null
        ? null
        : _ReportModel(logs, regimens, today);

    return HealthPage(
      title: 'Private cycle report',
      backLabel: 'Close cycle report',
      actions: [
        // Android's print dialog already saves as PDF, so only iOS gets a
        // second button.
        if (defaultTargetPlatform == TargetPlatform.iOS)
          HealthIconButton(
            label: 'Share report',
            onTap: data == null
                ? null
                : () => shareReport(_printed(data, today)),
            child: const HealthGlyph('↗'),
          ),
        HealthIconButton(
          label: 'Export report',
          onTap: data == null ? null : () => printReport(_printed(data, today)),
          child: const PrinterIcon(),
        ),
      ],
      children: [
        if (exportError case final error?) ReportExportError(error),
        if (data == null)
          const HealthEmpty(
            'Building your report',
            'Your entries stay on this device while Selenya calculates the summary.',
          )
        else
          ..._report(data, today),
      ],
    );
  }

  List<Widget> _report(_ReportModel data, ISODate today) {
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
      HealthHero(
        kicker: 'Generated ${formatShort(today)}',
        title: 'Your cycle, in context.',
        children: [
          const SizedBox(height: 13),
          MergeSemantics(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.end,
              spacing: 6,
              children: [
                Text(
                  _number(report.averageCycleDays),
                  style: AppText.display(
                    60,
                    weight: 400,
                    color: HealthColors.ink,
                    height: 0.9,
                    tracking: -0.05,
                  ),
                ),
                Text(
                  'average days',
                  style: AppText.sans(13, color: HealthColors.softInk),
                ),
              ],
            ),
          ),
        ],
      ),
      if (data.regimens.isNotEmpty) HealthNote(_contraceptionNote(data)),
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 11,
        children: [
          HealthSectionHead(
            'At a glance',
            '${report.completedCycleCount} completed cycles',
            top: 8,
          ),
          HealthMetrics([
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
      HealthPanel(
        title: 'Six vs twelve cycles',
        aside: 'completed cycles only',
        children: [
          const SizedBox(height: 13),
          HealthMetrics([
            for (final window in [report.sixCycles, report.twelveCycles])
              (
                _number(window.averageDays),
                'latest ${window.windowCycles} · ${window.sampleSize} '
                    'available · ${window.trendDirection.id}',
              ),
          ]),
          const _MethodNote(_windowNote),
        ],
      ),
      HealthPanel(
        title: 'Cycle rhythm',
        aside: 'most recent',
        children: [
          if (data.cycles.isEmpty) ...const [
            SizedBox(height: 12),
            HealthEmpty(
              'No completed cycle yet',
              'Two period starts create the first cycle-length observation.',
            ),
          ] else
            HealthSpark(
              label: 'Recent cycle lengths',
              // On a scale of 45 days.
              [
                for (final cycle in data.cycles)
                  (
                    text: '${cycle.length}d',
                    share: cycle.length / 45,
                    spoken: '${cycle.length} days',
                  ),
              ],
            ),
        ],
      ),
      HealthPanel(
        title: 'Bleeding history',
        aside: '${report.bleedingTrend.sampleSize} logged episodes',
        children: [
          if (report.bleedingTrend.episodes.isEmpty) ...const [
            SizedBox(height: 12),
            HealthEmpty(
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
          HealthSectionHead(
            'Patterns in your entries',
            '${report.patterns.length} found',
            top: 8,
          ),
          const SizedBox(height: 11),
          if (report.patterns.isEmpty)
            const HealthEmpty(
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
      HealthPanel(
        title: 'Symptoms by phase',
        aside: 'complete check-ins only',
        children: [
          const SizedBox(height: 12),
          if (report.symptomPhaseSummaries.isEmpty)
            const HealthEmpty(
              'No comparable phase summary yet',
              'Mark check-ins complete so an unlogged day is never treated as symptom-free.',
            )
          else
            for (final (index, summary) in report.symptomPhaseSummaries.indexed)
              _PhaseRow(
                summary,
                last: index == report.symptomPhaseSummaries.length - 1,
              ),
          const _MethodNote(_phaseNote),
        ],
      ),
      HealthPanel(
        title: 'Most logged',
        aside: 'all time',
        children: [
          if (report.topSignals.isEmpty) ...[
            const SizedBox(height: 10),
            Text(
              'Symptoms, moods, and events will appear here after you log them.',
              style: healthLede,
            ),
          ] else ...[
            const SizedBox(height: 3),
            for (final signal in report.topSignals)
              _Meter(signal, max: report.topSignals.first.count),
          ],
        ],
      ),
      HealthPanel(
        title: 'Fertility observations',
        aside: 'plotting data, not confirmation',
        children: [
          const SizedBox(height: 13),
          HealthMetrics([
            (
              '${fertility.where((p) => p.bbtCelsius != null).length}',
              'BBT readings',
            ),
            (
              '${fertility.where((p) => p.opk == 'positive').length}',
              'positive OPK logs',
            ),
          ]),
          const _MethodNote(_fertilityNote),
        ],
      ),
      HealthNote(_closingNote(report)),
      HealthAction(
        'Print or save as PDF',
        onTap: () => printReport(_printed(data, today)),
      ),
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

const _windowNote =
    'The window stays fixed to the requested number and never fills missing cycles. Direction is descriptive, not a forecast.';
const _phaseNote =
    'These are associations in your entries. They do not show that a phase caused a symptom and they do not diagnose a condition.';
const _fertilityNote =
    'BBT and OPK entries are shown as observations. Neither series identifies an exact ovulation moment or confirms pregnancy.';

String _contraceptionNote(_ReportModel data) =>
    'Contraception context for this window: '
    '${data.regimens.map(_regimenText).join(', ')}. Hormonal methods can '
    'suppress or reshape the bleeding pattern below — interpret accordingly.';

String _closingNote(CycleReport report) =>
    '${report.methodology} Bring the original dates and details—not only '
    'this summary—to a healthcare appointment.';

/// The same report on paper. Unlike the original's print it keeps the
/// contraception context and the closing note, because a reader needs both.
ReportDocument _printed(_ReportModel data, ISODate today) {
  final report = data.report;
  final fertility = report.fertilitySignals;
  final safety = data.highestSafety;
  return ReportDocument(
    jobName: 'Selenya private cycle report',
    title: 'Private cycle report',
    subtitle: 'Generated ${formatShort(today)} · from self-reported data',
    blocks: [
      if (safety != null) ...[
        ReportHeading(safety.headline),
        ReportParagraph('${safety.action} ${safety.caveat}'),
        for (final (date, result) in data.flagged)
          ReportRow(formatShort(date), result.headline),
      ],
      if (data.regimens.isNotEmpty) ReportParagraph(_contraceptionNote(data)),
      const ReportHeading('At a glance'),
      ReportRow('Average cycle · days', _number(report.averageCycleDays)),
      ReportRow('Completed cycles', '${report.completedCycleCount}'),
      ReportRow(
        'Cycle-length range · days',
        report.shortestCycleDays == null
            ? '—'
            : '${report.shortestCycleDays}–${report.longestCycleDays}',
      ),
      ReportRow(
        'Average logged bleeding days',
        _number(report.averageBleedingDays),
      ),
      ReportRow(
        'Complete check-ins · last 90',
        '${report.completeness.completeCheckInDays} '
            '(${report.completeness.completeCoveragePercent}%)',
      ),
      const ReportHeading('Six vs twelve cycles'),
      for (final window in [report.sixCycles, report.twelveCycles])
        ReportRow(
          'Latest ${window.windowCycles} · ${window.sampleSize} available',
          '${_number(window.averageDays)} · ${window.trendDirection.id}',
        ),
      const ReportParagraph(_windowNote),
      const ReportHeading('Cycle rhythm'),
      if (data.cycles.isEmpty)
        const ReportParagraph('No completed cycle yet')
      else
        for (final cycle in data.cycles)
          ReportRow(
            'Cycle starting ${formatShort(cycle.start)}',
            '${cycle.length} days',
          ),
      const ReportHeading('Bleeding history'),
      if (report.bleedingTrend.episodes.isEmpty)
        const ReportParagraph('No flow episodes logged yet')
      else ...[
        for (final episode in report.bleedingTrend.episodes)
          ReportRow(
            formatShort(episode.start),
            '${episode.days} days · heaviest flow ${episode.heaviestFlow}',
          ),
        ReportParagraph(report.bleedingTrend.methodology),
      ],
      const ReportHeading('Patterns in your entries'),
      if (report.patterns.isEmpty)
        const ReportParagraph('No repeatable pattern yet')
      else
        for (final pattern in report.patterns)
          ReportParagraph(
            '${pattern.summary}\n${pattern.explanation}',
            title: '${pattern.title} · ${pattern.confidence.name} confidence',
          ),
      const ReportHeading('Symptoms by phase'),
      if (report.symptomPhaseSummaries.isEmpty)
        const ReportParagraph('No comparable phase summary yet')
      else
        for (final summary in report.symptomPhaseSummaries)
          ReportRow(
            '${summary.signal} · ${summary.phase.name} · '
                '${summary.cyclesObserved} cycles',
            '${summary.occurrences}/${summary.completedCheckInsInPhase} '
                'complete check-ins',
          ),
      const ReportParagraph(_phaseNote),
      const ReportHeading('Most logged'),
      if (report.topSignals.isEmpty)
        const ReportParagraph('None logged.')
      else
        for (final signal in report.topSignals)
          ReportRow(signal.name, '${signal.count} days'),
      const ReportHeading('Fertility observations'),
      ReportRow(
        'BBT readings',
        '${fertility.where((p) => p.bbtCelsius != null).length}',
      ),
      ReportRow(
        'Positive OPK logs',
        '${fertility.where((p) => p.opk == 'positive').length}',
      ),
      const ReportParagraph(_fertilityNote),
      ReportParagraph(_closingNote(report), title: 'Methodology and limits'),
    ],
  );
}

String _regimenText(ContraceptionRegimen entry) {
  final end = entry.endDate;
  final until = end == null || end.isEmpty ? 'present' : formatShort(end);
  return '${contraceptionMethodLabels[entry.method]} '
      '(${formatShort(entry.startDate)}–$until)';
}

String _number(num? value) => value == null ? '—' : jsNumberText(value);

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
    final body = AppText.sans(12, color: HealthColors.softInk, height: 1.5);
    return MergeSemantics(
      child: Semantics(
        expanded: open,
        child: Pressable(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.fromLTRB(18, 18, 18, 16),
            decoration: BoxDecoration(
              color: const Color(0xDBFFFFFF),
              border: Border.all(color: HealthColors.line),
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
                          color: HealthColors.ink,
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
                        color: HealthColors.mossSoft,
                        borderRadius: BorderRadius.circular(999),
                      ),
                      child: Text(
                        pattern.confidence.name.toUpperCase(),
                        semanticsLabel: pattern.confidence.name,
                        style: AppText.sans(
                          9,
                          weight: 800,
                          color: HealthColors.moss,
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
                    painter: const DashedPainter(HealthColors.line),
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
                  style: AppText.sans(11, weight: 700, color: HealthColors.ink),
                ),
              ),
              Text(
                '${signal.count} days',
                style: AppText.sans(11, color: HealthColors.ink),
              ),
            ],
          ),
          HealthMeter(signal.count / max),
        ],
      ),
    ),
  );
}
