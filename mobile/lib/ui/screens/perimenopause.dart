// Perimenopause: what was felt most, the symptom score, cycle changes and
// reading.
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/perimenopause_relief.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/perimenopause.dart';
import '../../domain/engine/stats.dart';
import '../../domain/js_math.dart';
import '../../domain/taxonomy.dart';
import '../design/grow_route.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/fields.dart';
import '../design/glyphs.dart';
import '../design/history_row.dart';
import '../design/loading.dart';
import '../design/petal.dart';
import '../design/petal_chart.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import 'log.dart' show openLog;

typedef _Symptom = ({String name, int activeDays, ISODate latestDate});

/// Observations that are about cycle lengths, so the cycles are drawn.
const _lengthObservations = {'cycle-variation', 'cycle-lengths', 'long-gap'};

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(GrowRoute<void>(builder: (_) => page));

String _short(BuildContext context, ISODate date) =>
    formatShort(date, Localizations.localeOf(context).toString());

String _count(int number, String one) =>
    '$number ${number == 1 ? one : '${one}s'}';

TextStyle _soft(BuildContext context) =>
    TypeScale.small.copyWith(color: Palette.of(context).soft);

List<_Symptom> _recentSymptoms(List<DailyLog> logs, ISODate today) {
  final windowStart = addDays(today, -27);
  final dates = <String, Set<ISODate>>{};
  for (final log in logs) {
    if (log.date.compareTo(windowStart) < 0 || log.date.compareTo(today) > 0) {
      continue;
    }
    for (final signal in [...?log.symptoms, ...?log.moods]) {
      if (periSymptoms.contains(signal)) {
        (dates[signal] ??= {}).add(log.date);
      }
    }
  }
  final symptoms = [
    for (final MapEntry(:key, :value) in dates.entries)
      (name: key, activeDays: value.length, latestDate: value.max),
  ];
  mergeSort(
    symptoms,
    compare: (a, b) => a.activeDays != b.activeDays
        ? b.activeDays - a.activeDays
        : b.latestDate.compareTo(a.latestDate),
  );
  return symptoms;
}

class PerimenopauseScreen extends ConsumerWidget {
  const PerimenopauseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value;
    if (logs == null) {
      return const LoadingPage(label: 'Reading your private log');
    }
    final starts = periodStartsFromLogs(logs, today: today);
    final summary = buildPerimenopauseSummary(logs, starts, today);
    final current = summary.current;

    return SubScreen(
      title: 'Perimenopause',
      note: 'Last 28 days',
      children: [
        _FeltCard(_recentSymptoms(logs, today), current.loggedDays),
        PillButton(
          current.loggedDays > 0
              ? 'Update today’s check-in'
              : 'Start a check-in',
          glyph: Glyphs.edit,
          onTap: () {
            // Log opens over the page underneath, once this one has closed.
            final navigator = Navigator.of(context)..pop();
            openLog(navigator.context, today);
          },
        ),
        _ScoreCard(summary, periMonthlyTimeline(logs, today)),
        _CyclesCard(summary.observations, logs, starts),
        RowsCard(
          rows: [
            CardRow(
              title: 'To ask your doctor',
              text: 'Questions for a clinician',
              glyph: Glyphs.help,
              onTap: () => _push(context, const _QuestionsPage()),
            ),
            CardRow(
              title: 'What can help',
              text: 'Advice by topic, with sources',
              glyph: Glyphs.article,
              onTap: () => _push(context, const _HelpPage()),
            ),
            CardRow(
              title: 'Symptom groups',
              text: 'Share of logged days',
              glyph: Glyphs.trackers,
              onTap: () => _push(context, _GroupsPage(current.domains)),
            ),
            CardRow(
              title: 'Sources',
              glyph: Glyphs.info,
              onTap: () => _push(context, const _SourcesPage()),
            ),
          ],
        ),
        Text(
          'Private on-device summary. Not a diagnosis.\n'
          '${summary.methodology}',
          textAlign: TextAlign.center,
          style: _soft(context),
        ),
      ],
    );
  }
}

/// A petal per tracked symptom, filled by the share of logged days it was on.
class _FeltCard extends StatelessWidget {
  const _FeltCard(this.symptoms, this.loggedDays);
  final List<_Symptom> symptoms;
  final int loggedDays;

  @override
  Widget build(BuildContext context) {
    final soft = _soft(context);
    return DesignCard(
      title: 'What you felt most',
      glyph: Glyphs.perimenopause,
      tone: Tone.body,
      child: symptoms.isEmpty
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.s8,
              children: [
                Text(
                  'No tracked midlife symptoms in this window',
                  style: TypeScale.heading,
                ),
                Text(
                  'This means none were logged; it does not mean none occurred.',
                  style: soft,
                ),
                Text(
                  'Check in over time to see how often temperature, sleep, '
                  'focus, mood, and body changes appear in your own log.',
                  style: soft,
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, box) {
                // Three in a row once a fourth would leave one or two alone below.
                final columns = TypeScale.isLarge(context)
                    ? 2
                    : symptoms.length > 4
                    ? 3
                    : 4;
                final width = (box.maxWidth - (columns - 1) * 8) / columns;
                return Wrap(
                  alignment: WrapAlignment.center,
                  spacing: Space.s8,
                  runSpacing: Space.s16,
                  children: [
                    for (final symptom in symptoms)
                      SizedBox(width: width, child: _petal(context, symptom)),
                  ],
                );
              },
            ),
    );
  }

  Widget _petal(BuildContext context, _Symptom symptom) {
    final tone = Glyphs.moods.containsKey(symptom.name) ? Tone.mood : Tone.body;
    final soft = Palette.of(context).soft;
    return MergeSemantics(
      child: Column(
        children: [
          FillPetal(
            level: math.min(1, symptom.activeDays / math.max(1, loggedDays)),
            tone: tone,
            tinted: true,
            glyph:
                Glyphs.symptoms[symptom.name] ??
                Glyphs.moods[symptom.name] ??
                Glyphs.perimenopause,
            width: 66,
            height: 110,
          ),
          const SizedBox(height: Space.s8),
          Text(
            symptom.name,
            textAlign: TextAlign.center,
            style: TypeScale.label,
          ),
          Text(
            _count(symptom.activeDays, 'day'),
            textAlign: TextAlign.center,
            style: TypeScale.label.copyWith(
              color: Palette.of(context).tone(tone).text,
            ),
          ),
          Text(
            'Latest ${_short(context, symptom.latestDate)}',
            textAlign: TextAlign.center,
            style: TypeScale.caption.copyWith(color: soft),
          ),
        ],
      ),
    );
  }
}

/// The score of the last six windows of 28 days. A tap reads one.
class _ScoreCard extends StatefulWidget {
  const _ScoreCard(this.summary, this.windows);
  final PerimenopauseSummary summary;

  /// The oldest first.
  final List<PeriWindowSummary> windows;

  @override
  State<_ScoreCard> createState() => _ScoreCardState();
}

class _ScoreCardState extends State<_ScoreCard> {
  int? _tapped;

  @override
  Widget build(BuildContext context) {
    final soft = _soft(context);
    final current = widget.summary.current;
    final logged = current.loggedDays;
    final last = widget.windows.length - 1;
    final selected = _tapped ?? last;
    final window = widget.windows[selected];
    return DesignCard(
      title: 'Symptom score',
      glyph: Glyphs.graphs,
      tone: Tone.body,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          Semantics(
            label: '${current.score} out of 100',
            excludeSemantics: true,
            child: BigNumber('${current.score}', size: 44, unit: 'of 100'),
          ),
          Text(
            logged == 0
                ? 'Ready for your first check-in'
                : current.score == 0
                ? 'No tracked symptoms on logged days'
                : 'Your logged pattern is ready',
            style: TypeScale.heading,
          ),
          Text(
            logged > 0
                ? 'Calculated across ${_count(logged, 'logged day')} with '
                      '${current.trackingCoverage}% calendar coverage.'
                : 'Add symptoms on a few days to create a personal, '
                      'descriptive baseline.',
            style: soft,
          ),
          Text(switch (widget.summary.trend) {
            PeriTrend.increasing =>
              'More symptom burden than the prior 28 days',
            PeriTrend.easing => 'Less symptom burden than the prior 28 days',
            PeriTrend.steady => 'Similar to the prior 28 days',
            PeriTrend.notEnoughData => 'Log 5+ days in each window to compare',
          }, style: TypeScale.small),
          const SizedBox(height: Space.s4),
          PetalChart(
            tone: Tone.body,
            fromZero: true,
            height: 100,
            selected: selected,
            onSelect: (index) => setState(() => _tapped = index),
            petals: [
              for (final window in widget.windows)
                ChartPetal(
                  value: window.score,
                  // Only the month where large text leaves no room for the day.
                  label: TypeScale.isLarge(context)
                      ? DateFormat.MMM(
                          Localizations.localeOf(context).toString(),
                        ).format(dateOf(window.end))
                      : _short(context, window.end),
                  description:
                      '28-day window: ${_short(context, window.start)} to '
                      '${_short(context, window.end)}, ${window.score} burden '
                      'score',
                ),
            ],
          ),
          Text(
            '${_short(context, window.start)} to '
            '${_short(context, window.end)}: '
            '${window.loggedDays == 0 ? 'nothing logged' : '${window.score} of 100'}',
            style: soft,
          ),
        ],
      ),
    );
  }
}

class _CyclesCard extends StatelessWidget {
  const _CyclesCard(this.observations, this.logs, this.starts);
  final List<PeriObservation> observations;
  final List<DailyLog> logs;
  final List<ISODate> starts;

  @override
  Widget build(BuildContext context) {
    final soft = _soft(context);
    final p = Palette.of(context);
    final draw = observations.any(
      (item) => _lengthObservations.contains(item.id),
    );
    // The same six cycles the engine looks at.
    final cycles = takeLast(comparableCycles(starts.toSet().sorted()), 6);
    final flow = {
      for (final log in logs)
        if (log.flow?.isNotEmpty ?? false) log.date,
    };
    final slots = cycles.isEmpty ? 0 : cycles.map((cycle) => cycle.length).max;
    return DesignCard(
      title: 'Cycle observations',
      glyph: Glyphs.drop,
      tone: Tone.period,
      trailing: 'Descriptive only',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          if (observations.isEmpty) ...[
            Text('No strong cycle marker yet', style: TypeScale.heading),
            Text(
              'Continue logging dates and flow. A quiet summary is not proof '
              'that a transition is or is not happening.',
              style: soft,
            ),
          ],
          for (final observation in observations)
            MergeSemantics(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(observation.title, style: TypeScale.heading),
                  Text(observation.detail, style: soft),
                  if (observation.worthDiscussing)
                    Row(
                      spacing: Space.s8,
                      children: [
                        GlyphIcon(Glyphs.info, size: 16, color: p.ink),
                        Flexible(
                          child: Text(
                            'Worth discussing',
                            style: TypeScale.heading,
                          ),
                        ),
                      ],
                    ),
                ],
              ),
            ),
          if (draw)
            for (final cycle in cycles)
              HistoryRow(
                name: _short(context, cycle.start),
                length: _count(cycle.length, 'day'),
                slots: slots,
                days: [
                  for (var day = 0; day < cycle.length; day++)
                    flow.contains(addDays(cycle.start, day))
                        ? const DayMark.period()
                        : const DayMark.ordinary(),
                ],
              ),
        ],
      ),
    );
  }
}

/// A short list, one point per line.
class _Points extends StatelessWidget {
  const _Points(this.points);
  final List<String> points;

  @override
  Widget build(BuildContext context) => Column(
    spacing: Space.s8,
    children: [
      for (final point in points)
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Space.s8,
          children: [
            const ExcludeSemantics(child: Text('•')),
            Expanded(child: Text(point)),
          ],
        ),
    ],
  );
}

class _QuestionsPage extends StatelessWidget {
  const _QuestionsPage();

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'To ask your doctor',
    wraps: true,
    children: [
      for (final relief in perimenopauseRelief)
        DesignCard(title: relief.title, child: _Points(relief.askAbout)),
    ],
  );
}

class _HelpPage extends StatelessWidget {
  const _HelpPage();

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'What can help',
    children: [
      RowsCard(
        rows: [
          for (final relief in perimenopauseRelief)
            CardRow(
              key: ValueKey(relief.id),
              title: relief.title,
              glyph: Glyphs.article,
              onTap: () => _push(context, _TopicPage(relief)),
            ),
        ],
      ),
    ],
  );
}

class _TopicPage extends ConsumerWidget {
  const _TopicPage(this.relief);
  final ReliefOption relief;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SubScreen(
    title: relief.title,
    wraps: true,
    children: [
      DesignCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s12,
          children: [Text(relief.intro), _Points(relief.tryNow)],
        ),
      ),
      DesignCard(
        title: 'Questions for a clinician',
        child: _Points(relief.askAbout),
      ),
      RowsCard(
        rows: [
          LinkRow(
            'Read public-health guidance',
            onTap: () =>
                ref.read(deviceProvider).openLink(Uri.parse(relief.sourceUrl)),
          ),
        ],
      ),
    ],
  );
}

class _GroupsPage extends StatelessWidget {
  const _GroupsPage(this.domains);
  final List<PeriDomainScore> domains;

  @override
  Widget build(BuildContext context) => SubScreen(
    title: 'Symptom groups',
    note: 'Share of logged days, last 28 days',
    wraps: true,
    children: [
      RowsCard(
        rows: [
          for (final domain in domains)
            TextRow(title: domain.label, text: '${domain.score}%'),
        ],
      ),
    ],
  );
}

class _SourcesPage extends ConsumerWidget {
  const _SourcesPage();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SubScreen(
    title: 'Sources',
    children: [
      RowsCard(
        rows: [
          const Padding(
            padding: EdgeInsets.symmetric(vertical: Space.s8),
            child: Text(
              'Educational content is grounded in current public-health '
              'guidance.',
            ),
          ),
          for (final source in perimenopauseSources)
            LinkRow(
              source.label,
              onTap: () =>
                  ref.read(deviceProvider).openLink(Uri.parse(source.url)),
            ),
        ],
      ),
    ],
  );
}
