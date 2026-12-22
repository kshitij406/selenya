import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/ttc_guide.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/ttc.dart';
import '../../domain/setting_keys.dart';
import '../components/health.dart';
import '../theme.dart';

class TtcScreen extends ConsumerWidget {
  const TtcScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value;
    final settings = ref.watch(settingsProvider).value;
    return HealthPage(
      title: 'Trying to conceive',
      backLabel: 'Close fertility view',
      children: logs == null || settings == null
          ? const [
              HealthEmpty(
                'Reading your cycle',
                'Fertility estimates are calculated privately on this device.',
              ),
            ]
          : _body(context, today, logs, settings),
    );
  }

  List<Widget> _body(
    BuildContext context,
    ISODate today,
    List<DailyLog> logs,
    Map<String, String> settings,
  ) {
    final locale = Localizations.localeOf(context).toString();
    String short(ISODate date) => formatShort(date, locale);
    final baseline = num.tryParse(settings[SK.cycleLength] ?? '');
    final prediction = predict(
      EngineInput(
        periodStarts: periodStartsFromLogs(logs),
        ovulations: ovulationsFromLogs(logs),
        today: today,
      ),
      EngineOptions(baselineCycleLength: baseline == 0 ? null : baseline),
    );
    final overview = buildTtcOverview(today, prediction, logs);
    final window = prediction.fertileWindow;
    final ovulation = prediction.ovulationDate;
    final shift = overview.bbt.latestShiftEstimate;
    final positive = overview.opk.latestPositiveDate;
    final test = overview.testPlan;

    return [
      HealthHero(
        kicker: formatLong(today, locale),
        title: '${overview.day.label}.',
        children: [
          const SizedBox(height: 12),
          Text(overview.day.rationale, style: healthLede),
        ],
      ),
      HealthPanel(
        title: 'Estimated window',
        aside: 'calendar + your evidence',
        children: [
          if (window != null && ovulation != null) ...[
            const SizedBox(height: 16),
            Row(
              spacing: 5,
              children: [
                for (var index = 0; index < 7; index++)
                  Expanded(
                    child: _Day(
                      date: addDays(window.start, index),
                      label: short(addDays(window.start, index)),
                      ovulation: addDays(window.start, index) == ovulation,
                      today: addDays(window.start, index) == today,
                    ),
                  ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              'Estimated ovulation ${short(ovulation)} · '
              '±${prediction.uncertaintyDays} days on the period estimate',
              style: healthLede,
            ),
          ] else ...[
            const SizedBox(height: 14),
            const HealthEmpty(
              'More cycle history needed',
              'Two period starts create the first calendar estimate.',
            ),
          ],
        ],
      ),
      HealthMetrics([
        (
          '${overview.fertileWindowSexDays}',
          'days with sex logged in this estimated window',
        ),
        (
          '${overview.prenatalVitaminDaysLast14}/14',
          'days with prenatal vitamin logged',
        ),
        ('${overview.bbt.readingsLast30Days}', 'BBT readings · past 30 days'),
        ('${overview.opk.testsThisCycle}', 'ovulation tests · current cycle'),
      ]),
      HealthPanel(
        title: 'Body evidence',
        aside: 'never a guarantee',
        children: [
          _Observation('BBT · ${overview.bbt.status.replaceAll('-', ' ')}', [
            overview.bbt.explanation,
            if (shift != null)
              'Latest conservative shift points to ${short(shift)}.',
          ]),
          _Observation(
            'OPK${positive == null ? '' : ' · positive ${short(positive)}'}',
            [overview.opk.explanation],
            last: true,
          ),
        ],
      ),
      _TestTiming(
        title: test.suggestedDate == null
            ? 'No test date yet'
            : 'Calendar marker: ${short(test.suggestedDate!)}',
        message: test.message,
        expected: test.expectedPeriodDate == null
            ? null
            : 'Expected period ${short(test.expectedPeriodDate!)}',
      ),
      const HealthSectionHead('Understand the signals', 'tap to read', top: 8),
      HealthPanel(
        children: [
          for (final card in ttcGuide)
            HealthDetails(
              key: ValueKey(card.id),
              title: card.title,
              child: SourcedText(card.body, card.sourceUrl),
            ),
        ],
      ),
      HealthPanel(
        children: [
          Semantics(header: true, child: const HealthKicker('Sources')),
          const SizedBox(height: 11),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final source in ttcSources)
                SourceLink(source.label, source.url),
            ],
          ),
        ],
      ),
      HealthNote(
        '${overview.notes.join(' ')} Fertility estimates must not be used as '
        'contraception.',
      ),
    ];
  }
}

class _Day extends StatelessWidget {
  const _Day({
    required this.date,
    required this.label,
    required this.ovulation,
    required this.today,
  });
  final ISODate date;
  final String label;
  final bool ovulation;
  final bool today;

  @override
  Widget build(BuildContext context) {
    final color = ovulation ? Colors.white : HealthColors.ink;
    Widget line(String text, TextStyle style) => FittedBox(
      fit: BoxFit.scaleDown,
      child: Text(text, style: style),
    );
    return Semantics(
      label:
          '$label${today ? ', today' : ''}'
          '${ovulation ? ', estimated ovulation' : ''}',
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 10),
        decoration: BoxDecoration(
          color: ovulation
              ? HealthColors.moss
              : today
              ? HealthColors.coralSoft
              : HealthColors.mossSoft,
          border: today ? Border.all(color: HealthColors.coral) : null,
          borderRadius: BorderRadius.circular(14),
        ),
        child: Column(
          children: [
            line(
              today ? 'TODAY' : DateFormat.MMM().format(dateOf(date)),
              AppText.sans(8, weight: 800, color: color),
            ),
            const SizedBox(height: 4),
            line(
              date.substring(8),
              AppText.sans(13, weight: 700, color: color),
            ),
          ],
        ),
      ),
    );
  }
}

class _Observation extends StatelessWidget {
  const _Observation(this.title, this.lines, {this.last = false});
  final String title;
  final List<String> lines;
  final bool last;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(vertical: 14),
    decoration: BoxDecoration(
      border: last
          ? null
          : const Border(bottom: BorderSide(color: HealthColors.line)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: AppText.sans(13, weight: 700, color: HealthColors.ink),
        ),
        for (final line in lines) ...[
          const SizedBox(height: 4),
          Text(
            line,
            style: AppText.sans(11, color: HealthColors.softInk, height: 1.45),
          ),
        ],
      ],
    ),
  );
}

class _TestTiming extends StatelessWidget {
  const _TestTiming({
    required this.title,
    required this.message,
    required this.expected,
  });
  final String title;
  final String message;
  final String? expected;

  @override
  Widget build(BuildContext context) => HealthReliefCard(
    children: [
      const HealthKicker('Pregnancy-test timing', color: HealthColors.deepMoss),
      const SizedBox(height: 7),
      Semantics(
        header: true,
        child: Text(title, style: HealthReliefCard.heading),
      ),
      const SizedBox(height: 6),
      Text(message, style: HealthReliefCard.text),
      if (expected case final expected?) ...[
        const SizedBox(height: 9),
        Text(expected, style: HealthReliefCard.text),
      ],
    ],
  );
}
