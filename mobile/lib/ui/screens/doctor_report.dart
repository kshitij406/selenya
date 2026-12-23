// For your doctor: the paper as it will be shared, then what goes on it.
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/contraception.dart';
import '../../domain/daily_log.dart';
import '../../domain/date_range.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/forecast.dart';
import '../../domain/engine/patterns.dart';
import '../../domain/engine/prediction_context.dart';
import '../../domain/engine/stats.dart';
import '../../domain/health_profile.dart';
import '../../domain/js_text.dart';
import '../../domain/pregnancy_end.dart';
import '../../domain/setting_keys.dart';
import '../../domain/taxonomy.dart';
import '../../services/report_document.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/fields.dart';
import '../design/glyphs.dart';
import '../design/loading.dart';
import '../design/rows.dart';
import '../design/safety_check.dart' show pregnancyStrongPains;
import '../design/tokens.dart';
import 'cycle_report_document.dart';
import 'page_actions.dart';

class DoctorReportScreen extends ConsumerStatefulWidget {
  const DoctorReportScreen({super.key});

  @override
  ConsumerState<DoctorReportScreen> createState() => _DoctorReportScreenState();
}

class _DoctorReportScreenState extends ConsumerState<DoctorReportScreen>
    with PageActions {
  bool _mood = false;
  bool _sex = false;
  bool _tests = false;
  bool _full = false;
  bool _earlier = false;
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
    if (logs == null ||
        profile == null ||
        settings == null ||
        regimens == null) {
      return const LoadingPage(label: 'Loading your report');
    }
    final data = _DoctorModel(
      logs: logs,
      profile: profile,
      settings: settings,
      regimens: regimens,
      today: today,
      preset: _preset,
      customStart: _customStart,
      customEnd: _customEnd,
    );
    final paused = data.paused != null;
    final report = _full && !paused
        ? cycleReportDocument(
            CycleReportData(logs, regimens, today, profile),
            today,
          )
        : _summary(data, today);
    final soft = Palette.of(context).soft;
    // Android's print dialog already saves as PDF, so only iOS gets a share
    // button of its own.
    final ios = defaultTargetPlatform == TargetPlatform.iOS;

    return SubScreen(
      title: 'For your doctor',
      note: 'Check it before you share it',
      children: [
        _Paper(report),
        RowsCard(
          rows: [
            _datesRow(data, today),
            if (paused)
              SwitchRow(
                title: 'Earlier averages',
                text: 'Cycle averages from before the pregnancy',
                glyph: Glyphs.graphs,
                on: _earlier,
                onChanged: (on) => setState(() => _earlier = on),
              ),
            SwitchRow(
              title: 'Mood',
              text: 'Mood and mental-health entries',
              glyph: Glyphs.moods['Sad']!,
              tone: Tone.mood,
              on: _mood,
              onChanged: _full ? null : (on) => setState(() => _mood = on),
            ),
            SwitchRow(
              title: 'Sex',
              text: 'Sexual and intimacy entries',
              glyph: Glyphs.intimacy,
              on: _sex,
              onChanged: _full ? null : (on) => setState(() => _sex = on),
            ),
            SwitchRow(
              title: 'Tests',
              text: 'Pregnancy and ovulation test entries',
              glyph: Glyphs.test,
              on: _tests,
              onChanged: _full ? null : (on) => setState(() => _tests = on),
            ),
            // It is mostly averages and patterns.
            if (!paused)
              SwitchRow(
                title: 'Full report',
                text:
                    'All your entries, whatever the dates. Includes moods, '
                    'temperature and ovulation test counts and safety notices, '
                    'even if switched off. No sex or pregnancy test entries.',
                glyph: Glyphs.report,
                on: _full,
                onChanged: (on) => setState(() => _full = on),
              ),
          ],
        ),
        PillButton(
          ios ? 'Share as PDF' : 'Print or save as PDF',
          glyph: Glyphs.report,
          look: ButtonLook.dark,
          onTap: () => _export(report, share: ios),
        ),
        if (ios)
          PillButton(
            'Print',
            look: ButtonLook.plain,
            onTap: () => _export(report, share: false),
          ),
        Text(
          'The PDF is made on this phone.',
          textAlign: TextAlign.center,
          style: TypeScale.small.copyWith(color: soft),
        ),
      ],
    );
  }

  Future<void> _export(ReportDocument report, {required bool share}) {
    final failure = share
        ? 'The share sheet could not open. Please try again.'
        : 'The report export sheet could not open. Please try again.';
    return run(() async {
      final reports = ref.read(reportsProvider);
      try {
        await (share ? reports.share(report) : reports.print(report));
      } on Object {
        // An error from making the PDF could quote what is in it.
        return failure;
      }
      return null;
    }, failure: failure);
  }

  Widget _datesRow(_DoctorModel data, ISODate today) {
    final days = data.loggedDays;
    final earliest = data.earliestEntry;
    return CardRow(
      title: _rangeName(_preset),
      text: _full
          ? 'Not used in the full report'
          : '$days logged ${days == 1 ? 'day' : 'days'} in this window of '
                '${rangeLengthDays(data.range)}'
                '${_outside(data.excludedCount)}'
                '${earliest == null ? '' : ' · tracking began ${formatShort(earliest)}'}',
      glyph: Glyphs.calendar,
      onTap: _full
          ? null
          : () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => _DatesPage(
                  today: today,
                  preset: _preset,
                  // Custom starts from the window already on screen.
                  start: data.range.start,
                  end: data.range.end,
                  onChanged: (preset, start, end) => setState(() {
                    _preset = preset;
                    _customStart = start;
                    _customEnd = end;
                  }),
                ),
              ),
            ),
    );
  }

  /// The summary, on screen and on paper.
  ReportDocument _summary(_DoctorModel data, ISODate today) {
    final age = data.age;
    return ReportDocument(
      jobName: 'Selenya doctor report',
      title: 'Cycle summary',
      subtitle:
          'Generated ${formatShort(today)}'
          '${age == null ? '' : ' · age ${jsNumberText(age)}'}'
          ' · from self-reported data\n'
          'Covering ${describeRange(data.range)}',
      blocks: [
        ..._blocks(data),
        ReportParagraph(_methodology(data), title: 'Methodology and limits'),
        const ReportParagraph(_disclaimer),
      ],
    );
  }

  /// While tracking is paused after a pregnancy: what was logged, and nothing
  /// that is worked out from cycles unless it was asked for.
  List<ReportBlock> _pausedBlocks(_DoctorModel data) {
    final bleeding = data.report.bleedingTrend.episodes;
    final cycles = data.report;
    return [
      const ReportHeading('Report metadata'),
      ReportRow('Selected range', describeRange(data.range)),
      ReportRow('Days with an entry', _days(data.loggedDays)),
      ReportRow('Current contraception context', data.contraception),
      const ReportHeading('Bleeding'),
      if (bleeding.isEmpty)
        const ReportParagraph('None logged.')
      else
        for (final episode in bleeding)
          ReportRow(
            '${formatShort(episode.start)} · ${_days(episode.days)}',
            'heaviest flow ${episode.heaviestFlow}',
          ),
      const ReportHeading('Pain'),
      if (data.pains.isEmpty)
        const ReportParagraph('None logged.')
      else
        for (final pain in data.pains)
          ReportRow(
            pain.name,
            '${_days(pain.days)}'
            '${pain.severe == 0 ? '' : ', severe on ${pain.severe}'}',
          ),
      const ReportHeading('Other symptoms'),
      if (data.otherSymptoms.isEmpty)
        const ReportParagraph('None logged.')
      else
        for (final item in data.otherSymptoms)
          ReportRow(item.name, _days(item.count)),
      if (_earlier) ...[
        const ReportHeading('Averages from before the pregnancy'),
        ReportRow('Six-cycle average', _average(cycles.sixCycles)),
        ReportRow('Twelve-cycle average', _average(cycles.twelveCycles)),
        ReportRow('Cycle regularity', _regularity(data.irregular)),
      ],
    ];
  }

  List<ReportBlock> _blocks(_DoctorModel data) {
    if (data.paused != null) {
      return [
        ..._pausedBlocks(data),
        if (_mood) ..._counts('Mood and mental-health entries', data.moods),
        if (_sex) ..._counts('Sexual and intimacy entries', data.intimacy),
        if (_tests)
          ..._counts('Fertility-test observations', data.fertilityTests),
      ];
    }
    final completeness = data.completeness;
    final bleeding = data.report.bleedingTrend.averageDays;
    final forecast = data.prediction;
    final nextPeriod = forecast.prediction.nextPeriodStart;
    return [
      const ReportHeading('Report metadata'),
      ReportRow('Selected range', describeRange(data.range)),
      ReportRow(
        'Entries within range',
        data.firstLogDate == null
            ? 'No dated entries'
            : '${formatShort(data.firstLogDate!)}–'
                  '${formatShort(data.lastLogDate!)} · '
                  '${_days(data.loggedDays)}',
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
        bleeding == null ? _unknown : '${jsNumberText(bleeding)} days',
      ),
      ReportRow('Cycle regularity', _regularity(data.irregular)),
      if (data.report.leftOutGaps.isNotEmpty)
        ReportParagraph(
          leftOutNote(data.report.leftOutGaps),
          title: 'Gaps left out',
        ),
      ReportRow(
        'Next period (estimate)',
        !forecast.periodForecast
            ? 'Paused for current context'
            : nextPeriod == null
            ? _unknown
            : '${formatShort(nextPeriod)} '
                  '±${_days(forecast.prediction.uncertaintyDays)}',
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
            '${summary.signal} · ${summary.phase.label}',
            '${summary.occurrences}/${summary.completedCheckInsInPhase} '
                'complete check-ins',
          ),
      if (_mood) ..._counts('Mood and mental-health entries', data.moods),
      if (_sex) ..._counts('Sexual and intimacy entries', data.intimacy),
      if (_tests)
        ..._counts('Fertility-test observations', data.fertilityTests),
    ];
  }
}

/// The report as white paper with dark text, in light and dark mode.
class _Paper extends StatelessWidget {
  const _Paper(this.report);
  final ReportDocument report;

  @override
  Widget build(BuildContext context) {
    const paper = Palette.light;
    final quiet = TypeScale.caption.copyWith(color: paper.soft);
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: paper.card,
        borderRadius: BorderRadius.circular(10),
        boxShadow: [
          BoxShadow(
            color: Palette.of(context).shadow,
            blurRadius: 28,
            offset: const Offset(0, 8),
          ),
        ],
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(color: paper.ink),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Semantics(
              header: true,
              child: Text(report.title, style: TypeScale.cardTitle),
            ),
            const SizedBox(height: 4),
            for (final line in report.subtitle.split('\n'))
              Text(line, style: quiet),
            for (final block in report.blocks)
              switch (block) {
                ReportHeading(:final text) => Padding(
                  padding: const EdgeInsets.only(top: 16, bottom: 6),
                  child: Semantics(
                    header: true,
                    child: Text(
                      text,
                      style: TypeScale.small.copyWith(
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                ),
                ReportRow(:final label, :final value) => _PaperRow(
                  label,
                  value,
                ),
                ReportParagraph(:final title, :final text) => Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (title != null)
                        Text(
                          title,
                          style: TypeScale.caption.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      Text(text, style: quiet),
                    ],
                  ),
                ),
              },
          ],
        ),
      ),
    );
  }
}

/// A label and its value. The value drops below the label when both do not fit.
class _PaperRow extends StatelessWidget {
  const _PaperRow(this.label, this.value);
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: Palette.light.line)),
      ),
      child: Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 12,
        children: [
          Text(label, style: TypeScale.label.copyWith(fontWeight: .w400)),
          Text(value, style: TypeScale.label.copyWith(fontWeight: .w700)),
        ],
      ),
    ),
  );
}

/// Which days the summary covers. A choice goes back at once, except Custom,
/// which first needs its two dates.
class _DatesPage extends StatefulWidget {
  const _DatesPage({
    required this.today,
    required this.preset,
    required this.start,
    required this.end,
    required this.onChanged,
  });
  final ISODate today;
  final String preset;
  final ISODate start;
  final ISODate end;
  final void Function(String preset, ISODate start, ISODate end) onChanged;

  @override
  State<_DatesPage> createState() => _DatesPageState();
}

class _DatesPageState extends State<_DatesPage> {
  late String _preset = widget.preset;
  late ISODate _start = widget.start;
  late ISODate _end = widget.end;

  void _set({String? preset, ISODate? start, ISODate? end}) {
    setState(() {
      _preset = preset ?? _preset;
      _start = start ?? _start;
      _end = end ?? _end;
    });
    widget.onChanged(_preset, _start, _end);
  }

  Widget _date(String title, ISODate value, ValueChanged<ISODate> onChanged) =>
      DateRow(
        title: title,
        value: value,
        today: widget.today,
        first: '1900-01-01',
        last: widget.today,
        canClear: false,
        onChanged: onChanged,
      );

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'Dates',
    children: [
      RowsCard(
        rows: [
          for (final option in rangePresets)
            CheckRow(
              title: option.label,
              selected: _preset == option.id,
              onTap: () {
                _set(preset: option.id);
                if (option.id != 'custom') Navigator.of(context).pop();
              },
            ),
        ],
      ),
      if (_preset == 'custom')
        DesignCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              _date('From', _start, (value) => _set(start: value)),
              const RowLine(),
              _date('To', _end, (value) => _set(end: value)),
              const SizedBox(height: 8),
              Text(
                'Covering ${describeRange(resolveRange(preset: 'custom', today: widget.today, customStart: _start, customEnd: _end))}',
                style: TypeScale.small.copyWith(
                  color: Palette.of(context).soft,
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

String _rangeName(String preset) => switch (preset) {
  'all' => 'All time',
  'custom' => 'Custom dates',
  _ => 'Last ${rangePresets.firstWhere((item) => item.id == preset).label}',
};

const _unknown = 'Not enough data';

String _days(num count) =>
    '${jsNumberText(count)} ${count == 1 ? 'day' : 'days'}';

String _outside(int count) => switch (count) {
  0 => '',
  1 => ' · 1 entry outside it is not included',
  _ => ' · $count entries outside it are not included',
};

String _regularity(IrregularityReport report) {
  final name = switch (report.classification) {
    'regular' => 'Regular',
    'somewhat-irregular' => 'Somewhat irregular',
    'irregular' => 'Irregular',
    _ => null,
  };
  return name == null ? _unknown : '$name (range ${_days(report.rangeDays)})';
}

String _methodology(_DoctorModel data) => data.paused != null
    ? 'Everything above was logged by the user and describes only '
          '${describeRange(data.range)}. Predictions, averages and patterns '
          'are left out because tracking is paused after a pregnancy. '
          'Consecutive dates with a selected flow level are shown as one '
          'bleeding episode, which is not always a period.'
    : 'Every figure above except the next-period estimate describes only '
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

String _methodName(String method) =>
    contraceptionMethodLabels[method] ?? method.replaceAll('-', ' ');

/// What the dated history says about [today]. It is newer than the answer from
/// setup, which has no dates.
String _datedContraception(List<ContraceptionRegimen> regimens, ISODate today) {
  bool ended(ContraceptionRegimen entry) => entry.endDate?.isNotEmpty ?? false;
  final active = [
    for (final entry in sortRegimens(regimens))
      if (entry.startDate.compareTo(today) <= 0 &&
          (!ended(entry) || entry.endDate!.compareTo(today) > 0))
        '${_methodName(entry.method)} since ${formatShort(entry.startDate)}',
  ];
  if (active.isNotEmpty) return active.join(', ');
  final past = [
    for (final entry in regimens)
      if (ended(entry) && entry.endDate!.compareTo(today) <= 0) entry,
  ]..sort((a, b) => b.endDate!.compareTo(a.endDate!));
  if (past.isEmpty) return 'None active';
  final last = past.first;
  return 'None active. ${_methodName(last.method)} ended '
      '${formatShort(last.endDate!)}';
}

String _average(CycleWindowStatistics window) {
  final days = window.averageDays;
  return days == null
      ? _unknown
      : '${jsNumberText(days)} days (${window.sampleSize} available)';
}

List<ReportBlock> _counts(String title, List<SignalCount> items) => [
  ReportHeading(title),
  if (items.isEmpty)
    const ReportParagraph('None logged.')
  else
    for (final item in items) ReportRow(item.name, _days(item.count)),
];

/// The words for a stored id, or the id itself when there are none.
String _labelOf(List<TaxonomyOption> options, String id) {
  for (final option in options) {
    if (option.id == id) return option.label;
  }
  return id.replaceAll('-', ' ');
}

/// "Positive" in the middle of a sentence.
String _result(String id) => switch (id) {
  'not-taken' => 'not taken',
  'faint' => 'faint line',
  _ => id,
};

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
    final ended = endedPregnancy(profile);
    paused = ended != null && ended.paused ? ended : null;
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
    final allPeriodStarts = periodStartsFromLogs(logs, today: today);
    // Bleeding during and after the pregnancy does not count as a cycle.
    final pregnancyStart =
        paused?.dating?['gestationalStart'] as String? ??
        paused?.lmp ??
        paused?.date;
    final periodStarts = [
      for (final start in filterDatesByRange(allPeriodStarts, range))
        if (pregnancyStart == null || start.compareTo(pregnancyStart) <= 0)
          start,
    ];

    // The forecast keeps the full history, so a narrow report window does not
    // degrade it.
    prediction = Forecast(
      today: today,
      logs: logs,
      profile: profile,
      regimens: regimens,
    ).context;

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
    pains = _painDays(inRange);
    otherSymptoms = [
      for (final item in symptomFrequency([
        for (final log in inRange)
          DailyLog({'date': log.date, 'symptoms': log.symptoms}),
      ]))
        if (!pregnancyStrongPains.contains(item.name)) item,
    ].take(8).toList();
    moods = _countItems(inRange.map((log) => log.moods ?? const []))
        .take(8)
        .toList();
    intimacy = [
      for (final item in _countItems(inRange.map(intimacyEventsOf)).take(8))
        SignalCount(name: _labelOf(sexOptions, item.name), count: item.count),
    ];
    fertilityTests = _countItems([
      for (final log in inRange)
        [
          if (log.opk?.isNotEmpty ?? false)
            'Ovulation test: ${_result(log.opk!)}',
          if (log.pregnancyTest?.isNotEmpty ?? false)
            'Pregnancy test: ${_result(log.pregnancyTest!)}',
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
        : _methodName(profile.reproductive.contraception);

    final stored = profile.birthYear;
    final birthYear = stored != null && stored != 0
        ? stored
        : num.tryParse(settings[SK.birthYear] ?? '');
    final years = birthYear == null
        ? 0
        : int.parse(today.substring(0, 4)) - birthYear;
    age = years == 0 ? null : years;
  }

  /// The pregnancy after which tracking is still paused.
  late final EndedPregnancy? paused;
  late final List<({String name, int days, int severe})> pains;
  late final List<SignalCount> otherSymptoms;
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

/// Every kind of pain that opens the safety questions, the most frequent first.
List<({String name, int days, int severe})> _painDays(List<DailyLog> logs) {
  final found = [
    for (final name in pregnancyStrongPains)
      (
        name: name,
        days: logs.where((log) => log.symptoms?.contains(name) ?? false).length,
        severe: logs
            .where(
              (log) =>
                  (log.symptoms?.contains(name) ?? false) &&
                  (log.symptomRatings?[name] as Map?)?['severity'] == 'severe',
            )
            .length,
      ),
  ];
  return [
    for (final item in found)
      if (item.days > 0) item,
  ]..sort((a, b) => b.days.compareTo(a.days));
}
