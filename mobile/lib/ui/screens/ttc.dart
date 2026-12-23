// Trying to conceive: the likely fertile days, what was logged, and reading.
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/ttc_guide.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/ttc.dart';
import '../design/grow_route.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/day_strip.dart';
import '../design/fields.dart';
import '../design/glyphs.dart';
import '../design/line_chart.dart';
import '../design/loading.dart';
import '../design/petal.dart';
import '../design/rows.dart';
import '../design/summary_model.dart' show fertileRangeText;
import '../design/tokens.dart';
import 'log.dart' show openLog;
import 'summary.dart' show summaryProvider;

const _prenatal = 'Prenatal vitamin';

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(GrowRoute<void>(builder: (_) => page));

String _short(BuildContext context, ISODate date) =>
    formatShort(date, Localizations.localeOf(context).toString());

String _count(int number, String one) =>
    '$number ${number == 1 ? one : '${one}s'}';

class TtcScreen extends ConsumerWidget {
  const TtcScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value;
    final summary = ref.watch(summaryProvider);
    if (logs == null || summary == null) {
      return const LoadingPage(label: 'Reading your cycle');
    }
    final readOnly = ref.watch(partnerViewProvider).active;

    final forecast = summary.model.forecast;
    final prediction = forecast.prediction;
    final overview = buildTtcOverview(
      today,
      prediction,
      logs,
      pause: forecast.pause,
      range: forecast.fertileRange,
    );

    return SubScreen(
      title: 'Trying',
      note: overview.day.label,
      children: [
        _FertileCard(
          today: today,
          prediction: prediction,
          range: forecast.fertileRange,
          paused: forecast.pause != null,
          learning: summary.learning ? summary.namedFertile : null,
          data: overview,
        ),
        if (!readOnly)
          CardPair(
            PillButton(
              'Add a test',
              glyph: Glyphs.test,
              onTap: () => openLog(context, today),
            ),
            PillButton(
              'Temperature',
              glyph: Glyphs.temperature,
              look: ButtonLook.tinted,
              onTap: () => openLog(context, today),
            ),
          ),
        _TestsCard(today: today, logs: logs, summary: overview.opk),
        _TemperatureCard(today: today, logs: logs, summary: overview.bbt),
        _PrenatalCard(today: today, logs: logs, data: overview),
        RowsCard(
          rows: [
            _testRow(context, overview.testPlan),
            CardRow(
              title: 'Learn',
              text: 'Understand the signals',
              glyph: Glyphs.article,
              onTap: () => _push(context, const _GuidePage()),
            ),
            CardRow(
              title: 'Sources',
              glyph: Glyphs.info,
              onTap: () => _push(context, const _SourcesPage()),
            ),
          ],
        ),
        Text(
          '${overview.notes.join(' ')} Fertility estimates must not be used '
          'as contraception.',
          textAlign: TextAlign.center,
          style: TypeScale.small.copyWith(color: Palette.of(context).soft),
        ),
      ],
    );
  }

  Widget _testRow(BuildContext context, PregnancyTestPlan plan) {
    final date = plan.suggestedDate;
    return CardRow(
      title: 'When to take a pregnancy test',
      text: date == null
          ? 'No test date yet'
          : 'Calendar marker: ${_short(context, date)}',
      glyph: Glyphs.calendar,
      onTap: () => _push(context, _TestTimingPage(plan)),
    );
  }
}

class _FertileCard extends StatelessWidget {
  const _FertileCard({
    required this.today,
    required this.prediction,
    required this.range,
    required this.paused,
    required this.learning,
    required this.data,
  });
  final ISODate today;
  final Prediction prediction;
  final DateWindow? range;
  final bool paused;

  /// The wide range, while there are fewer than three completed cycles.
  final DateWindow? learning;
  final TtcOverview data;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final soft = TypeScale.small.copyWith(color: Palette.of(context).soft);
    final window = prediction.fertileWindow;
    final ovulation = prediction.ovulationDate;
    final known = window != null && ovulation != null;
    final sexDays = data.fertileWindowSexDays;
    return DesignCard(
      title: 'Likely fertile days',
      glyph: Glyphs.fertile,
      tone: Tone.fertile,
      trailing: known ? 'Estimate' : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          if (known) ...[
            if (learning case final wide?)
              BigNumber(
                '${_short(context, wide.start)}–${_short(context, wide.end)}',
                size: 22,
                note: 'Still learning your cycle',
              ),
            Row(
              children: [
                // The window and the day after it, so its end is seen.
                for (var i = 0; i < 7; i++)
                  Expanded(
                    child: _Day(
                      date: addDays(window.start, i),
                      fertile:
                          addDays(window.start, i).compareTo(window.end) <= 0,
                      today: addDays(window.start, i) == today,
                      ovulation: addDays(window.start, i) == ovulation,
                    ),
                  ),
              ],
            ),
            Text(
              'Estimated ovulation ${_short(context, ovulation)} · '
              '±${prediction.uncertaintyDays} days on the period estimate',
              style: TypeScale.small,
            ),
            if (range case final range?)
              Text(
                fertileRangeText(range, (date) => _short(context, date)),
                style: soft,
              ),
          ] else if (paused)
            Text('Hidden for now', style: _strong)
          else ...[
            Text('More cycle history needed', style: _strong),
            const Text('Two period starts create the first calendar estimate.'),
          ],
          const RowLine(),
          Text(
            DateFormat.MMMMEEEEd(locale).format(dateOf(today)),
            style: _strong,
          ),
          Text(data.day.rationale, style: soft),
          if (known)
            Text(
              '${_count(sexDays, 'day')} with sex logged in this estimated '
              'window',
              style: soft,
            ),
        ],
      ),
    );
  }
}

TextStyle get _strong => TypeScale.heading;

/// One day. Fertile ones are all the same height: there is no daily chance.
class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.fertile,
    required this.today,
    required this.ovulation,
  });
  final ISODate date;
  final bool fertile;
  final bool today;
  final bool ovulation;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    Widget fit(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, maxLines: 1, style: style),
    );
    return Semantics(
      label:
          '${_short(context, date)}${today ? ', today' : ''}'
          '${ovulation ? ', estimated ovulation' : ''}',
      value: fertile ? 'may be fertile, estimate' : 'outside the estimate',
      excludeSemantics: true,
      child: Padding(
        // Keeps large dates apart.
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Column(
          spacing: Space.s8,
          children: [
            Container(
              height: 136,
              padding: const EdgeInsets.only(bottom: Space.s4),
              alignment: Alignment.bottomCenter,
              child: DayCapsule(
                fertile ? const DayMark.fertile() : const DayMark.ordinary(),
                width: double.infinity,
                height: fertile ? 128 : 28,
                radius: 100,
                outline: 2,
                selected: today,
                showIdle: true,
              ),
            ),
            fit(
              weekdayNarrow(date, locale),
              TypeScale.label.copyWith(color: today ? p.ink : p.soft),
            ),
            fit(
              DateFormat.d(locale).format(dateOf(date)),
              TypeScale.number(20),
            ),
          ],
        ),
      ),
    );
  }
}

/// This cycle's ovulation tests: solid for positive, a dot for negative.
class _TestsCard extends StatelessWidget {
  const _TestsCard({
    required this.today,
    required this.logs,
    required this.summary,
  });
  final ISODate today;
  final List<DailyLog> logs;
  final OpkSummary summary;

  /// More would not fit; the heading keeps the full count.
  static const _shown = 7;

  @override
  Widget build(BuildContext context) {
    final soft = TypeScale.small.copyWith(color: Palette.of(context).soft);
    final tests = [
      for (final log in logs)
        if (log.opk?.isNotEmpty ?? false) log,
    ];
    mergeSort(tests, compare: (a, b) => a.date.compareTo(b.date));
    final cycle = tests.sublist(tests.length - summary.testsThisCycle);
    final shown = cycle.sublist(math.max(0, cycle.length - _shown));
    final positive = summary.latestPositiveDate;
    return DesignCard(
      title: 'Ovulation tests',
      glyph: Glyphs.test,
      tone: Tone.fertile,
      trailing: '${_count(summary.testsThisCycle, 'test')} this cycle',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          if (shown.isNotEmpty)
            Wrap(
              spacing: Space.s12,
              runSpacing: Space.s12,
              children: [for (final log in shown) _test(context, log)],
            ),
          if (positive != null)
            Text('Last positive: ${_short(context, positive)}', style: _strong),
          Text(summary.explanation, style: soft),
        ],
      ),
    );
  }

  Widget _test(BuildContext context, DailyLog log) {
    final positive = log.opk == 'positive';
    final word = switch (log.opk) {
      'positive' => 'Positive',
      'negative' => 'Negative',
      _ => 'Logged',
    };
    return MergeSemantics(
      child: Column(
        spacing: Space.s4,
        children: [
          FillPetal(
            level: positive ? 1 : 0,
            tinted: true,
            dot: !positive,
            tone: Tone.fertile,
            width: 30,
            height: 70,
          ),
          Text(
            log.date == today ? 'Today' : _short(context, log.date),
            style: TypeScale.label,
          ),
          Text(
            word,
            style: TypeScale.caption.copyWith(color: Palette.of(context).soft),
          ),
        ],
      ),
    );
  }
}

/// The past 30 days of temperatures and the app's reading of them.
class _TemperatureCard extends StatelessWidget {
  const _TemperatureCard({
    required this.today,
    required this.logs,
    required this.summary,
  });
  final ISODate today;
  final List<DailyLog> logs;
  final BbtSummary summary;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final format = NumberFormat('0.00', locale);
    final soft = TypeScale.small.copyWith(color: Palette.of(context).soft);
    final from = addDays(today, -29);
    final readings = [
      for (final log in logs)
        if (log.bbt != null &&
            log.date.compareTo(from) >= 0 &&
            log.date.compareTo(today) <= 0)
          log,
    ];
    mergeSort(readings, compare: (a, b) => a.date.compareTo(b.date));
    // Stored in hundredths of a degree.
    final values = [for (final log in readings) log.bbt! / 100];
    String degrees(double value) => '${format.format(value)} °C';
    final shift = summary.latestShiftEstimate;
    final status = summary.status.replaceAll('-', ' ');
    return DesignCard(
      title: 'Temperature',
      glyph: Glyphs.temperature,
      trailing: values.isEmpty ? null : degrees(values.last),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          if (values.isNotEmpty)
            LineChart(
              values,
              read: (index) =>
                  '${degrees(values[index])}, '
                  '${DateFormat.MMMd(Localizations.localeOf(context).toString()).format(dateOf(readings[index].date))}',
              description:
                  'Temperature. First ${degrees(values.first)}, latest '
                  '${degrees(values.last)}, lowest '
                  '${degrees(values.reduce(math.min))}, highest '
                  '${degrees(values.reduce(math.max))}.',
            ),
          Text(
            '${_count(summary.readingsLast30Days, 'reading')} in the past 30 '
            'days',
            style: soft,
          ),
          Text(
            '${status[0].toUpperCase()}${status.substring(1)}',
            style: _strong,
          ),
          Text(summary.explanation, style: soft),
          if (shift != null)
            Text(
              'Latest conservative shift points to '
              '${_short(context, shift)}.',
              style: soft,
            ),
        ],
      ),
    );
  }
}

class _PrenatalCard extends StatelessWidget {
  const _PrenatalCard({
    required this.today,
    required this.logs,
    required this.data,
  });
  final ISODate today;
  final List<DailyLog> logs;
  final TtcOverview data;

  @override
  Widget build(BuildContext context) {
    final taken = {
      for (final log in logs)
        if (log.events?.contains(_prenatal) ?? false) log.date,
    };
    return DesignCard(
      title: _prenatal,
      glyph: Glyphs.care,
      trailing: '${data.prenatalVitaminDaysLast14} of 14',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s8,
        children: [
          DayStrip([
            for (var back = 13; back >= 0; back--)
              taken.contains(addDays(today, -back)),
          ]),
          Text(
            'Days logged in the past 14',
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        ],
      ),
    );
  }
}

class _TestTimingPage extends StatelessWidget {
  const _TestTimingPage(this.plan);
  final PregnancyTestPlan plan;

  @override
  Widget build(BuildContext context) {
    final date = plan.suggestedDate;
    final expected = plan.expectedPeriodDate;
    // The engine writes the date as stored.
    final message = date == null
        ? plan.message
        : plan.message.replaceAll(date, _short(context, date));
    return SubScreen(
      title: 'Pregnancy test',
      note: 'When to take one',
      children: [
        DesignCard(
          title: date == null
              ? 'No test date yet'
              : 'Calendar marker: ${_short(context, date)}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.s8,
            children: [
              Text(message),
              if (expected != null)
                Text(
                  'Expected period ${_short(context, expected)}',
                  style: _strong,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

class _GuidePage extends ConsumerWidget {
  const _GuidePage();

  @override
  Widget build(BuildContext context, WidgetRef ref) => SubScreen(
    title: 'Learn',
    note: 'Understand the signals',
    children: [
      for (final card in ttcGuide)
        DesignCard(
          key: ValueKey(card.id),
          title: card.title,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s8,
            children: [
              Text(card.body),
              LinkRow(
                'Read source',
                onTap: () => ref
                    .read(deviceProvider)
                    .openLink(Uri.parse(card.sourceUrl)),
              ),
            ],
          ),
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
          for (final source in ttcSources)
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
