import 'dart:convert';
import 'dart:math' as math;

import 'package:collection/collection.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/pregnancy_guide.dart';
import '../../domain/dates.dart';
import '../../domain/engine/pregnancy.dart';
import '../../domain/engine/safety.dart';
import '../components/basics.dart';
import '../components/dialogs.dart';
import '../components/health.dart';
import '../components/safety_banner.dart';
import '../theme.dart';

const _checklistKey = 'pregnancyChecklistCompleted';

const _datingReferenceLabels = {
  'clinician-edd': 'Clinician-assigned due date',
  'lmp': 'Last-period start',
  'conception': 'Conception date',
  'ivf-day-3': 'Day-3 embryo-transfer date',
  'ivf-day-5': 'Day-5 embryo-transfer date',
};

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

enum _Tab {
  week('This week'),
  checklist('Checklist'),
  questions('Questions');

  const _Tab(this.label);
  final String label;
}

class PregnancyScreen extends ConsumerStatefulWidget {
  const PregnancyScreen({super.key});

  @override
  ConsumerState<PregnancyScreen> createState() => _PregnancyScreenState();
}

class _PregnancyScreenState extends ConsumerState<PregnancyScreen> {
  var _tab = _Tab.week;
  int? _selectedWeek;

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
    final dating = storedPregnancyDating(
      ref.watch(profileProvider).requireValue,
      ref.watch(settingsProvider).requireValue,
    );
    final current = dating == null ? null : pregnancyTimeline(dating, today);
    if (current == null) {
      return const HealthPage(
        title: 'Pregnancy',
        backLabel: 'Close',
        children: [
          HealthEmpty(
            'Check the pregnancy date',
            'The dating source is missing or outside the supported pregnancy '
                'window. Update it in pregnancy settings.',
          ),
        ],
      );
    }

    final log = ref
        .watch(logsProvider)
        .requireValue
        .firstWhereOrNull((log) => log.date == today);
    final safety = evaluateSafetyTriage(
      buildSafetyTriageInput(log?.safetyCheckIn, pregnancyStatus: 'confirmed'),
    );
    final locale = Localizations.localeOf(context).toString();
    final reference =
        '${_datingReferenceLabels[current.dating.method]}: '
        '${formatShort(current.dating.inputDate, locale)}';

    return HealthPage(
      title: 'Pregnancy guide',
      backLabel: 'Close pregnancy guide',
      children: [
        if (safety.urgency != SafetyUrgency.none)
          Semantics(
            container: true,
            label: 'Safety notice',
            child: SafetyBanner(safety),
          ),
        _hero(current, reference, locale),
        _Tabs(selected: _tab, onSelect: (tab) => setState(() => _tab = tab)),
        ...switch (_tab) {
          _Tab.week => _week(current),
          _Tab.checklist => _checklist(),
          _Tab.questions => _questions(),
        },
        Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(
            '$reference · Educational only, not prenatal care',
            textAlign: TextAlign.center,
            style: healthLede,
          ),
        ),
      ],
    );
  }

  Widget _hero(PregnancyTimeline current, String reference, String locale) {
    final provisional = current.dating.provisional;
    return HealthHero(
      kicker: 'Trimester ${current.trimester}',
      title: '${current.week} weeks, ${current.dayOfWeek} days.',
      children: [
        const SizedBox(height: 12),
        Text(
          '${provisional ? 'Estimated due date' : 'Due date'} '
          '${formatLong(current.estimatedDueDate, locale)} · '
          '${current.daysRemaining} days on the calendar',
          style: healthLede,
        ),
        const SizedBox(height: 12),
        HealthNote(
          '$reference · '
          '${provisional ? 'Provisional until reviewed by your prenatal-care team' : 'Clinician assigned'}',
        ),
        const SizedBox(height: 11),
        HealthMeter(
          (current.week * 7 + current.dayOfWeek) / 280,
          height: 5,
          end: const Color(0xFFEFA537),
        ),
        const SizedBox(height: 3),
      ],
    );
  }

  List<Widget> _week(PregnancyTimeline current) {
    final selected = _selectedWeek ??= math.min(current.week, 42);
    final week = pregnancyWeekDetail(selected);
    void select(int value) => setState(() => _selectedWeek = value);
    return [
      Row(
        spacing: 10,
        children: [
          HealthIconButton(
            label: 'Previous week',
            onTap: selected == 0
                ? null
                : () => select(math.max(0, selected - 1)),
            child: const HealthGlyph('‹'),
          ),
          Expanded(
            child: Semantics(
              liveRegion: true,
              child: Text(
                week.title,
                textAlign: TextAlign.center,
                style: healthTitle(22, height: 1.15, tracking: 0),
              ),
            ),
          ),
          HealthIconButton(
            label: 'Next week',
            onTap: selected == 42
                ? null
                : () => select(math.min(42, selected + 1)),
            child: const HealthGlyph('›'),
          ),
        ],
      ),
      if (selected != current.week)
        HealthAction(
          'Return to your current week',
          secondary: true,
          onTap: () => select(current.week),
        ),
      HealthPanel(
        children: [
          const HealthKicker('Development'),
          const SizedBox(height: 7),
          _Heading(
            'What is taking shape',
            style: healthTitle(25, height: 1.15, tracking: 0),
          ),
          const SizedBox(height: 10),
          Text(week.development, style: healthLede),
        ],
      ),
      HealthPanel(
        children: [
          const HealthKicker('Your body'),
          const SizedBox(height: 9),
          Text(week.body, style: healthLede),
          const SizedBox(height: 14),
          HealthNote(week.overview),
        ],
      ),
      HealthReliefCard(
        children: [
          const HealthKicker('One useful focus', color: HealthColors.deepMoss),
          const SizedBox(height: 7),
          _Heading(week.focus, style: HealthReliefCard.heading),
          const SizedBox(height: 6),
          Text(
            'Your own care team’s dates and advice take priority over general '
            'week-by-week information.',
            style: HealthReliefCard.text,
          ),
        ],
      ),
      const HealthNote(
        'Bleeding heavier than spotting, severe persistent belly pain, trouble '
        'breathing, fainting, fluid leaking, or a noticeable reduction in baby '
        'movement can need immediate care. Contact emergency services or your '
        'maternity team; do not wait for an app.',
      ),
    ];
  }

  List<Widget> _checklist() {
    final ticks = _savedTicks(
      ref.watch(settingsProvider).requireValue[_checklistKey],
    );
    final items = pregnancyChecklists.expand((group) => group.items);
    final done = items.where((item) => ticks.contains(item.id)).length;
    final completion = (done / items.length * 100).round();
    final readOnly = ref.watch(partnerViewProvider).active;
    return [
      if (readOnly) const HealthNote(partnerReadOnlyText),
      HealthPanel(
        children: [
          HealthSectionHead('Your plan', '$completion% complete'),
          const SizedBox(height: 14),
          HealthMeter(completion / 100),
          const SizedBox(height: 10),
          Text(
            'A flexible private list. Nothing here replaces the schedule made '
            'with your prenatal-care team.',
            style: healthLede,
          ),
        ],
      ),
      for (final group in pregnancyChecklists)
        HealthPanel(
          key: ValueKey(group.id),
          children: [
            HealthSectionHead(group.title, group.weeks),
            const SizedBox(height: 6),
            for (final item in group.items)
              _CheckRow(
                item: item,
                checked: ticks.contains(item.id),
                last: item == group.items.last,
                onTap: readOnly ? null : () => _toggle(item.id),
              ),
          ],
        ),
    ];
  }

  List<Widget> _questions() => [
    HealthPanel(
      children: [
        const HealthKicker('Quick answers'),
        const SizedBox(height: 8),
        _Heading(
          'Questions that deserve calm answers.',
          style: healthTitle(34, height: 0.96, tracking: -0.045),
        ),
        const SizedBox(height: 14),
        for (final faq in pregnancyFaqs)
          HealthDetails(
            key: ValueKey(faq.id),
            title: faq.question,
            child: SourcedText(faq.answer, faq.sourceUrl),
          ),
      ],
    ),
    HealthPanel(
      children: [
        const HealthKicker('Reviewed sources'),
        const SizedBox(height: 9),
        Text(
          'Content is original and grounded in current public-health guidance.',
          style: healthLede,
        ),
        const SizedBox(height: 12),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            for (final source in pregnancySources)
              SourceLink(source.label, source.url),
          ],
        ),
      ],
    ),
  ];
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.selected, required this.onSelect});
  final _Tab selected;
  final ValueChanged<_Tab> onSelect;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0xADFFFFFF),
      border: Border.all(color: HealthColors.line),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      spacing: 4,
      children: [
        for (final tab in _Tab.values)
          Expanded(
            child: Pressable(
              selected: tab == selected,
              onTap: () => onSelect(tab),
              child: Container(
                constraints: const BoxConstraints(minHeight: 38),
                alignment: Alignment.center,
                decoration: tab == selected
                    ? BoxDecoration(
                        color: HealthColors.ink,
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: const [
                          BoxShadow(
                            color: Color(0x2934272E),
                            offset: Offset(0, 7),
                            blurRadius: 16,
                          ),
                        ],
                      )
                    : null,
                child: Text(
                  tab.label,
                  textAlign: TextAlign.center,
                  style: AppText.sans(
                    12,
                    weight: 750,
                    color: tab == selected
                        ? Colors.white
                        : HealthColors.softInk,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.text, {required this.style});
  final String text;
  final TextStyle style;

  @override
  Widget build(BuildContext context) =>
      Semantics(header: true, child: Text(text, style: style));
}

class _CheckRow extends StatelessWidget {
  const _CheckRow({
    required this.item,
    required this.checked,
    required this.last,
    required this.onTap,
  });
  final PregnancyChecklistItem item;
  final bool checked;
  final bool last;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Pressable(
      toggled: checked,
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          border: last
              ? null
              : const Border(bottom: BorderSide(color: HealthColors.line)),
        ),
        child: Row(
          spacing: 14,
          children: [
            Container(
              width: 26,
              height: 26,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: checked ? HealthColors.moss : null,
                border: Border.all(
                  color: checked ? HealthColors.moss : const Color(0x3D46333C),
                  width: 1.5,
                ),
                borderRadius: BorderRadius.circular(9),
              ),
              child: checked
                  ? const ExcludeSemantics(
                      child: Icon(Icons.check, size: 16, color: Colors.white),
                    )
                  : null,
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    item.label,
                    style: AppText.sans(
                      14,
                      weight: 700,
                      color: HealthColors.ink,
                    ),
                  ),
                  Text(
                    item.detail,
                    style: AppText.sans(
                      11,
                      color: HealthColors.softInk,
                      height: 1.4,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
