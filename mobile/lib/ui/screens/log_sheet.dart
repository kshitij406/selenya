import 'dart:convert';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/content/tracker_catalog.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/safety.dart';
import '../../domain/js_text.dart';
import '../../domain/limits.dart';
import '../../domain/log_draft.dart';
import '../../domain/taxonomy.dart';
import '../components/app_sheet.dart';
import '../components/basics.dart';
import '../components/safety_banner.dart';
import '../theme.dart';
import 'today_model.dart' show pregnancySafetyStatus;

/// The section a quick action jumps to.
enum TrackerFocus { flow, symptoms, intimacy }

/// The only place daily data is entered.
Future<void> openLogSheet(
  BuildContext context,
  ISODate date, {
  TrackerFocus? focus,
}) => showAppSheet<void>(
  context,
  title: formatLong(date, Localizations.localeOf(context).toString()),
  builder: (_) => LogSheet(date: date, focus: focus),
);

const _safetyToggles = [
  ('heavySoakingTwoHoursPlus', 'Soaking a pad/tampon hourly, 2+ hrs'),
  ('dizziness', 'Dizziness'),
  ('lightheadedness', 'Lightheadedness'),
  ('chestPain', 'Chest pain'),
  ('shortnessOfBreath', 'Trouble breathing'),
  ('bleedingBetweenPeriods', 'Bleeding between periods'),
  ('bleedingAfterMenopause', 'Bleeding after menopause'),
  ('suddenSeverePelvicPain', 'Sudden severe pelvic pain'),
  ('persistentOrRecurringPelvicPain', 'Pelvic pain that keeps recurring'),
];
const _pregnancySafetyToggles = [
  ('pregnancyVaginalBleeding', 'Vaginal bleeding'),
  ('pregnancyPelvicPain', 'Pelvic pain'),
  ('pregnancyFainting', 'Fainting'),
  ('pregnancyShoulderPain', 'Shoulder pain'),
];
const _providerNames = {
  'apple-health': 'Apple Health',
  'health-connect': 'Health Connect',
};

class LogSheet extends ConsumerStatefulWidget {
  const LogSheet({super.key, required this.date, this.focus});
  final ISODate date;
  final TrackerFocus? focus;
  @override
  ConsumerState<LogSheet> createState() => _LogSheetState();
}

class _LogSheetState extends ConsumerState<LogSheet> {
  final _sectionKeys = {
    for (final focus in TrackerFocus.values) focus: GlobalKey(),
  };
  DailyLog? _draft;
  late DailyLog _stored;

  /// Saving was tried, so mistakes in numbers show as they are typed.
  bool _checked = false;
  String _query = '';
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final stored = await ref.read(storeProvider).dailyLog(widget.date);
    if (!mounted) return;
    _stored = normalizeDailyLog(stored ?? DailyLog.empty(widget.date));
    setState(() => _draft = _stored);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _sectionKeys[widget.focus]?.currentContext;
      if (target == null) return;
      Scrollable.ensureVisible(
        target,
        duration: MediaQuery.disableAnimationsOf(context)
            ? Duration.zero
            : const Duration(milliseconds: 320),
        curve: AppMotion.easeOut,
      );
    });
  }

  void _edit(DailyLog next) => setState(() => _draft = next);

  Future<void> _save(DailyLog draft) async {
    if (_saving) return;
    final problems = newNumberErrors(_stored, draft);
    if (problems.isNotEmpty) {
      setState(() {
        _checked = true;
        _error = 'Not saved yet. ${problems.values.join(' ')}';
      });
      return;
    }
    setState(() {
      _saving = true;
      _error = null;
    });
    final store = ref.read(storeProvider);
    try {
      dailyLogHasEntry(draft)
          ? await store.putDailyLog(draft)
          : await store.deleteDailyLog(widget.date);
      if (mounted) Navigator.of(context).pop();
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'This check-in could not be saved. Please try again.';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final draft = _draft;
    if (draft == null) return const SizedBox(height: 320);
    final partner = ref.watch(partnerViewProvider);
    if (partner.active) return _ReadOnlyLog(draft, label: partner.label);

    final settings = ref.watch(settingsProvider).value ?? const {};
    final profile = ref.watch(profileProvider).value;
    final pregnancyStatus = profile == null
        ? 'none'
        : pregnancySafetyStatus(profile, draft.pregnancyTest);
    final customization = normalizeTrackerCustomization(
      _decoded(settings[trackerCustomizationKey]),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 18,
      children: [
        AppField(
          label: 'Find a tracker',
          child: TextField(
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.search,
            onChanged: (value) => setState(() => _query = value),
            decoration: const InputDecoration(
              hintText: 'Search symptoms, tests, activity…',
            ),
          ),
        ),
        _coverage(draft),
        _safety(draft, pregnancyStatus),
        for (final id in customization.order)
          if (!customization.hidden.contains(id)) ?_section(id, draft),
        if (_error case final error?)
          Semantics(
            liveRegion: true,
            child: Text(
              error,
              style: AppText.sans(13, color: AppColors.red500, height: 1.45),
            ),
          ),
        CtaButton(
          draft.checkInComplete == true
              ? 'Save complete check-in'
              : 'Save check-in',
          onTap: _saving ? null : () => _save(draft),
        ),
      ],
    );
  }

  static Object? _decoded(String? json) {
    try {
      return json == null ? null : jsonDecode(json);
    } on FormatException {
      return null;
    }
  }

  /// What to say under a number field: a mistake, or a note about a saved value
  /// that is out of range. That one can stay.
  ({String? error, String? note}) _numberHelp(DailyLog draft, String field) {
    final value = draft.json[field] as num?;
    if (value == _stored.json[field]) {
      final old = limitError(field, value);
      return (error: null, note: old == null ? null : 'Please check. $old');
    }
    return (error: _checked ? limitError(field, value) : null, note: null);
  }

  Widget _coverage(DailyLog draft) {
    final complete = draft.checkInComplete == true;
    return _LogGroup(
      title: 'Check-in coverage',
      text: 'Mark this after you have reviewed today—even if nothing needs logging.',
      tinted: complete,
      trailing: AppChip(
        complete ? '✓ Complete' : 'Mark complete',
        teal: true,
        selected: complete,
        onTap: () =>
            _edit(draft.copyWith({'checkInComplete': complete ? null : true})),
      ),
    );
  }

  Widget _safety(DailyLog draft, String pregnancyStatus) {
    final result = evaluateSafetyTriage(
      buildSafetyTriageInput(
        draft.safetyCheckIn,
        pregnancyStatus: pregnancyStatus,
      ),
    );
    return _LogGroup(
      title: 'Any of these right now?',
      text: 'Optional. Answers here are used only for a local, non-diagnostic care-level check — nothing is sent anywhere.',
      children: [
        _Chips([
          for (final (id, label) in [
            ..._safetyToggles,
            if (pregnancyStatus != 'none') ..._pregnancySafetyToggles,
            ('thoughtsOfSelfHarm', 'Thoughts of self-harm'),
          ])
            AppChip(
              label,
              selected: draft.safetyCheckIn?[id] == true,
              onTap: () => _edit(toggleSafetyAnswer(draft, id)),
            ),
        ]),
        if (result.urgency != SafetyUrgency.none) SafetyBanner(result),
      ],
    );
  }

  /// One tracker in the user's order, or null when the search hides it.
  Widget? _section(String id, DailyLog draft) => switch (id) {
    'flow' => _flow(draft),
    'symptoms' => _symptoms(draft),
    'mood' => _moods(draft),
    'discharge' => _discharge(draft),
    'intimacy' => _intimacy(draft),
    'fertility' => _fertility(draft),
    'digestion' => _structured(
      draft,
      field: 'digestion',
      title: 'Digestion',
      text: 'Appetite, nausea, bloating, and stool changes',
      tone: 'violet',
      search: 'Digestion appetite stool',
      options: digestionEvents,
    ),
    'movement' => _structured(
      draft,
      field: 'activities',
      title: 'Movement',
      text: 'Choose every activity that applies',
      tone: 'teal',
      search: 'Movement activity exercise',
      options: activityEvents,
    ),
    'wellbeing' => _structured(
      draft,
      field: 'lifestyle',
      title: 'Daily context',
      text: 'Context for your own patterns—not a medical conclusion',
      tone: 'sun',
      search: 'Daily context lifestyle',
      options: lifestyleEvents,
    ),
    'measurements' => _measurements(draft),
    'notes' => _notes(draft),
    _ => _eventGroup(id, draft),
  };

  List<TaxonomyOption> _matching(String section, List<TaxonomyOption> all) =>
      matchingOptions(_query, section, all, (option) => option.label);
  List<String> _matchingNames(String section, List<String> all) =>
      matchingOptions(_query, section, all, (name) => name);

  /// Single-choice chips for a text field of the log.
  Widget _choices(
    DailyLog draft,
    String field,
    List<TaxonomyOption> options, {
    bool teal = false,
  }) => _Chips([
    for (final option in options)
      AppChip(
        option.label,
        teal: teal,
        selected: draft.json[field] == option.id,
        onTap: () => _edit(toggleValue(draft, field, option.id)),
      ),
  ]);

  Widget? _flow(DailyLog draft) {
    final options = _matching('Period flow', flows);
    if (options.isEmpty) return null;
    return _Tracker(
      key: _sectionKeys[TrackerFocus.flow],
      title: 'Flow',
      badge: _ImportBadge(draft, 'flow'),
      children: [_choices(draft, 'flow', options)],
    );
  }

  Widget? _symptoms(DailyLog draft) {
    const search = 'Symptoms severity routine impact';
    final names = _matchingNames(search, symptoms);
    if (names.isEmpty) return null;
    final chosen = draft.symptoms ?? const [];
    return _Tracker(
      key: _sectionKeys[TrackerFocus.symptoms],
      title: 'Symptoms',
      children: [
        _Chips([
          for (final name in names)
            AppChip(
              name,
              icon: symptomIcon(name),
              selected: chosen.contains(name),
              onTap: () => _edit(toggleSymptom(draft, name)),
            ),
        ]),
        for (final name in _matchingNames(search, chosen))
          _symptomDetail(draft, name),
      ],
    );
  }

  Widget _symptomDetail(DailyLog draft, String symptom) {
    final rating = draft.symptomRatings?[symptom] as Map?;
    Widget choices(String title, String key, List<TaxonomyOption> options) =>
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 6,
          children: [
            Text(title, style: AppText.muted),
            Semantics(
              container: true,
              explicitChildNodes: true,
              label: '$symptom: $title',
              child: _Chips([
                for (final option in options)
                  AppChip(
                    option.label,
                    selected: rating?[key] == option.id,
                    onTap: () =>
                        _edit(rateSymptom(draft, symptom, key, option.id)),
                  ),
              ]),
            ),
          ],
        );
    return Container(
      padding: const EdgeInsets.all(13),
      decoration: BoxDecoration(
        color: AppColors.surfaceRaised,
        border: Border.all(color: AppColors.lineSoft),
        borderRadius: BorderRadius.circular(21),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 10,
        children: [
          Row(
            spacing: 8,
            children: [
              Expanded(
                child: Text(
                  '${symptomIcon(symptom)} $symptom'.trim(),
                  semanticsLabel: symptom,
                  style: AppText.sans(16, weight: 700),
                ),
              ),
              Text('Optional detail', style: AppText.muted),
            ],
          ),
          choices('Intensity', 'severity', symptomSeverities),
          choices('Effect on your routine', 'impairment', symptomImpairments),
        ],
      ),
    );
  }

  Widget? _moods(DailyLog draft) {
    final names = _matchingNames('Mood', moods);
    if (names.isEmpty) return null;
    return _Tracker(
      title: 'Mood',
      children: [
        _Chips([
          for (final name in names)
            AppChip(
              name,
              icon: moodIcon(name),
              selected: draft.moods?.contains(name) ?? false,
              onTap: () =>
                  _edit(draft.copyWith({'moods': toggled(draft.moods, name)})),
            ),
        ]),
      ],
    );
  }

  Widget? _discharge(DailyLog draft) {
    final options = _matching('Discharge', discharges);
    return options.isEmpty
        ? null
        : _Tracker(
            title: 'Discharge',
            children: [_choices(draft, 'discharge', options)],
          );
  }

  Widget? _intimacy(DailyLog draft) {
    final options = _matching('Sex and sex drive intimacy', sexOptions);
    if (options.isEmpty) return null;
    return _Tracker(
      key: _sectionKeys[TrackerFocus.intimacy],
      title: 'Sex & drive',
      text:
          'Choose every item that applies. These entries stay on your device.',
      children: [
        _Chips([
          for (final option in options)
            AppChip(
              option.label,
              selected: draft.intimacyEvents?.contains(option.id) ?? false,
              onTap: () => _edit(toggleIntimacy(draft, option.id)),
            ),
        ]),
      ],
    );
  }

  Widget? _fertility(DailyLog draft) {
    final tests = _matching('Pregnancy test fertility', pregnancyTestResults);
    final showBbt = sectionMatches(_query, const [
      'fertility',
      'basal body temperature bbt',
    ]);
    final showOpk = sectionMatches(_query, const [
      'fertility',
      'ovulation test opk',
    ]);
    if (tests.isEmpty &&
        !showBbt &&
        !showOpk &&
        !sectionMatches(_query, const ['pregnancy test'])) {
      return null;
    }
    final bbt = draft.bbt;
    return _Tracker(
      title: 'Fertility',
      children: [
        if (showBbt || showOpk)
          _Pair([
            if (showBbt)
              _NumberField(
                label: 'BBT (°C)',
                badge: _ImportBadge(draft, 'bbt'),
                initial: bbt == null ? '' : (bbt / 100).toStringAsFixed(2),
                hint: '36.50',
                decimals: true,
                help: _numberHelp(draft, 'bbt'),
                onChanged: (value) => _edit(
                  setValue(
                    draft,
                    'bbt',
                    value == null ? null : (value * 100).round(),
                  ),
                ),
              ),
            if (showOpk)
              _Labelled(
                label: 'Ovulation test',
                badge: _ImportBadge(draft, 'opk'),
                child: _choices(draft, 'opk', const [
                  TaxonomyOption(id: 'positive', label: 'Positive'),
                  TaxonomyOption(id: 'negative', label: 'Negative'),
                ], teal: true),
              ),
          ]),
        if (tests.isNotEmpty)
          _Labelled(
            label: 'Pregnancy test',
            child: _choices(draft, 'pregnancyTest', tests),
          ),
      ],
    );
  }

  Widget? _structured(
    DailyLog draft, {
    required String field,
    required String title,
    required String text,
    required String tone,
    required String search,
    required List<TaxonomyOption> options,
  }) {
    final shown = _matching(search, options);
    if (shown.isEmpty) return null;
    final selected = structuredSelection(draft, field, options);
    return _LogGroup(
      title: title,
      text: text,
      trailing: _ToneDot(tone),
      children: [
        _Chips([
          for (final option in shown)
            AppChip(
              option.label,
              teal: tone == 'teal',
              selected: selected.contains(option.id),
              onTap: () =>
                  _edit(toggleStructured(draft, field, options, option.id)),
            ),
        ]),
      ],
    );
  }

  Widget? _eventGroup(String id, DailyLog draft) {
    final group = trackerGroups.where((group) => group.id == id).firstOrNull;
    if (group == null) return null;
    final items = _matchingNames(
      '${group.label} ${group.description}',
      group.items,
    );
    if (items.isEmpty) return null;
    return _LogGroup(
      title: group.label,
      text: group.description,
      trailing: _ToneDot(group.tone),
      children: [
        _Chips([
          for (final item in items)
            AppChip(
              item,
              teal: group.tone == 'teal',
              selected: draft.events?.contains(item) ?? false,
              onTap: () => _edit(
                draft.copyWith({'events': toggled(draft.events, item)}),
              ),
            ),
        ]),
      ],
    );
  }

  Widget? _measurements(DailyLog draft) {
    if (!sectionMatches(_query, const [
      'daily measurements',
      'weight',
      'water',
      'sleep',
      'steps',
    ])) {
      return null;
    }
    Widget field(
      String label,
      String name,
      num? value, {
      bool decimals = false,
    }) => _NumberField(
      label: label,
      badge: _ImportBadge(draft, name),
      initial: value == null ? '' : jsNumberText(value),
      decimals: decimals,
      help: _numberHelp(draft, name),
      onChanged: (value) => _edit(setValue(draft, name, value)),
    );
    return _Tracker(
      title: 'Daily measurements',
      children: [
        _Pair([
          field('Weight (kg)', 'weightKg', draft.weightKg, decimals: true),
          field('Water (ml)', 'waterMl', draft.waterMl),
        ]),
        _Pair([
          field('Sleep (minutes)', 'sleepMinutes', draft.sleepMinutes),
          field('Steps', 'steps', draft.steps),
        ]),
      ],
    );
  }

  Widget? _notes(DailyLog draft) =>
      !sectionMatches(_query, const ['notes', 'journal free-form context'])
      ? null
      : AppField(
          label: 'Notes',
          child: TextFormField(
            initialValue: draft.notes,
            minLines: 3,
            maxLines: 8,
            textCapitalization: TextCapitalization.sentences,
            onChanged: (value) =>
                _edit(draft.copyWith({'notes': value.isEmpty ? null : value})),
          ),
        );
}

class _Chips extends StatelessWidget {
  const _Chips(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) =>
      Wrap(spacing: 8, runSpacing: 8, children: children);
}

/// Two fields side by side, or stacked when the text is large.
class _Pair extends StatelessWidget {
  const _Pair(this.children);
  final List<Widget> children;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.textScalerOf(context).scale(10) > 13
      ? Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: children,
        )
      : Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 12,
          children: [for (final child in children) Expanded(child: child)],
        );
}

/// A section without a card around it.
class _Tracker extends StatelessWidget {
  const _Tracker({
    super.key,
    required this.title,
    required this.children,
    this.text,
    this.badge,
  });
  final String title;
  final String? text;
  final Widget? badge;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 10,
    children: [
      Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        spacing: 8,
        children: [
          Flexible(child: Semantics(header: true, child: SectionLabel(title))),
          ?badge,
        ],
      ),
      if (text case final text?) Text(text, style: AppText.muted),
      ...children,
    ],
  );
}

/// A section in its own card.
class _LogGroup extends StatelessWidget {
  const _LogGroup({
    required this.title,
    required this.text,
    this.trailing,
    this.children = const [],
    this.tinted = false,
  });
  final String title;
  final String text;
  final Widget? trailing;
  final List<Widget> children;
  final bool tinted;

  @override
  Widget build(BuildContext context) => AppCard(
    radius: 21,
    padding: const EdgeInsets.all(17),
    gradient: tinted
        ? const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [AppColors.teal100, Color(0xFFFFFEFB)],
          )
        : const RadialGradient(
            center: Alignment(1.08, -1.08),
            radius: 0.7,
            colors: [Color(0xFFFDEEF0), Color(0xFFFFFEFB)],
          ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Row(
          spacing: 12,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Semantics(header: true, child: SectionLabel(title)),
                  Text(text, style: AppText.muted),
                ],
              ),
            ),
            ?trailing,
          ],
        ),
        ...children,
      ],
    ),
  );
}

class _ToneDot extends StatelessWidget {
  const _ToneDot(this.tone);
  final String tone;

  @override
  Widget build(BuildContext context) {
    final (fill, ring) = switch (tone) {
      'teal' => (AppColors.teal600, AppColors.teal100),
      'sun' => (AppColors.yellow500, AppColors.yellow100),
      'violet' => (AppColors.purple500, const Color(0x21856F9D)),
      _ => (AppColors.rose500, AppColors.rose100),
    };
    return Container(
      width: 9,
      height: 9,
      margin: const EdgeInsets.all(5),
      decoration: BoxDecoration(
        color: fill,
        shape: BoxShape.circle,
        boxShadow: [BoxShadow(color: ring, spreadRadius: 5)],
      ),
    );
  }
}

/// Says that a value came from a health import, before it is edited away.
class _ImportBadge extends StatelessWidget {
  const _ImportBadge(this.log, this.field);
  final DailyLog log;
  final String field;

  @override
  Widget build(BuildContext context) {
    final provider = (log.healthImports?[field] as Map?)?['provider'];
    if (provider == null) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        border: Border.all(color: AppColors.lineMedium),
        borderRadius: BorderRadius.circular(99),
      ),
      child: Text(
        'Imported · ${_providerNames[provider] ?? provider}',
        style: AppText.sans(10, weight: 650, color: AppColors.ink650),
      ),
    );
  }
}

class _Labelled extends StatelessWidget {
  const _Labelled({required this.label, required this.child, this.badge});
  final String label;
  final Widget? badge;
  final Widget child;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 7,
    children: [
      Wrap(
        alignment: WrapAlignment.spaceBetween,
        spacing: 6,
        runSpacing: 4,
        children: [
          Text(
            label.toUpperCase(),
            semanticsLabel: label,
            style: AppText.sans(
              10,
              weight: 800,
              color: AppColors.ink650,
              tracking: 0.07,
            ),
          ),
          ?badge,
        ],
      ),
      child,
    ],
  );
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    required this.label,
    required this.initial,
    required this.onChanged,
    this.badge,
    this.hint,
    this.decimals = false,
    this.help = (error: null, note: null),
  });
  final ({String? error, String? note}) help;
  final String label;
  final String initial;
  final ValueChanged<num?> onChanged;
  final Widget? badge;
  final String? hint;
  final bool decimals;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: _Labelled(
      label: label,
      badge: badge,
      child: TextFormField(
        initialValue: initial,
        keyboardType: TextInputType.numberWithOptions(decimal: decimals),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            RegExp(decimals ? r'^\d*[.,]?\d*' : r'\d'),
          ),
          LengthLimitingTextInputFormatter(8),
        ],
        // Some keyboards only offer a comma.
        onChanged: (text) => onChanged(num.tryParse(text.replaceAll(',', '.'))),
        decoration: InputDecoration(
          hintText: hint,
          errorText: help.error,
          errorMaxLines: 3,
          helperText: help.note,
          helperMaxLines: 3,
        ),
      ),
    ),
  );
}

/// A day on a phone that holds someone else's shared data.
class _ReadOnlyLog extends StatelessWidget {
  const _ReadOnlyLog(this.log, {required this.label});
  final DailyLog log;
  final String label;

  @override
  Widget build(BuildContext context) {
    final bbt = log.bbt;
    final rows = [
      ('Flow', log.flow),
      ('Symptoms', log.symptoms?.join(', ')),
      ('Mood', log.moods?.join(', ')),
      ('Discharge', log.discharge),
      ('BBT', bbt == null ? null : '${(bbt / 100).toStringAsFixed(2)}°C'),
      ('Ovulation test', log.opk),
      ('Pregnancy test', log.pregnancyTest),
      ('Notes', log.notes),
    ].where((row) => row.$2?.isNotEmpty ?? false).toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 12,
      children: [
        Text(
          'You’re viewing $label data on this device — read-only. Logging happens on their device. '
          'Partner sharing is not available in this version, so new entries will not appear here.',
          style: AppText.muted,
        ),
        if (rows.isEmpty)
          Text('Nothing logged for this day.', style: AppText.muted)
        else
          AppCard(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            child: Column(
              children: [
                for (final row in rows)
                  SettingRow(
                    title: row.$1,
                    last: row == rows.last,
                    trailing: Text(
                      row.$2!,
                      textAlign: TextAlign.end,
                      style: AppText.muted,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}
