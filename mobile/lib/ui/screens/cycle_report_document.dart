// The private cycle report: everything it says, worked out from the stored
// entries, and the same as a printed document. The "Full report" of For your
// doctor shares it.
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

/// Everything the report shows.
class CycleReportData {
  CycleReportData(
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

const cycleWindowNote =
    'The window stays fixed to the requested number and never fills missing cycles. Direction is descriptive, not a forecast.';
const cyclePhaseNote =
    'These are associations in your entries. They do not show that a phase caused a symptom and they do not diagnose a condition.';
const cycleFertilityNote =
    'BBT and OPK entries are shown as observations. Neither series identifies an exact ovulation moment or confirms pregnancy.';

String cycleContraceptionNote(CycleReportData data) =>
    'Contraception context for this window: '
    '${data.regimens.map(_regimenText).join(', ')}. Hormonal methods can '
    'suppress or reshape the bleeding pattern below — interpret accordingly.';

String cycleClosingNote(CycleReport report) =>
    '${report.methodology} Bring the original dates and details—not only '
    'this summary—to a healthcare appointment.';

/// The report on paper. Unlike the original's print it keeps the contraception
/// context and the closing note, because a reader needs both.
ReportDocument cycleReportDocument(CycleReportData data, ISODate today) {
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
      if (data.regimens.isNotEmpty)
        ReportParagraph(cycleContraceptionNote(data)),
      const ReportHeading('At a glance'),
      ReportRow('Average cycle · days', cycleNumber(report.averageCycleDays)),
      ReportRow('Completed cycles', '${report.completedCycleCount}'),
      ReportRow(
        'Cycle-length range · days',
        report.shortestCycleDays == null
            ? '—'
            : '${report.shortestCycleDays}–${report.longestCycleDays}',
      ),
      ReportRow(
        'Average logged bleeding days',
        cycleNumber(report.averageBleedingDays),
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
          '${cycleNumber(window.averageDays)} · ${window.trendDirection.id}',
        ),
      const ReportParagraph(cycleWindowNote),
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
      const ReportParagraph(cyclePhaseNote),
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
      const ReportParagraph(cycleFertilityNote),
      ReportParagraph(
        cycleClosingNote(report),
        title: 'Methodology and limits',
      ),
    ],
  );
}

String _regimenText(ContraceptionRegimen entry) {
  final end = entry.endDate;
  final until = end == null || end.isEmpty ? 'present' : formatShort(end);
  return '${contraceptionMethodLabels[entry.method]} '
      '(${formatShort(entry.startDate)}–$until)';
}

String cycleNumber(num? value) => value == null ? '—' : jsNumberText(value);
