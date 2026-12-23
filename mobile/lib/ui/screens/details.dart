// Your details: what setup no longer asks, and the answers it did ask. All of
// it was already part of the stored profile.
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../domain/age.dart';
import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart' show addDays;
import '../../domain/health_profile.dart';
import '../../domain/limits.dart';
import '../../domain/setting_keys.dart';
import '../design/grow_route.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/chip_flow.dart';
import '../design/fields.dart';
import '../design/glyphs.dart';
import '../design/loading.dart';
import '../design/rows.dart';
import '../design/tokens.dart';
import '../design/wheel.dart';
import 'onboarding_model.dart';
import 'page_actions.dart';
import 'type_year.dart';

/// Where an answer is in the profile. No section means the profile itself.
typedef _Field = ({String? section, String name});

const _notAnswered = 'Not answered';

class DetailsScreen extends ConsumerStatefulWidget {
  const DetailsScreen({super.key});
  @override
  ConsumerState<DetailsScreen> createState() => _DetailsScreenState();
}

class _DetailsScreenState extends ConsumerState<DetailsScreen>
    with PageActions {
  @override
  Widget build(BuildContext context) {
    final profile = ref.watch(profileProvider).value;
    if (profile == null) {
      return const LoadingPage(label: 'Loading your details');
    }
    final goal = profile.primaryGoal;
    final cycle = profile.cycle, life = profile.wellbeing;
    final since = profile.reproductive.tryingSince;
    return SubScreen(
      title: 'Your details',
      note: 'All of this is optional.',
      children: [
        RowsCard(
          rows: [
            CardRow(
              title: 'Name',
              text: profile.displayName ?? _notAnswered,
              glyph: Glyphs.edit,
              onTap: () => _name(profile),
            ),
            CardRow(
              title: 'Year of birth',
              text: profile.birthYear?.toString() ?? _notAnswered,
              glyph: Glyphs.calendar,
              onTap: () => _birthYear(profile),
            ),
            CardRow(
              title: 'Height',
              text: _amount(profile.heightCm, 'cm'),
              glyph: Glyphs.graphs,
              onTap: () => _measure('Height', 'heightCm', 'cm'),
            ),
            CardRow(
              title: 'Weight',
              text: _amount(profile.weightKg, 'kg'),
              glyph: Glyphs.graphs,
              onTap: () => _measure('Weight', 'weightKg', 'kg'),
            ),
          ],
        ),
        const SectionTitle('Your cycle'),
        RowsCard(
          rows: [
            if (goal != 'pregnancy') ...[
              CardRow(
                title: 'Usual cycle',
                text: _amount(cycle.typicalCycleLength, 'days'),
                glyph: Glyphs.flow,
                onTap: () => _length(
                  'How long is your cycle, usually?',
                  'cycleLength',
                  cycle.typicalCycleLength ?? usualCycleLength,
                  (days) async {
                    await _put({
                      'cycle': {'typicalCycleLength': days},
                    });
                    await ref
                        .read(storeProvider)
                        .setSetting(SK.cycleLength, '$days');
                  },
                ),
              ),
              CardRow(
                title: 'Usual period',
                text: _amount(cycle.typicalPeriodLength, 'days'),
                glyph: Glyphs.flow,
                onTap: () => _length(
                  'How long is your period, usually?',
                  'periodLength',
                  cycle.typicalPeriodLength ?? usualPeriodLength,
                  (days) => _put({
                    'cycle': {'typicalPeriodLength': days},
                  }),
                ),
              ),
              _oneRow(
                'Predictable cycles',
                Glyphs.graphs,
                'Are your cycles predictable?',
                (section: 'cycle', name: 'regularity'),
                regularityOptions,
                profile,
              ),
              _manyRow(
                'Cycle signs',
                Glyphs.warning,
                'Do any of these describe your cycle?',
                (section: 'cycle', name: 'abnormalities'),
                abnormalityOptions,
                profile,
                note: 'These answers can add safety prompts or make estimates more cautious. They never identify the cause.',
                notice: const NoticeCard(
                  title: 'Seek urgent care for severe symptoms.',
                  text: 'Sudden severe pelvic pain, fainting, trouble breathing, or very heavy bleeding with dizziness cannot be assessed in an app.',
                ),
              ),
            ],
            if (goal == 'ttc')
              DateRow(
                title: 'Trying since',
                empty: _notAnswered,
                monthOnly: true,
                value: since == null ? '' : '$since-01',
                today: ref.watch(todayProvider),
                first: addDays(ref.watch(todayProvider), -365 * 40),
                last: ref.watch(todayProvider),
                onChanged: (date) => _save(
                  () => _put({
                    'reproductive': {
                      'tryingSince': date.isEmpty ? null : date.substring(0, 7),
                    },
                  }),
                ),
              ),
            if (goal == 'pregnancy')
              CardRow(
                title: 'Babies expected',
                text: switch (profile.reproductive.numberOfBabies) {
                  null => _notAnswered,
                  >= 3 => '3 or more',
                  final count => '$count',
                },
                glyph: Glyphs.bump,
                onTap: () => _ask(
                  (profile, save) => _OneAnswer(
                    title: 'How many babies are you expecting?',
                    options: const [
                      ObOption('1', '1'),
                      ObOption('2', '2'),
                      ObOption('3', '3 or more'),
                    ],
                    selected: '${profile.reproductive.numberOfBabies ?? ''}',
                    onSelect: (id) => save({
                      'reproductive': {'numberOfBabies': int.parse(id)},
                    }),
                  ),
                ),
              ),
          ],
        ),
        const SectionTitle('Your health'),
        RowsCard(
          rows: [
            CardRow(
              title: 'Conditions',
              text: _names(conditionOptions, profile.conditions),
              glyph: Glyphs.heart,
              onTap: () => _ask(
                (profile, save) => _ManyAnswers(
                  title: 'Have you been told you have any of these?',
                  note: 'Choose diagnosed or clinician-discussed conditions only. Selenya will never infer one from these questions.',
                  // The pause after a birth counts from setup, so it can only
                  // be taken away here. See docs/SETUP_STEPS.md.
                  options: [
                    for (final option in conditionOptions)
                      if (option.id != 'postpartum' ||
                          profile.conditions.contains(option.id))
                        option,
                  ],
                  values: profile.conditions,
                  onChanged: (values) => save({'conditions': values}),
                  notice: const NoticeCard(
                    title: 'How this is used',
                    text: 'Used to widen uncertainty and tailor caution, not as a diagnosis.',
                  ),
                ),
              ),
            ),
            _manyRow(
              'Noticing at the start',
              Glyphs.trackers,
              'What are you noticing today?',
              (section: 'cycle', name: 'baselineSymptoms'),
              symptomOptions,
              profile,
              note: 'A baseline, not a diagnosis. Selenya only calls something a pattern after it repeats across cycles you track.',
            ),
            _manyRow(
              'Other changes',
              Glyphs.temperature,
              'Any other changes?',
              (section: 'cycle', name: 'hormonalSignals'),
              hormonalSignalOptions,
              profile,
            ),
            _manyRow(
              'Mood changes',
              Glyphs.edit,
              'Which mood or mental-health changes do you want to track?',
              (section: 'wellbeing', name: 'mentalHealthSignals'),
              mentalHealthOptions,
              profile,
            ),
          ],
        ),
        const SectionTitle('Daily life'),
        RowsCard(
          rows: [
            for (final (title, name) in const [
              ('Sleep', 'sleepImpact'),
              ('Skin', 'skinImpact'),
              ('Energy', 'activityImpact'),
            ])
              _oneRow(
                '$title and your cycle',
                Glyphs.graphs,
                'Does your cycle seem to affect your ${title.toLowerCase()}?',
                (section: 'wellbeing', name: name),
                impactOptions,
                profile,
                note: 'These answers are not used to claim cause and effect.',
              ),
            _manyRow(
              'Sleep goals',
              Glyphs.reminder,
              'What would make sleep feel better?',
              (section: 'wellbeing', name: 'sleepGoals'),
              sleepGoalOptions,
              profile,
            ),
            _manyRow(
              'Sexual wellbeing',
              Glyphs.heart,
              'What are your sexual-wellbeing goals?',
              (section: 'wellbeing', name: 'sexualWellnessGoals'),
              sexualWellnessOptions,
              profile,
              alone: 'prefer-not',
            ),
            CardRow(
              title: 'Typical day',
              text: life.activityLevel == 'unknown'
                  ? _notAnswered
                  : _names(activityOptions, [life.activityLevel]),
              glyph: Glyphs.appearance,
              onTap: () => _askOne(
                'What does a typical day feel like?',
                (section: 'wellbeing', name: 'activityLevel'),
                activityOptions,
                note: 'This does not improve period prediction on its own.',
              ),
            ),
            CardRow(
              title: 'Wearable',
              text: life.wearable == 'unknown'
                  ? _notAnswered
                  : _names(wearableOptions, [life.wearable]),
              glyph: Glyphs.phone,
              onTap: () => _askOne('Do you use a wearable?', (
                section: 'wellbeing',
                name: 'wearable',
              ), wearableOptions),
            ),
          ],
        ),
      ],
    );
  }

  static String _amount(num? value, String unit) => value == null
      ? _notAnswered
      : '${value == value.roundToDouble() ? value.round() : value} '
            '${value == 1 && unit == 'days' ? 'day' : unit}';

  static String _names(List<ObOption> options, List<String> values) {
    final names = [
      for (final option in options)
        if (values.contains(option.id)) option.label,
    ];
    return switch (names) {
      [] => _notAnswered,
      [final only] => only,
      [final first, ...] => '$first and ${names.length - 1} more',
    };
  }

  static Object? _read(HealthProfile profile, _Field field) =>
      (field.section == null
      ? profile.json
      : profile.section(field.section!))[field.name];

  static JsonMap _patch(_Field field, Object? value) => field.section == null
      ? {field.name: value}
      : {
          field.section!: {field.name: value},
        };

  Widget _oneRow(
    String title,
    Glyph glyph,
    String question,
    _Field field,
    List<ObOption> options,
    HealthProfile profile, {
    String? note,
  }) => CardRow(
    title: title,
    text: _names(options, [?_read(profile, field) as String?]),
    glyph: glyph,
    onTap: () => _askOne(question, field, options, note: note),
  );

  Widget _manyRow(
    String title,
    Glyph glyph,
    String question,
    _Field field,
    List<ObOption> options,
    HealthProfile profile, {
    String? note,
    Widget? notice,
    String alone = 'none',
  }) {
    List<String> values(HealthProfile profile) =>
        stringList(_read(profile, field)) ?? const [];
    return CardRow(
      title: title,
      text: _names(options, values(profile)),
      glyph: glyph,
      onTap: () => _ask(
        (profile, save) => _ManyAnswers(
          title: question,
          note: note,
          notice: notice,
          options: options,
          values: values(profile),
          alone: alone,
          onChanged: (values) => save(_patch(field, values)),
        ),
      ),
    );
  }

  Future<void> _askOne(
    String question,
    _Field field,
    List<ObOption> options, {
    String? note,
  }) => _ask(
    (profile, save) => _OneAnswer(
      title: question,
      note: note,
      options: options,
      selected: _read(profile, field) as String?,
      onSelect: (id) => save(_patch(field, id)),
    ),
  );

  Future<HealthProfile> _put(JsonMap patch) =>
      ref.read(storeProvider).putHealthProfile(patch);

  Future<void> _save(Future<void> Function() action) => runEdit(() async {
    await action();
    return null;
  }, failure: 'This could not be saved.');

  /// Opens a question. Each answer is saved at once.
  Future<void> _ask(
    Widget Function(HealthProfile profile, ValueChanged<JsonMap> save) build,
  ) => Navigator.of(context).push(
    GrowRoute<void>(
      builder: (_) => Consumer(
        builder: (context, ref, _) {
          final profile = ref.watch(profileProvider).value;
          return profile == null
              ? const LoadingPage(label: 'Loading your details')
              : build(profile, (patch) => _save(() => _put(patch)));
        },
      ),
    ),
  );

  Future<void> _name(HealthProfile profile) async {
    final name = await _textDialog(
      title: 'What should Selenya call you?',
      initial: profile.displayName ?? '',
    );
    if (name == null) return;
    await _save(() => _put({'displayName': name.isEmpty ? null : name}));
  }

  Future<void> _measure(String title, String field, String unit) async {
    final value = ref.read(profileProvider).value?.section('biometrics')[field];
    final text = await _textDialog(
      title: '$title, $unit',
      initial: value == null ? '' : '$value',
      decimals: true,
      error: (text) => limitTextError(field, text),
    );
    if (text == null) return;
    await _save(
      () => _put({
        'biometrics': {field: num.tryParse(text.replaceAll(',', '.'))},
      }),
    );
  }

  Future<String?> _textDialog({
    required String title,
    required String initial,
    bool decimals = false,
    String? Function(String)? error,
  }) => showDialog<String>(
    context: context,
    builder: (_) => _TextDialog(
      title: title,
      initial: initial,
      decimals: decimals,
      error: error,
    ),
  );

  Future<void> _birthYear(HealthProfile profile) {
    final year = int.parse(ref.read(todayProvider).substring(0, 4));
    final saved = keepsBirthYear(profile.birthYear, year)
        ? profile.birthYear!.toInt()
        : null;
    final youngest = year - minimumAge - 1;
    return _wheel(
      title: 'What year were you born?',
      note: 'Cycles can change with age.',
      label: 'Year of birth',
      first: year - oldestAge,
      last: math.max(youngest, saved ?? youngest),
      value: saved,
      prompt: saved == null ? 'Choose a year' : null,
      typeIn: year,
      save: (born) async {
        // Only the stored year can be one that nobody may choose any more.
        if (!validBirthYear(born, year)) return;
        await _put({'birthYear': born, 'privacy': agePrivacy(born, year)});
        await ref.read(storeProvider).setSetting(SK.birthYear, '$born');
      },
    );
  }

  Future<void> _length(
    String title,
    String limit,
    num value,
    Future<void> Function(int days) save,
  ) => _wheel(
    title: title,
    label: title,
    unit: 'days',
    first: limit == 'cycleLength' ? 15 : 1,
    last: limit == 'cycleLength' ? 180 : 30,
    value: value.round(),
    save: save,
  );

  Future<void> _wheel({
    required String title,
    required String label,
    required int first,
    required int last,
    required int? value,
    required Future<void> Function(int) save,
    String? note,
    String? unit,
    String? prompt,
    int? typeIn,
  }) => Navigator.of(context).push(
    GrowRoute<void>(
      builder: (_) => _WheelPage(
        title: title,
        note: note,
        label: label,
        unit: unit,
        first: first,
        last: last,
        value: value,
        prompt: prompt,
        typeIn: typeIn,
        onSave: (value) => _save(() => save(value)),
      ),
    ),
  );
}

class _OneAnswer extends StatelessWidget {
  const _OneAnswer({
    required this.title,
    required this.options,
    required this.selected,
    required this.onSelect,
    this.note,
  });
  final String title;
  final String? note;
  final List<ObOption> options;
  final String? selected;
  final ValueChanged<String> onSelect;

  @override
  Widget build(BuildContext context) => SubScreen(
    title: title,
    note: note,
    wraps: true,
    children: [
      RowsCard(
        rows: [
          for (final option in options)
            CheckRow(
              title: option.label,
              text: option.id == selected ? option.detail : null,
              selected: option.id == selected,
              onTap: () => onSelect(option.id),
            ),
        ],
      ),
    ],
  );
}

class _ManyAnswers extends StatelessWidget {
  const _ManyAnswers({
    required this.title,
    required this.options,
    required this.values,
    required this.onChanged,
    this.note,
    this.notice,
    this.alone = 'none',
  });
  final String title;
  final String? note;
  final Widget? notice;
  final List<ObOption> options;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;

  /// An answer that takes the others away.
  final String alone;

  @override
  Widget build(BuildContext context) => SubScreen(
    title: title,
    note: note,
    wraps: true,
    children: [
      DesignCard(
        child: ChipFlow(
          children: [
            for (final option in options)
              // Nothing chosen already says "none".
              if (option.id != 'none' || values.contains('none'))
                ChoicePill(
                  option.label,
                  selected: values.contains(option.id),
                  onTap: () =>
                      onChanged(toggleAnswer(values, option.id, alone)),
                ),
          ],
        ),
      ),
      ?notice,
    ],
  );
}

class _WheelPage extends StatefulWidget {
  const _WheelPage({
    required this.title,
    required this.note,
    required this.label,
    required this.unit,
    required this.first,
    required this.last,
    required this.value,
    required this.prompt,
    required this.typeIn,
    required this.onSave,
  });
  final String title;
  final String? note;
  final String label;
  final String? unit;
  final int first;
  final int last;
  final int? value;
  final String? prompt;

  /// The year it is now, when a year of birth is asked and can be typed.
  final int? typeIn;
  final Future<void> Function(int) onSave;

  @override
  State<_WheelPage> createState() => _WheelPageState();
}

class _WheelPageState extends State<_WheelPage> {
  late int? _value = widget.value?.clamp(widget.first, widget.last);

  @override
  Widget build(BuildContext context) => SubScreen(
    title: widget.title,
    note: widget.note,
    wraps: true,
    bottom: PillButton(
      'Save',
      look: ButtonLook.dark,
      onTap: switch (_value) {
        null => null,
        final value => () async {
          await widget.onSave(value);
          if (context.mounted) Navigator.of(context).pop();
        },
      },
    ),
    children: [
      DesignCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: Space.s12,
          children: [
            NumberWheel(
              first: widget.first,
              last: widget.last,
              value: _value,
              unit: widget.unit,
              label: widget.label,
              prompt: widget.prompt,
              onChanged: (value) => setState(() => _value = value),
              onPrompt: () => setState(() => _value = null),
            ),
            if (widget.typeIn case final year?)
              TypeYearButton(
                year: year,
                saved: widget.value,
                onYear: (born) => setState(() => _value = born),
              ),
          ],
        ),
      ),
    ],
  );
}

/// A line of text that may also be emptied.
class _TextDialog extends StatefulWidget {
  const _TextDialog({
    required this.title,
    required this.initial,
    required this.decimals,
    required this.error,
  });
  final String title;
  final String initial;
  final bool decimals;
  final String? Function(String)? error;

  @override
  State<_TextDialog> createState() => _TextDialogState();
}

class _TextDialogState extends State<_TextDialog> {
  late final _text = TextEditingController(text: widget.initial);
  String? _error;

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _done() {
    final text = _text.text.trim();
    final error = widget.error?.call(text);
    error == null
        ? Navigator.pop(context, text)
        : setState(() => _error = error);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(widget.title),
    scrollable: true,
    content: TextField(
      controller: _text,
      autofocus: true,
      onSubmitted: (_) => _done(),
      textCapitalization: widget.decimals
          ? TextCapitalization.none
          : TextCapitalization.words,
      keyboardType: widget.decimals
          ? const TextInputType.numberWithOptions(decimal: true)
          : null,
      inputFormatters: [
        if (widget.decimals)
          FilteringTextInputFormatter.allow(RegExp(r'^\d*[.,]?\d*')),
      ],
      decoration: InputDecoration(errorText: _error, errorMaxLines: 6),
    ),
    actions: [
      TextButton(
        onPressed: () => Navigator.pop(context),
        child: const Text('Cancel'),
      ),
      TextButton(onPressed: _done, child: const Text('Save')),
    ],
  );
}
