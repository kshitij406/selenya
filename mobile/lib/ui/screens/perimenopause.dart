import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/perimenopause_relief.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/perimenopause.dart';
import '../../domain/taxonomy.dart';
import '../components/health.dart';
import '../theme.dart';
import 'log_sheet.dart';

class PerimenopauseScreen extends ConsumerWidget {
  const PerimenopauseScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final today = ref.watch(todayProvider);
    final logs = ref.watch(logsProvider).value;
    return HealthPage(
      title: 'Midlife changes',
      backLabel: 'Close perimenopause view',
      children: logs == null
          ? const [
              HealthEmpty(
                'Reading your private log',
                'The summary is calculated on this device.',
              ),
            ]
          : _body(context, _Model(logs, today), today),
    );
  }

  List<Widget> _body(BuildContext context, _Model model, ISODate today) {
    final locale = Localizations.localeOf(context).toString();
    String short(ISODate date) => formatShort(date, locale);
    final summary = model.summary;
    final current = summary.current;

    return [
      const _Hero(),
      _Snapshot(summary: summary, today: today),
      HealthPanel(
        title: 'Your recent symptoms',
        aside: 'past 28 days',
        children: [
          if (model.symptoms.isEmpty) ...[
            const SizedBox(height: 14),
            const HealthEmpty(
              'No tracked midlife symptoms in this window',
              'This means none were logged; it does not mean none occurred.',
            ),
          ] else ...[
            const SizedBox(height: 9),
            for (final (index, symptom) in model.symptoms.indexed)
              _SymptomRow(
                name: symptom.name,
                detail:
                    '${symptom.activeDays} logged '
                    '${symptom.activeDays == 1 ? 'day' : 'days'} · '
                    'latest ${short(symptom.latestDate)}',
                last: index == model.symptoms.length - 1,
              ),
          ],
        ],
      ),
      HealthPanel(
        title: 'Symptom domains',
        aside: 'share of logged days',
        children: [
          const SizedBox(height: 17),
          Column(
            spacing: 13,
            children: [
              for (final domain in current.domains)
                _DomainRow(domain.label, domain.score),
            ],
          ),
        ],
      ),
      HealthPanel(
        title: 'Six-window view',
        aside: '28 days each',
        children: [
          HealthSpark(label: 'Symptom burden by 28-day window', [
            for (final window in model.timeline)
              (
                text: short(window.end),
                share: window.score / 100,
                spoken: '${short(window.end)} ${window.score} burden score',
              ),
          ]),
        ],
      ),
      HealthPanel(
        title: 'Cycle observations',
        aside: 'descriptive only',
        children: [
          if (summary.observations.isEmpty) ...[
            const SizedBox(height: 14),
            const HealthEmpty(
              'No strong cycle marker yet',
              'Continue logging dates and flow. A quiet summary is not proof '
                  'that a transition is or is not happening.',
            ),
          ] else ...[
            const SizedBox(height: 5),
            for (final (index, observation) in summary.observations.indexed)
              _Observation(
                observation,
                last: index == summary.observations.length - 1,
              ),
          ],
        ],
      ),
      const _ReliefNotebook(),
      HealthPanel(
        children: [
          Semantics(header: true, child: const HealthKicker('Sources')),
          const SizedBox(height: 8),
          Text(
            'Educational content is grounded in current public-health '
            'guidance.',
            style: healthLede,
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final source in perimenopauseSources)
                SourceLink(source.label, source.url),
            ],
          ),
        ],
      ),
      HealthNote(summary.methodology),
    ];
  }
}

typedef _Symptom = ({String name, int activeDays, ISODate latestDate});

class _Model {
  _Model(List<DailyLog> logs, ISODate today)
    : summary = buildPerimenopauseSummary(
        logs,
        periodStartsFromLogs(logs),
        today,
      ),
      timeline = periMonthlyTimeline(logs, today),
      symptoms = _recentSymptoms(logs, today);

  final PerimenopauseSummary summary;
  final List<PeriWindowSummary> timeline;
  final List<_Symptom> symptoms;

  static List<_Symptom> _recentSymptoms(List<DailyLog> logs, ISODate today) {
    final windowStart = addDays(today, -27);
    final dates = <String, Set<ISODate>>{};
    for (final log in logs) {
      if (log.date.compareTo(windowStart) < 0 ||
          log.date.compareTo(today) > 0) {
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
}

String _trendLabel(PeriTrend trend) => switch (trend) {
  PeriTrend.increasing => 'more symptom burden than the prior 28 days',
  PeriTrend.easing => 'less symptom burden than the prior 28 days',
  PeriTrend.steady => 'similar to the prior 28 days',
  PeriTrend.notEnoughData => 'log 5+ days in each window to compare',
};

class _Hero extends StatelessWidget {
  const _Hero();

  static const _radius = BorderRadius.only(
    topLeft: Radius.circular(29),
    topRight: Radius.circular(29),
    bottomRight: Radius.circular(29),
    bottomLeft: Radius.circular(9),
  );

  @override
  Widget build(BuildContext context) {
    Widget badge(String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: const Color(0x17FFFFFF),
        border: Border.all(color: const Color(0x1FFFFFFF)),
        borderRadius: BorderRadius.circular(999),
      ),
      child: Text(
        text,
        style: AppText.sans(9, weight: 750, color: const Color(0xE0FFF9FD)),
      ),
    );

    return Container(
      constraints: const BoxConstraints(minHeight: 238),
      clipBehavior: Clip.antiAlias,
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment(-0.5, -1),
          end: Alignment(0.5, 1),
          colors: [Color(0xFF642B70), Color(0xFF4D175C), Color(0xFF35103F)],
          stops: [0, 0.67, 1],
        ),
        borderRadius: _radius,
        boxShadow: [
          BoxShadow(
            color: Color(0x333D1546),
            offset: Offset(0, 22),
            blurRadius: 48,
          ),
        ],
      ),
      child: DecoratedBox(
        decoration: const BoxDecoration(
          gradient: RadialGradient(
            center: Alignment(0.84, -0.78),
            radius: 0.46,
            colors: [Color(0x4DEAAACA), Color(0x00EAAACA)],
          ),
        ),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: RadialGradient(
              center: Alignment(-0.74, 0.84),
              radius: 0.42,
              colors: [Color(0x33D3A34F), Color(0x00D3A34F)],
            ),
          ),
          child: CustomPaint(
            painter: const _Orbit(),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 26, 22, 22),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HealthKicker('Past 28 days', color: Color(0xFFF0B5D1)),
                  const SizedBox(height: 7),
                  const HealthDisplay(
                    'Your monthly symptom snapshot',
                    color: Color(0xFFFFF9FD),
                  ),
                  const SizedBox(height: 14),
                  ConstrainedBox(
                    constraints: BoxConstraints(
                      maxWidth: MediaQuery.textScalerOf(context).scale(270),
                    ),
                    child: Text(
                      'Check in over time to see how often temperature, sleep, '
                      'focus, mood, and body changes appear in your own log.',
                      style: AppText.sans(
                        12,
                        color: const Color(0xCCFFF9FD),
                        height: 1.48,
                      ),
                    ),
                  ),
                  const SizedBox(height: 18),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [
                      badge('Private on-device summary'),
                      badge('Not a diagnosis'),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Two rings and a leaf in the hero's top corner.
class _Orbit extends CustomPainter {
  const _Orbit();

  @override
  void paint(Canvas canvas, Size size) {
    final ring = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0x21FFFFFF);
    canvas.drawCircle(Offset(size.width - 51, 48), 92.5, ring);
    final dashed = Rect.fromCircle(
      center: Offset(size.width - 44, 50),
      radius: 55.5,
    );
    const dashes = 60;
    for (var i = 0; i < dashes; i++) {
      canvas.drawArc(
        dashed,
        i * 2 * math.pi / dashes,
        math.pi / dashes,
        false,
        ring,
      );
    }
    canvas
      ..translate(size.width - 42.5, 62)
      ..rotate(31 * math.pi / 180)
      ..drawRRect(
        RRect.fromRectAndCorners(
          const Rect.fromLTWH(-17.5, -27, 35, 54),
          topLeft: const Radius.elliptical(35, 54),
          bottomRight: const Radius.elliptical(35, 54),
        ),
        Paint()..color = const Color(0x2EEFB5D1),
      );
  }

  @override
  bool shouldRepaint(_Orbit oldDelegate) => false;
}

class _Snapshot extends StatelessWidget {
  const _Snapshot({required this.summary, required this.today});
  final PerimenopauseSummary summary;
  final ISODate today;

  void _checkIn(BuildContext context) {
    // The sheet opens over the page underneath, once this one has closed.
    final navigator = Navigator.of(context)..pop();
    openLogSheet(navigator.context, today);
  }

  @override
  Widget build(BuildContext context) {
    final current = summary.current;
    final logged = current.loggedDays;
    return HealthPanel(
      padding: const EdgeInsets.all(20),
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 15,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const HealthKicker('Current snapshot'),
                  const SizedBox(height: 6),
                  Semantics(
                    header: true,
                    child: Text(
                      logged == 0
                          ? 'Ready for your first check-in'
                          : current.score == 0
                          ? 'No tracked symptoms on logged days'
                          : 'Your logged pattern is ready',
                      style: healthTitle(25),
                    ),
                  ),
                ],
              ),
            ),
            Semantics(
              label: '${current.score} out of 100',
              excludeSemantics: true,
              child: Container(
                constraints: const BoxConstraints(minWidth: 72, minHeight: 72),
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF8E9F3),
                  border: Border.all(color: const Color(0x1A5B2365)),
                  borderRadius: BorderRadius.circular(22),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '${current.score}',
                      style: healthTitle(29, color: const Color(0xFF5B2365)),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      'OF 100',
                      style: AppText.sans(
                        8,
                        weight: 800,
                        color: const Color(0xFF5B2365),
                        tracking: 0.08,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 13),
        Text(
          logged > 0
              ? 'Calculated across $logged logged ${logged == 1 ? 'day' : 'days'} '
                    'with ${current.trackingCoverage}% calendar coverage.'
              : 'Add symptoms on a few days to create a personal, descriptive '
                    'baseline.',
          style: healthLede,
        ),
        const SizedBox(height: 14),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 11),
          decoration: BoxDecoration(
            color: const Color(0xFFF8F3F7),
            borderRadius: BorderRadius.circular(13),
          ),
          child: Row(
            spacing: 7,
            children: [
              ExcludeSemantics(
                child: Text(
                  '↗',
                  style: AppText.sans(
                    11,
                    weight: 800,
                    color: const Color(0xFF76377F),
                  ),
                ),
              ),
              Expanded(
                child: Text(
                  _trendLabel(summary.trend),
                  style: AppText.sans(
                    11,
                    color: const Color(0xFF5F5160),
                    height: 1.4,
                  ),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: 14),
        HealthAction(
          logged > 0 ? 'Update today’s check-in' : 'Start a check-in',
          onTap: () => _checkIn(context),
        ),
      ],
    );
  }
}

class _SymptomRow extends StatelessWidget {
  const _SymptomRow({
    required this.name,
    required this.detail,
    required this.last,
  });
  final String name;
  final String detail;
  final bool last;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Container(
      constraints: const BoxConstraints(minHeight: 62),
      padding: const EdgeInsets.symmetric(vertical: 8),
      decoration: BoxDecoration(
        border: last
            ? null
            : const Border(bottom: BorderSide(color: HealthColors.line)),
      ),
      child: Row(
        spacing: 10,
        children: [
          ExcludeSemantics(
            child: Container(
              width: 19,
              height: 19,
              margin: const EdgeInsets.only(right: 5),
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xFFA95A99),
                shape: BoxShape.circle,
              ),
              child: Text(
                '✓',
                textScaler: TextScaler.noScaling,
                style: AppText.sans(10, weight: 800, color: Colors.white),
              ),
            ),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: AppText.sans(13, weight: 700, color: HealthColors.ink),
                ),
                const SizedBox(height: 3),
                Text(
                  detail,
                  style: AppText.sans(
                    10,
                    color: HealthColors.softInk,
                    height: 1.35,
                  ),
                ),
              ],
            ),
          ),
          ExcludeSemantics(
            child: Text(
              '›',
              style: AppText.sans(19, color: const Color(0xFFB6A8B2)),
            ),
          ),
        ],
      ),
    ),
  );
}

class _DomainRow extends StatelessWidget {
  const _DomainRow(this.label, this.score);
  final String label;
  final int score;

  @override
  Widget build(BuildContext context) {
    final name = Text(
      label,
      style: AppText.sans(11, weight: 700, color: HealthColors.ink),
    );
    final percent = Text(
      '$score%',
      textAlign: TextAlign.right,
      style: AppText.sans(10, color: HealthColors.softInk),
    );
    final meter = HealthMeter(score / 100);
    return MergeSemantics(
      child: hasLargeText(context)
          ? Column(
              spacing: 6,
              children: [
                Row(
                  children: [
                    Expanded(child: name),
                    percent,
                  ],
                ),
                meter,
              ],
            )
          : Row(
              spacing: 9,
              children: [
                Expanded(child: name),
                Expanded(flex: 2, child: meter),
                SizedBox(
                  width: MediaQuery.textScalerOf(context).scale(34),
                  child: percent,
                ),
              ],
            ),
    );
  }
}

class _Observation extends StatelessWidget {
  const _Observation(this.observation, {required this.last});
  final PeriObservation observation;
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
        Text.rich(
          TextSpan(
            children: [
              if (observation.worthDiscussing)
                const TextSpan(
                  text: '•  ',
                  semanticsLabel: '',
                  style: TextStyle(color: HealthColors.coral),
                ),
              TextSpan(text: observation.title),
            ],
          ),
          style: AppText.sans(13, weight: 700, color: HealthColors.ink),
        ),
        const SizedBox(height: 4),
        Text(
          observation.detail,
          style: AppText.sans(11, color: HealthColors.softInk, height: 1.45),
        ),
      ],
    ),
  );
}

class _ReliefNotebook extends ConsumerStatefulWidget {
  const _ReliefNotebook();

  @override
  ConsumerState<_ReliefNotebook> createState() => _ReliefNotebookState();
}

class _ReliefNotebookState extends ConsumerState<_ReliefNotebook> {
  String _domain = 'temperature';

  @override
  Widget build(BuildContext context) {
    final relief = perimenopauseRelief.firstWhereOrNull(
      (item) => item.domain == _domain,
    );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const HealthSectionHead('Relief notebook', 'choose a topic', top: 8),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.fromLTRB(1, 11, 1, 18),
          child: Row(
            spacing: 14,
            children: [
              for (final option in perimenopauseRelief)
                HealthPill(
                  option.title.split(' & ').first,
                  selected: _domain == option.domain,
                  onTap: () => setState(() => _domain = option.domain),
                ),
            ],
          ),
        ),
        if (relief != null) _card(relief),
      ],
    );
  }

  Widget _card(ReliefOption relief) {
    final body = HealthReliefCard.text;
    Widget bullets(List<String> items) => Column(
      spacing: 6,
      children: [
        for (final item in items)
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ExcludeSemantics(
                child: SizedBox(width: 17, child: Text('  •', style: body)),
              ),
              Expanded(child: Text(item, style: body)),
            ],
          ),
      ],
    );

    return HealthReliefCard(
      children: [
        Semantics(
          header: true,
          child: Text(relief.title, style: HealthReliefCard.heading),
        ),
        const SizedBox(height: 6),
        Text(relief.intro, style: body),
        const SizedBox(height: 12),
        bullets(relief.tryNow),
        const SizedBox(height: 10),
        HealthDetails(
          title: 'Questions for a clinician',
          child: bullets(relief.askAbout),
        ),
        const SizedBox(height: 12),
        Align(
          alignment: Alignment.centerLeft,
          child: SourceLink('Read public-health guidance', relief.sourceUrl),
        ),
      ],
    );
  }
}
