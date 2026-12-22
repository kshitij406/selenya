// Port of app/src/components/DoctorReport.tsx and its styles.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/contraception.dart';
import '../../domain/daily_log.dart';
import '../../domain/date_range.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/prediction_context.dart';
import '../../domain/engine/stats.dart';
import '../../domain/health_profile.dart';
import '../../domain/js_text.dart';
import '../../domain/setting_keys.dart';
import '../../domain/taxonomy.dart';
import '../../services/report_document.dart';
import '../components/basics.dart';
import '../components/icons.dart';
import '../theme.dart';
import 'cycle_report_export.dart';

class DoctorReportScreen extends ConsumerStatefulWidget {
  const DoctorReportScreen({super.key});

  @override
  ConsumerState<DoctorReportScreen> createState() => _DoctorReportScreenState();
}

class _DoctorReportScreenState extends ConsumerState<DoctorReportScreen>
    with ReportExport {
  bool _mentalHealth = false;
  bool _sexualHealth = false;
  bool _fertilityTests = false;
  String _preset = defaultRangePreset;
  late ISODate _customStart = ref.read(todayProvider);
  late ISODate _customEnd = _customStart;

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value;
    final profile = ref.watch(profileProvider).value;
    final settings = ref.watch(settingsProvider).value;
    final regimens = ref.watch(regimensProvider).value;

    final data =
        logs == null || profile == null || settings == null || regimens == null
        ? null
        : _DoctorModel(
            logs: logs,
            profile: profile,
            settings: settings,
            regimens: regimens,
            today: today,
            preset: _preset,
            customStart: _customStart,
            customEnd: _customEnd,
          );

    return OverlayPage(
      title: 'Doctor’s report',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          // Android's print dialog already saves as PDF, so only iOS gets a
          // second button.
          if (defaultTargetPlatform == TargetPlatform.iOS)
            _HeadButton(
              '↗',
              label: 'Share report',
              onTap: data == null
                  ? null
                  : () => shareReport(_printed(data, today)),
            ),
          _HeadButton(
            null,
            label: 'Export report',
            onTap: data == null
                ? null
                : () => printReport(_printed(data, today)),
          ),
        ],
      ),
      child: data == null
          ? const SizedBox()
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: _report(data, today),
            ),
    );
  }

  List<Widget> _report(_DoctorModel data, ISODate today) {
    return [
      if (exportError case final error?) ...[
        ReportExportError(error),
        const SizedBox(height: 14),
      ],
      Semantics(
        header: true,
        child: Text(
          'Cycle summary',
          style: AppText.display(
            24,
            weight: 800,
            color: AppColors.ink900,
            height: 1.2,
          ),
        ),
      ),
      Text(_generated(data, today), style: AppText.muted),
      const SizedBox(height: 6),
      Text(
        'Covering ${describeRange(data.range)}',
        style: AppText.sans(13, weight: 650, color: AppColors.ink650),
      ),
      const SizedBox(height: 18),
      _rangeControls(data, today),
      const SizedBox(height: 20),
      _Controls(
        title: 'Sensitive sections to include',
        children: [
          _Toggle(
            'Mood and mental-health entries',
            value: _mentalHealth,
            first: true,
            onChanged: (value) => setState(() => _mentalHealth = value),
          ),
          _Toggle(
            'Sexual and intimacy entries',
            value: _sexualHealth,
            onChanged: (value) => setState(() => _sexualHealth = value),
          ),
          _Toggle(
            'Pregnancy and ovulation test entries',
            value: _fertilityTests,
            onChanged: (value) => setState(() => _fertilityTests = value),
          ),
        ],
      ),
      const SizedBox(height: 20),
      for (final (index, block) in _blocks(data).indexed)
        switch (block) {
          ReportHeading(:final text) => _Section(
            text,
            top: index == 0 ? 0 : 24,
          ),
          ReportRow(:final label, :final value) => _ReportRow(label, value),
          ReportParagraph(:final text) => Text(text, style: AppText.muted),
        },
      const SizedBox(height: 22),
      _Methodology(_methodology(data)),
      const SizedBox(height: 18),
      Text(_disclaimer, style: AppText.muted.copyWith(height: 1.5)),
    ];
  }

  /// The report's sections, on screen and on paper.
  List<ReportBlock> _blocks(_DoctorModel data) {
    final range = describeRange(data.range);
    final completeness = data.completeness;
    final bleeding = data.report.bleedingTrend.averageDays;
    final forecast = data.prediction;
    final nextPeriod = forecast.prediction.nextPeriodStart;
    return [
      const ReportHeading('Report metadata'),
      ReportRow('Selected range', range),
      ReportRow(
        'Entries within range',
        data.firstLogDate == null
            ? 'No dated entries'
            : '${formatShort(data.firstLogDate!)}–'
                  '${formatShort(data.lastLogDate!)} · ${data.loggedDays} days',
      ),
      ReportRow(
        'Complete check-ins · selected range',
        '${completeness.completeCheckInDays} of ${completeness.windowDays} days '
            '(${completeness.completeCoveragePercent}%)',
      ),
      ReportRow(
        'Any-entry days · selected range',
        '${completeness.daysWithAnyEntry} of ${completeness.windowDays} days '
            '(${completeness.entryCoveragePercent}%)',
      ),
      ReportRow('Current contraception context', data.contraception),
      const ReportHeading('Cycle history'),
      ReportRow('Periods logged', '${data.periodCount}'),
      ReportRow('Six-cycle average', _average(data.report.sixCycles)),
      ReportRow('Twelve-cycle average', _average(data.report.twelveCycles)),
      ReportRow(
        'Average bleeding',
        bleeding == null ? '—' : '${jsNumberText(bleeding)} logged days',
      ),
      ReportRow(
        'Cycle regularity',
        data.irregular.classification == 'insufficient-data'
            ? 'Not enough data'
            : '${data.irregular.classification} '
                  '(range ${data.irregular.rangeDays}d)',
      ),
      ReportRow(
        'Next period (estimate)',
        !forecast.periodForecast
            ? 'Paused for current context'
            : nextPeriod == null
            ? '—'
            : '${formatShort(nextPeriod)} '
                  '±${forecast.prediction.uncertaintyDays}d',
      ),
      const ReportHeading('Most-reported physical symptoms'),
      if (data.symptoms.isEmpty)
        const ReportParagraph('None logged.')
      else
        for (final item in data.symptoms)
          ReportRow(item.name, '${item.count}×'),
      const ReportHeading('Symptom-phase summary'),
      if (data.report.symptomPhaseSummaries.isEmpty)
        const ReportParagraph(
          'Not enough complete check-ins for a phase comparison.',
        )
      else
        for (final summary in data.report.symptomPhaseSummaries.take(8))
          ReportRow(
            '${summary.signal} · ${summary.phase.name}',
            '${summary.occurrences}/${summary.completedCheckInsInPhase} '
                'complete check-ins',
          ),
      if (_mentalHealth)
        ..._counts('Mood and mental-health entries', data.moods),
      if (_sexualHealth)
        ..._counts('Sexual and intimacy entries', [
          for (final item in data.intimacy)
            SignalCount(
              name: item.name.replaceAll('-', ' '),
              count: item.count,
            ),
        ]),
      if (_fertilityTests)
        ..._counts('Fertility-test observations', data.fertilityTests),
    ];
  }

  String _generated(_DoctorModel data, ISODate today) {
    final age = data.age;
    return 'Generated ${formatShort(today)}'
        '${age == null ? '' : ' · age ${jsNumberText(age)}'}'
        ' · from self-reported data';
  }

  ReportDocument _printed(_DoctorModel data, ISODate today) => ReportDocument(
    jobName: 'Selenya doctor report',
    title: 'Cycle summary',
    subtitle:
        '${_generated(data, today)}\nCovering ${describeRange(data.range)}',
    blocks: [
      ..._blocks(data),
      ReportParagraph(_methodology(data), title: 'Methodology and limits'),
      const ReportParagraph(_disclaimer),
    ],
  );

  Widget _rangeControls(_DoctorModel data, ISODate today) {
    final days = data.loggedDays;
    final earliest = data.earliestEntry;
    return _Controls(
      title: 'Date range',
      children: [
        const SizedBox(height: 1),
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: 'Report date range',
          child: Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final option in rangePresets)
                _RangeChip(
                  option.label,
                  selected: _preset == option.id,
                  onTap: () => setState(() {
                    // Custom starts from the window already on screen.
                    if (option.id == 'custom') {
                      _customStart = data.range.start;
                      _customEnd = data.range.end;
                    }
                    _preset = option.id;
                  }),
                ),
            ],
          ),
        ),
        if (_preset == 'custom') ...[
          const SizedBox(height: 14),
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: _DateField(
                  'From',
                  value: _customStart,
                  today: today,
                  onChanged: (value) => setState(() => _customStart = value),
                ),
              ),
              Expanded(
                child: _DateField(
                  'To',
                  value: _customEnd,
                  today: today,
                  onChanged: (value) => setState(() => _customEnd = value),
                ),
              ),
            ],
          ),
        ],
        const SizedBox(height: 14),
        Text(
          '$days logged ${days == 1 ? 'day' : 'days'} in this window of '
          '${rangeLengthDays(data.range)}'
          '${data.excludedCount > 0 ? ' · ${data.excludedCount} entries outside it are not included' : ''}'
          '${earliest == null ? '' : ' · tracking began ${formatShort(earliest)}'}',
          style: AppText.sans(12, color: AppColors.ink500, height: 1.5),
        ),
      ],
    );
  }
}

String _methodology(_DoctorModel data) =>
    'Every figure above except the next-period estimate describes only '
    '${describeRange(data.range)}; the estimate uses the full logged history. A shorter window '
    'means fewer completed cycles, not a change in the underlying data. '
    '${data.report.methodology} The six- and twelve-cycle values include '
    'only completed start-to-start cycles. Consecutive dates with a '
    'selected flow level are treated as one bleeding episode. BBT and OPK '
    'are observations and do not confirm an exact ovulation time. '
    '${data.datedContraception ? 'The current contraception context comes from the dated history '
              'and applies only from the dates shown.' : 'The current contraception context is not applied backward because no '
              'start date was recorded.'}';

const _disclaimer =
    'This summary is for discussion with a healthcare provider. Selenya is not a medical device, does not diagnose a condition, and does not establish why a pattern occurred. Bring original dates and details when they matter clinically.';

/// What the dated history says about [today]. It is newer than the answer from
/// setup, which has no dates.
String _datedContraception(List<ContraceptionRegimen> regimens, ISODate today) {
  bool ended(ContraceptionRegimen entry) => entry.endDate?.isNotEmpty ?? false;
  String name(ContraceptionRegimen entry) =>
      contraceptionMethodLabels[entry.method] ??
      entry.method.replaceAll('-', ' ');
  final active = [
    for (final entry in sortRegimens(regimens))
      if (entry.startDate.compareTo(today) <= 0 &&
          (!ended(entry) || entry.endDate!.compareTo(today) > 0))
        '${name(entry)} since ${formatShort(entry.startDate)}',
  ];
  if (active.isNotEmpty) return active.join(', ');
  final past = [
    for (final entry in regimens)
      if (ended(entry) && entry.endDate!.compareTo(today) <= 0) entry,
  ]..sort((a, b) => b.endDate!.compareTo(a.endDate!));
  final last = past.firstOrNull;
  return last == null
      ? 'None active'
      : 'None active. ${name(last)} ended ${formatShort(last.endDate!)}';
}

String _average(CycleWindowStatistics window) {
  final days = window.averageDays;
  return days == null
      ? '—'
      : '${jsNumberText(days)} days (${window.sampleSize} available)';
}

List<ReportBlock> _counts(String title, List<SignalCount> items) => [
  ReportHeading(title),
  if (items.isEmpty)
    const ReportParagraph('None logged.')
  else
    for (final item in items) ReportRow(item.name, '${item.count} days'),
];

/// How many days carry each value, most frequent first.
List<SignalCount> _countItems(Iterable<List<String>> rows) {
  final counts = <String, int>{};
  for (final row in rows) {
    for (final value in row.toSet()) {
      counts[value] = (counts[value] ?? 0) + 1;
    }
  }
  return [
    for (final MapEntry(:key, :value) in counts.entries)
      SignalCount(name: key, count: value),
  ]..sort((a, b) {
    final byCount = b.count - a.count;
    return byCount != 0 ? byCount : jsLocaleCompare(a.name, b.name);
  });
}

/// The report for one date window. Everything but the next-period estimate
/// describes only that window.
class _DoctorModel {
  _DoctorModel({
    required List<DailyLog> logs,
    required HealthProfile profile,
    required Map<String, String> settings,
    required List<ContraceptionRegimen> regimens,
    required ISODate today,
    required String preset,
    required ISODate customStart,
    required ISODate customEnd,
  }) {
    earliestEntry = logs.isEmpty
        ? null
        : logs
              .map((log) => log.date)
              .reduce((a, b) => a.compareTo(b) <= 0 ? a : b);
    range = resolveRange(
      preset: preset,
      today: today,
      customStart: customStart,
      customEnd: customEnd,
      earliestEntry: earliestEntry,
    );
    final inRange = [
      for (final log in logs)
        if (isWithinRange(log.date, range)) log,
    ];
    final allPeriodStarts = periodStartsFromLogs(logs);
    final periodStarts = filterDatesByRange(allPeriodStarts, range);

    // The forecast keeps the full history, so a narrow report window does not
    // degrade it.
    final ovulations = ovulationsFromLogs(logs);
    final entered = num.tryParse(settings[SK.cycleLength] ?? '') ?? 0;
    final typical = profile.cycle.typicalCycleLength ?? 0;
    prediction = applyPredictionContext(
      predict(
        EngineInput(
          periodStarts: allPeriodStarts,
          ovulations: ovulations,
          today: today,
        ),
        EngineOptions(
          baselineCycleLength: entered != 0
              ? entered
              : typical != 0
              ? typical
              : null,
        ),
      ),
      profile,
      completedCycles: completedCycles(allPeriodStarts).length,
      bbtShiftEstimateCount: ovulations.length,
      positiveOpkThisCycle: logs.any(
        (log) => log.date == today && log.opk == 'positive',
      ),
    );

    // Anchored to the end of the window, so a past range is not reported as
    // mostly unlogged.
    report = buildCycleReport(inRange, periodStarts, range.end);
    completeness = trackingCompleteness(
      inRange,
      range.end,
      rangeLengthDays(range),
    );
    irregular = irregularity(periodStarts);
    symptoms = symptomFrequency([
      for (final log in inRange)
        DailyLog({'date': log.date, 'symptoms': log.symptoms}),
    ]).take(8).toList();
    moods = _countItems(inRange.map((log) => log.moods ?? const []))
        .take(8)
        .toList();
    intimacy = _countItems(inRange.map(intimacyEventsOf)).take(8).toList();
    fertilityTests = _countItems([
      for (final log in inRange)
        [
          if (log.opk?.isNotEmpty ?? false) 'OPK: ${log.opk}',
          if (log.pregnancyTest?.isNotEmpty ?? false)
            'Pregnancy test: ${log.pregnancyTest}',
        ],
    ]).take(8).toList();

    final dates = [for (final log in inRange) log.date]..sort();
    firstLogDate = dates.firstOrNull;
    lastLogDate = dates.lastOrNull;
    loggedDays = dates.toSet().length;
    periodCount = periodStarts.length;
    excludedCount = logs.length - inRange.length;
    datedContraception = regimens.isNotEmpty;
    contraception = datedContraception
        ? _datedContraception(regimens, today)
        : profile.reproductive.contraception.replaceAll('-', ' ');

    final stored = profile.birthYear;
    final birthYear = stored != null && stored != 0
        ? stored
        : num.tryParse(settings[SK.birthYear] ?? '');
    final years = birthYear == null
        ? 0
        : int.parse(today.substring(0, 4)) - birthYear;
    age = years == 0 ? null : years;
  }

  late final DateWindow range;
  late final PersonalizedPrediction prediction;
  late final CycleReport report;
  late final TrackingCompleteness completeness;
  late final IrregularityReport irregular;
  late final List<SignalCount> symptoms;
  late final List<SignalCount> moods;
  late final List<SignalCount> intimacy;
  late final List<SignalCount> fertilityTests;
  late final ISODate? earliestEntry;
  late final ISODate? firstLogDate;
  late final ISODate? lastLogDate;
  late final int loggedDays;
  late final int periodCount;
  late final int excludedCount;
  late final String contraception;

  /// Whether it comes from the dated history, not from setup.
  late final bool datedContraception;
  late final num? age;
}

class _HeadButton extends StatelessWidget {
  const _HeadButton(this.glyph, {required this.label, required this.onTap});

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
        width: 38,
        height: 38,
        alignment: Alignment.center,
        decoration: BoxDecoration(
          color: const Color(0xB8FFFDF9),
          border: Border.all(color: AppColors.lineSoft),
          borderRadius: BorderRadius.circular(14),
        ),
        child: switch (glyph) {
          null => const PrinterIcon(),
          final glyph => Text(
            glyph,
            textScaler: TextScaler.noScaling,
            style: AppText.display(24, color: AppColors.ink800, height: 1),
          ),
        },
      ),
    ),
  );
}

class _Controls extends StatelessWidget {
  const _Controls({required this.title, required this.children});
  final String title;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: BoxDecoration(
      color: const Color(0xFFFFFAF7),
      border: Border.all(color: const Color(0x1734272E)),
      borderRadius: BorderRadius.circular(18),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Semantics(
          header: true,
          child: Text(title, style: AppText.sans(12, weight: 700)),
        ),
        const SizedBox(height: 9),
        ...children,
      ],
    ),
  );
}

class _RangeChip extends StatelessWidget {
  const _RangeChip(this.text, {required this.selected, required this.onTap});
  final String text;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => Pressable(
    label: text,
    toggled: selected,
    excludeChildSemantics: true,
    onTap: onTap,
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 7),
      decoration: BoxDecoration(
        color: selected ? AppColors.rose600 : const Color(0xB8FFFDF9),
        border: Border.all(
          color: selected ? const Color(0x00000000) : AppColors.lineSoft,
        ),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppText.sans(
          13,
          weight: 650,
          color: selected ? AppColors.onAccent : AppColors.ink800,
        ),
      ),
    ),
  );
}

class _DateField extends StatelessWidget {
  const _DateField(
    this.label, {
    required this.value,
    required this.today,
    required this.onChanged,
  });
  final String label;
  final ISODate value;
  final ISODate today;
  final ValueChanged<ISODate> onChanged;

  Future<void> _choose(BuildContext context) async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(1900),
      lastDate: dateOf(today),
      initialDate: dateOf(value),
      currentDate: dateOf(today),
      helpText: label,
    );
    if (picked != null) onChanged(isoDateOf(picked));
  }

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final text = DateFormat.yMd(locale).format(dateOf(value));
    return Pressable(
      label: '$label, $text',
      excludeChildSemantics: true,
      onTap: () => _choose(context),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 4,
        children: [
          Text(
            label.toUpperCase(),
            style: AppText.sans(
              10,
              weight: 800,
              color: AppColors.ink500,
              tracking: 0.07,
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 9),
            decoration: BoxDecoration(
              color: const Color(0xE6FFFDF9),
              border: Border.all(color: AppColors.lineSoft),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(text, style: AppText.sans(14)),
          ),
        ],
      ),
    );
  }
}

/// A labelled checkbox row.
class _Toggle extends StatelessWidget {
  const _Toggle(
    this.label, {
    required this.value,
    required this.onChanged,
    this.first = false,
  });
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;
  final bool first;

  @override
  Widget build(BuildContext context) => Pressable(
    label: label,
    toggled: value,
    excludeChildSemantics: true,
    scale: 1,
    onTap: () => onChanged(!value),
    child: Container(
      constraints: const BoxConstraints(minHeight: 40),
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: first
            ? null
            : const Border(top: BorderSide(color: Color(0x1234272E))),
      ),
      child: Row(
        spacing: 12,
        children: [
          Expanded(
            child: Text(
              label,
              style: AppText.sans(11, color: const Color(0xFF4E3E45)),
            ),
          ),
          Container(
            width: 18,
            height: 18,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: value ? const Color(0xFFE55D79) : const Color(0xFFFFFFFF),
              border: Border.all(
                color: value
                    ? const Color(0xFFE55D79)
                    : const Color(0xFF767676),
              ),
              borderRadius: BorderRadius.circular(3),
            ),
            child: value
                ? const LineIcon(
                    'M5 12.5l4.5 4.5L19 7',
                    size: 14,
                    strokeWidth: 3,
                    color: Color(0xFFFFFFFF),
                  )
                : null,
          ),
        ],
      ),
    ),
  );
}

class _Section extends StatelessWidget {
  const _Section(this.title, {this.top = 24});
  final String title;
  final double top;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(top: top, bottom: 10),
    child: Semantics(header: true, child: SectionLabel(title)),
  );
}

/// A label and its value. The value drops below the label when both do not fit.
class _ReportRow extends StatelessWidget {
  const _ReportRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      constraints: const BoxConstraints(minHeight: 54),
      alignment: Alignment.center,
      padding: const EdgeInsets.symmetric(vertical: 14),
      decoration: const BoxDecoration(
        border: Border(bottom: BorderSide(color: AppColors.lineSoft)),
      ),
      child: SizedBox(
        width: double.infinity,
        child: Wrap(
          alignment: WrapAlignment.spaceBetween,
          spacing: 12,
          runSpacing: 4,
          children: [
            Text(
              label,
              style: AppText.sans(13, weight: 650, color: AppColors.ink800),
            ),
            Text(value, style: AppText.muted.copyWith(fontWeight: .w700)),
          ],
        ),
      ),
    ),
  );
}

class _Methodology extends StatelessWidget {
  const _Methodology(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(14),
    decoration: const BoxDecoration(
      color: Color(0xFFFFF8E9),
      border: Border(left: BorderSide(color: Color(0xFFD59729), width: 3)),
    ),
    child: Text.rich(
      TextSpan(
        children: [
          const TextSpan(
            text: 'Methodology and limits\n',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          TextSpan(text: text),
        ],
      ),
      style: AppText.sans(10, color: const Color(0xFF75626C), height: 1.5),
    ),
  );
}
