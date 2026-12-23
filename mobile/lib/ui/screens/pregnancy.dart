// The pregnancy page: where the pregnancy is, and the week's reading, checklist
// and questions.
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/pregnancy_guide.dart';
import '../../domain/dates.dart';
import '../../domain/engine/day_safety.dart';
import '../../domain/engine/pregnancy.dart';
import '../../domain/engine/safety.dart';
import '../../domain/pregnancy_end.dart';
import '../components/dialogs.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/rows.dart';
import '../design/safety_check.dart';
import '../design/segments.dart';
import '../design/summary_modes.dart'
    show dueDateDistance, pastDueDateText, safetyRow;
import '../design/tokens.dart';
import '../design/week_ring.dart';
import 'log.dart' show openLog;
import 'pregnancy_dates.dart';
import 'pregnancy_end.dart';

const _checklistKey = 'pregnancyChecklistCompleted';

const _datingReferenceLabels = {
  'clinician-edd': 'Clinician-assigned due date',
  'lmp': 'Last-period start',
  'conception': 'Conception date',
  'ivf-day-3': 'Day-3 embryo-transfer date',
  'ivf-day-5': 'Day-5 embryo-transfer date',
};

/// The last week the guide has content for.
const _lastWeek = 42;

/// Ticked item ids in the order they were ticked. Also holds ids this version
/// does not know.
Set<String> _savedTicks(String? json) {
  try {
    final saved = jsonDecode(json ?? '[]');
    return {if (saved is List) ...saved.whereType<String>()};
  } on FormatException {
    return {};
  }
}

String _count(int number, String one) =>
    '$number ${number == 1 ? one : '${one}s'}';

void _push(BuildContext context, Widget page) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

enum _View { week, checklist, questions }

class PregnancyScreen extends ConsumerStatefulWidget {
  const PregnancyScreen({super.key});

  @override
  ConsumerState<PregnancyScreen> createState() => _PregnancyScreenState();
}

class _PregnancyScreenState extends ConsumerState<PregnancyScreen> {
  var _view = _View.week;

  /// Null follows the current week.
  int? _week;

  /// Reads the saved list again before changing it, so nothing saved is lost.
  Future<void> _toggle(String id) {
    final store = ref.read(storeProvider);
    return trySave(
      context,
      () => store.transaction(() async {
        final ticks = _savedTicks(await store.setting(_checklistKey));
        if (!ticks.remove(id)) ticks.add(id);
        await store.setSetting(_checklistKey, jsonEncode(ticks.toList()));
      }),
    );
  }

  @override
  Widget build(BuildContext context) {
    final today = ref.watch(todayProvider);
    final profile = ref.watch(profileProvider).requireValue;
    if (endedPregnancy(profile) case final ended?) {
      return AfterPregnancyScreen(ended);
    }
    final dating = storedPregnancyDating(
      profile,
      ref.watch(settingsProvider).requireValue,
    );
    final current = dating == null ? null : pregnancyTimeline(dating, today);
    final safety = safetyOn(
      today,
      null,
      ref.watch(logsProvider).requireValue,
      inPregnancy: true,
    );
    final readOnly = ref.watch(partnerViewProvider).active;

    return SubScreen(
      title: 'Pregnancy',
      children: [
        if (safety.urgency != SafetyUrgency.none) SafetyNotice(safety),
        // A partner's log has no safety questions to open.
        if (!readOnly) safetyRow(() => openLog(context, today, safety: true)),
        if (current == null)
          _noDate(readOnly)
        else ...[
          _ringCard(current),
          ..._guide(current, readOnly),
        ],
        ?pregnancyEndRow(context, ref),
        Text(
          'Educational only, not prenatal care',
          textAlign: TextAlign.center,
          style: TypeScale.small.copyWith(color: Palette.of(context).soft),
        ),
      ],
    );
  }

  Widget _noDate(bool readOnly) => DesignCard(
    title: 'Check the pregnancy date',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 14,
      children: [
        const Text(
          'The pregnancy date is missing, or its due date passed more than 21 '
          'days ago.',
        ),
        if (readOnly)
          const Text(partnerReadOnlyText)
        else
          PillButton(
            'Set the date',
            onTap: () => _push(context, const PregnancyDatesScreen()),
          ),
      ],
    ),
  );

  Widget _ringCard(PregnancyTimeline current) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final dating = current.dating;
    final due = DateFormat.MMMMd(locale)
        .format(dateOf(current.estimatedDueDate));
    final input = DateFormat.MMMd(locale).format(dateOf(dating.inputDate));
    final days = current.dayOfWeek;
    return DesignCard(
      title:
          '${const ['First', 'Second', 'Third'][current.trimester - 1]} '
          'trimester',
      glyph: Glyphs.bump,
      tone: Tone.period,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WeekRing(
            weeks: math.min(current.week, WeekRing.total),
            centre: WeekRingCentre(
              value: '${current.week}',
              unit:
                  '${current.week == 1 ? 'week' : 'weeks'}, '
                  '${_count(days, 'day')}',
              note: dating.provisional
                  ? 'Estimated due date\n$due'
                  : 'Due $due',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            dueDateDistance(current),
            textAlign: TextAlign.center,
            style: TypeScale.small.copyWith(color: p.soft),
          ),
          if (current.daysPast > 0) ...[
            const SizedBox(height: 8),
            const Text(pastDueDateText),
          ],
          const SizedBox(height: 10),
          const RowLine(),
          CardRow(
            title: 'Dates',
            text:
                '${_datingReferenceLabels[dating.method]}: $input · '
                '${dating.provisional ? 'Provisional until reviewed by your prenatal-care team' : 'Clinician assigned'}',
            glyph: Glyphs.calendar,
            onTap: () => _push(context, const PregnancyDatesScreen()),
          ),
        ],
      ),
    );
  }

  List<Widget> _guide(PregnancyTimeline current, bool readOnly) {
    final now = math.min(current.week, _lastWeek);
    final week = pregnancyWeekDetail(_week ?? now);
    final switcher = Segments<_View>(
      onCard: true,
      values: {
        _View.week: week.title,
        _View.checklist: 'To do',
        _View.questions: 'To ask',
      },
      selected: _view,
      onSelect: (view) => setState(() => _view = view),
    );
    Widget top(List<Widget> below) => DesignCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [switcher, const SizedBox(height: 6), ...below],
      ),
    );
    return switch (_view) {
      _View.week => [
        top(_weekRows(week, now)),
        const NoticeCard(
          title: 'Warning signs',
          glyph: Glyphs.warning,
          text:
              'Bleeding heavier than spotting, severe persistent belly pain, '
              'trouble breathing, fainting, fluid leaking, or a noticeable '
              'reduction in baby movement can need immediate care. Contact '
              'emergency services or your maternity team; do not wait for an '
              'app.',
        ),
      ],
      _View.checklist => _checklist(top, readOnly),
      _View.questions => [top(_questions()), _sources()],
    };
  }

  List<Widget> _weekRows(PregnancyWeekDetail week, int now) {
    void select(int value) =>
        setState(() => _week = value == now ? null : value);
    final selected = week.week;
    return [
      TextRow(title: 'Your baby', text: week.development),
      const RowLine(),
      TextRow(title: 'You', text: week.body),
      const RowLine(),
      TextRow(
        title: selected == now ? 'This week' : 'Focus for week $selected',
        text: week.focus,
      ),
      const RowLine(),
      TextRow(
        title: 'About these weeks',
        text:
            '${week.overview} Your own care team’s dates and advice take '
            'priority over general week-by-week information.',
      ),
      const RowLine(),
      const SizedBox(height: 10),
      Row(
        spacing: 10,
        children: [
          RoundButton(
            glyph: Glyphs.back,
            label: 'Previous week',
            onTap: selected == 0 ? null : () => select(selected - 1),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                week.title,
                textAlign: TextAlign.center,
                style: TypeScale.heading,
              ),
            ),
          ),
          RoundButton(
            glyph: Glyphs.next,
            label: 'Next week',
            onTap: selected == _lastWeek ? null : () => select(selected + 1),
          ),
        ],
      ),
      if (selected != now) ...[
        const SizedBox(height: 10),
        PillButton(
          'Return to your current week',
          small: true,
          look: ButtonLook.plain,
          onTap: () => select(now),
        ),
      ],
    ];
  }

  List<Widget> _checklist(Widget Function(List<Widget>) top, bool readOnly) {
    final ticks = _savedTicks(
      ref.watch(settingsProvider).requireValue[_checklistKey],
    );
    final items = pregnancyChecklists.expand((group) => group.items);
    final done = items.where((item) => ticks.contains(item.id)).length;
    return [
      top([
        TextRow(
          title: '$done of ${items.length} done',
          text:
              'A flexible private list. Nothing here replaces the schedule made '
              'with your prenatal-care team.',
        ),
        if (readOnly) const Text(partnerReadOnlyText),
      ]),
      for (final group in pregnancyChecklists)
        DesignCard(
          key: ValueKey(group.id),
          title: group.title,
          trailing: group.weeks,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (final (index, item) in group.items.indexed) ...[
                if (index > 0) const RowLine(),
                PetalRow(
                  title: item.label,
                  text: item.detail,
                  filled: ticks.contains(item.id),
                  toggles: true,
                  onTap: readOnly ? null : () => _toggle(item.id),
                ),
              ],
            ],
          ),
        ),
    ];
  }

  List<Widget> _questions() => [
    for (final (index, faq) in pregnancyFaqs.indexed) ...[
      if (index > 0) const RowLine(),
      CardRow(
        key: ValueKey(faq.id),
        title: faq.question,
        glyph: Glyphs.help,
        onTap: () => _push(context, _AnswerScreen(faq)),
      ),
    ],
  ];

  Widget _sources() => RowsCard(
    title: 'Reviewed sources',
    rows: [
      const Padding(
        padding: EdgeInsets.only(bottom: 10),
        child: Text(
          'Content is original and grounded in current public-health guidance.',
        ),
      ),
      for (final source in pregnancySources)
        MergeSemantics(
          child: Semantics(
            link: true,
            child: CardRow(
              title: source.label,
              glyph: Glyphs.article,
              onTap: () =>
                  ref.read(deviceProvider).openLink(Uri.parse(source.url)),
            ),
          ),
        ),
    ],
  );
}

class _AnswerScreen extends ConsumerWidget {
  const _AnswerScreen(this.faq);
  final PregnancyFaq faq;

  @override
  Widget build(BuildContext context, WidgetRef ref) => SubScreen(
    title: 'To ask',
    children: [
      DesignCard(
        title: faq.question,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 14,
          children: [
            Text(faq.answer),
            MergeSemantics(
              child: Semantics(
                link: true,
                child: PillButton(
                  'Read source',
                  small: true,
                  look: ButtonLook.plain,
                  onTap: () => ref
                      .read(deviceProvider)
                      .openLink(Uri.parse(faq.sourceUrl)),
                ),
              ),
            ),
          ],
        ),
      ),
    ],
  );
}
