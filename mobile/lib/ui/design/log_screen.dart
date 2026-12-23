// The Log screen. It edits a day with the app's own rules for a log
// (domain/log_draft.dart) and hands the result to its owner.
import 'dart:async';

import 'package:collection/collection.dart';
import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/content/tracker_catalog.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/engine/day_safety.dart';
import '../../domain/engine/safety.dart';
import '../../domain/health_profile.dart';
import '../../domain/js_text.dart';
import '../../domain/limits.dart';
import '../../domain/log_draft.dart';
import '../../domain/taxonomy.dart';
import 'buttons.dart';
import 'card.dart';
import 'chip_flow.dart';
import '../components/dialogs.dart';
import 'glyphs.dart';
import 'haptics.dart';
import 'motion.dart';
import 'petal.dart';
import 'sheet_route.dart';
import 'safety_check.dart';
import 'strength_slider.dart';
import 'summary_model.dart' show flowLevels;
import 'tokens.dart';

const _firstSymptoms = [
  'Cramps',
  'Headache',
  'Fatigue',
  'Bloating',
  'Tender breasts',
  'Cravings',
  'Acne',
  'Nausea',
];
const _lowMoods = {
  'Sad',
  'Anxious',
  'Irritable',
  'Mood swings',
  'Low energy',
  'Stressed',
  'Apathetic',
  'Restless',
};
const _firstMoods = ['Happy', 'Calm', 'Sad', 'Irritable', 'Anxious'];

/// The words Log uses for a stored [id], or the id itself if it is unknown.
String? _labelOf(List<TaxonomyOption> options, String? id) =>
    options.firstWhereOrNull((option) => option.id == id)?.label ?? id;

const _opkResults = [
  TaxonomyOption(id: 'positive', label: 'Positive'),
  TaxonomyOption(id: 'negative', label: 'Negative'),
];
const _providers = {
  'apple-health': 'Apple Health',
  'health-connect': 'Health Connect',
};

const _severities = {
  Strength.mild: 'mild',
  Strength.medium: 'moderate',
  Strength.strong: 'severe',
};

/// The strength of a symptom in [log]. One logged without a severity is
/// [Strength.unrated], never a guess.
Strength strengthOf(DailyLog log, String symptom) {
  if (!(log.symptoms?.contains(symptom) ?? false)) return Strength.off;
  final severity = (log.symptomRatings?[symptom] as Map?)?['severity'];
  return switch (severity) {
    'mild' => Strength.mild,
    'moderate' => Strength.medium,
    'severe' => Strength.strong,
    _ => Strength.unrated,
  };
}

/// [log] with [symptom] set to [strength]. Off removes it with its ratings.
DailyLog withStrength(DailyLog log, String symptom, Strength strength) {
  final logged = log.symptoms?.contains(symptom) ?? false;
  if (strength == Strength.off) {
    return logged ? toggleSymptom(log, symptom) : log;
  }
  final next = logged ? log : toggleSymptom(log, symptom);
  final severity = _severities[strength];
  if (severity == null || strengthOf(next, symptom) == strength) return next;
  return rateSymptom(next, symptom, 'severity', severity);
}

class LogScreen extends StatefulWidget {
  const LogScreen({
    super.key,
    required this.log,
    required this.today,
    required this.onSave,
    required this.onClose,
    this.cycleDay,
    this.profile,
    this.history = const [],
    this.openSafety = false,
    this.safetyShown = false,
    this.onSafetyShown,
    this.customization,
  });
  final DailyLog log;
  final ISODate today;

  /// Shown after the date when it is known.
  final int? cycleDay;
  final Future<void> Function(DailyLog log) onSave;
  final VoidCallback onClose;

  /// Decides, with [history], which safety questions show.
  final HealthProfile? profile;

  /// Every stored day. A positive test counts for the days after it too.
  final List<DailyLog> history;

  /// Starts with the safety questions open.
  final bool openSafety;

  /// The questions already opened by themselves for this day, or were closed.
  /// They then open only by a tap. The owner keeps this for each day.
  final bool safetyShown;
  final VoidCallback? onSafetyShown;

  /// The user's order and hidden trackers. Null is the usual order.
  final TrackerCustomization? customization;

  @override
  State<LogScreen> createState() => _LogScreenState();
}

enum _SaveState { ready, saving, saved, refused, failed }

class _LogScreenState extends State<LogScreen> {
  late DailyLog _draft = normalizeDailyLog(widget.log);

  /// The day as it is stored. Its numbers are never refused.
  late DailyLog _stored = _draft;

  /// Saving was refused, so mistakes in numbers show as they are typed.
  bool _checked = false;
  _SaveState _state = _SaveState.ready;
  String _query = '';
  bool _allSymptoms = false;
  bool _allMoods = false;

  /// The symptom touched last. The slider under the symptoms is for it.
  String? _rated;

  /// Open from the start when the day already has such an answer.
  late bool _showImpact =
      _draft.symptomRatings?.values.any(
        (rating) => rating is Map && rating['impairment'] != null,
      ) ??
      false;

  final _scroll = ScrollController();
  late bool _safetyShown = widget.safetyShown;
  bool _safetyOpen = false;

  /// Where to go back to when the questions close: how low their card ended
  /// on the screen, and how high it was, before they opened by themselves.
  final _safetyKey = GlobalKey();
  ({double bottom, double height})? _before;
  bool _safetyLocked = false;
  Timer? _unlock;

  @override
  void initState() {
    super.initState();
    _safetyOpen = widget.openSafety || _opensItself(_draft);
    if (_opensItself(_draft)) _markShown();
    // Warnings and open questions are never cut off by the lower height.
    if (_safetyOpen || _triage(_draft).urgency != SafetyUrgency.none) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) SheetRoute.raise(context);
      });
    }
  }

  bool _opensItself(DailyLog log) =>
      !_safetyShown && opensSafetyCheck(log, _pregnancyStatus(log));

  void _markShown() {
    if (_safetyShown) return;
    _safetyShown = true;
    widget.onSafetyShown?.call();
  }

  @override
  void dispose() {
    _unlock?.cancel();
    _scroll.dispose();
    super.dispose();
  }

  String _pregnancyStatus(DailyLog log) => pregnancyStatusOn(
    log.date,
    widget.profile,
    withDraft(widget.history, log),
  );

  SafetyTriageResult _triage(DailyLog log) =>
      safetyOn(log.date, widget.profile, widget.history, draft: log);

  void _edit(DailyLog next) {
    final opens = !_safetyOpen && _opensItself(next);
    final result = _triage(next);
    final newResult =
        result.urgency != SafetyUrgency.none &&
        !setEquals(_reasonIds(result), _reasonIds(_triage(_draft)));
    if (opens) {
      final box = _safetyBox;
      _before = (bottom: _bottomOf(box), height: box.size.height);
      _markShown();
    }
    setState(() {
      _draft = next;
      _state = _SaveState.ready;
      if (opens) _safetyOpen = true;
    });
    if (opens || newResult) _showTop();
  }

  RenderBox get _safetyBox =>
      _safetyKey.currentContext!.findRenderObject()! as RenderBox;

  static double _bottomOf(RenderBox box) =>
      box.localToGlobal(Offset(0, box.size.height)).dy;

  void _openSafety(bool open) {
    setState(() => _safetyOpen = open);
    if (open) return;
    _markShown();
    final before = _before;
    _before = null;
    if (before == null) return;
    // Everything under the card goes back to where it was on the screen.
    final top = _safetyBox.localToGlobal(Offset.zero).dy;
    _scroll.jumpTo(_scroll.offset + top + before.height - before.bottom);
  }

  static Set<String> _reasonIds(SafetyTriageResult result) => {
    for (final reason in result.reasons) reason.id,
  };

  /// Brings a result or the questions into view at once, without motion.
  void _showTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
    SheetRoute.raise(context);
    _unlock?.cancel();
    setState(() => _safetyLocked = true);
    _unlock = Timer(const Duration(milliseconds: 600), () {
      setState(() => _safetyLocked = false);
    });
  }

  bool get _unsaved =>
      !const DeepCollectionEquality().equals(_draft.json, _stored.json);

  Future<void> _leave() async {
    if (_unsaved &&
        !await confirmDialog(
          context,
          title: 'Close without saving?',
          message: 'What you changed on this day has not been saved.',
          confirm: 'Close without saving',
          danger: true,
        )) {
      return;
    }
    if (mounted) widget.onClose();
  }

  /// Nothing on such a day should feel like more than a light tick.
  bool _hard(DailyLog log) =>
      log.flow == 'heavy' ||
      log.flow == 'clots' ||
      (log.moods?.any(_lowMoods.contains) ?? false) ||
      _triage(log).urgency != SafetyUrgency.none ||
      tickedSafetyAnswers(log).isNotEmpty;

  Future<void> _save() async {
    if (_state == _SaveState.saving) return;
    if (newNumberErrors(_stored, _draft).isNotEmpty) {
      Haptics.error(context);
      setState(() {
        _checked = true;
        _state = _SaveState.refused;
      });
      return _showTop();
    }
    final saving = _draft;
    setState(() => _state = _SaveState.saving);
    try {
      await widget.onSave(saving);
      _stored = saving;
      _checked = false;
      // It settles. Whatever was logged, it is not a success.
      if (!mounted) return Haptics.tick();
      _hard(saving) ? Haptics.tick(context) : Haptics.soft(context);
      // An edit made while saving still has to be saved.
      if (_state == _SaveState.saving) {
        setState(() => _state = _SaveState.saved);
      }
    } on Object {
      if (!mounted) return Haptics.error();
      Haptics.error(context);
      setState(() => _state = _SaveState.failed);
      _showTop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final custom = widget.customization ?? normalizeTrackerCustomization(null);
    final ids = [
      for (final id in custom.order)
        if (!custom.hidden.contains(id)) id,
    ];
    final searching = _query.trim().isNotEmpty;
    final result = _triage(_draft);
    return PopScope(
      canPop: !_unsaved,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) _leave();
      },
      child: Scaffold(
        body: DesignPage(
          header: SheetHandle(
            onClose: _leave,
            asks: _unsaved,
            child: _header(),
          ),
          headerTop: Space.s16 - SheetHandle.barHeight(context),
          scroll: _scroll,
          children: [
            // An answer without a rule still gets a reply, so that silence
            // never reads as "fine".
            if (result.urgency != SafetyUrgency.none ||
                tickedSafetyAnswers(_draft).isNotEmpty)
              SafetyNotice(result),
            if (_state == _SaveState.failed)
              Semantics(
                liveRegion: true,
                child: const NoticeCard(
                  title: 'Not saved',
                  text: 'This check-in could not be saved. Please try again.',
                  glyph: Glyphs.warning,
                ),
              ),
            if (_state == _SaveState.refused)
              Semantics(
                liveRegion: true,
                child: NoticeCard(
                  title: 'Not saved yet',
                  text: newNumberErrors(_stored, _draft).values.join(' '),
                  glyph: Glyphs.warning,
                ),
              ),
            Quiet(
              child: SafetyCheck(
                key: _safetyKey,
                log: _draft,
                pregnancyStatus: _pregnancyStatus(_draft),
                open: _safetyOpen,
                locked: _safetyLocked,
                onOpen: _openSafety,
                onAnswer: (id) => _edit(toggleSafetyAnswer(_draft, id)),
              ),
            ),
            for (final id in ids.take(3)) ?_section(id, ''),
            const SectionTitle('More to log'),
            TextField(
              autocorrect: false,
              enableSuggestions: false,
              textInputAction: TextInputAction.search,
              onChanged: (value) => setState(() => _query = value),
              decoration: InputDecoration(
                hintText: 'Search symptoms, tests, activity…',
                fillColor: Palette.of(context).card,
                prefixIcon: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: Space.s12),
                  child: Align(
                    widthFactor: 1,
                    child: GlyphIcon(Glyphs.search, size: 20),
                  ),
                ),
                prefixIconConstraints: const BoxConstraints(minHeight: 48),
              ),
            ),
            // A search also finds what is in the cards at the top.
            for (final id in searching ? ids : ids.skip(3))
              ?_section(id, _query),
            _coverage(),
          ],
        ),
      ),
    );
  }

  /// What to say under a number field: a mistake, or a note about a saved value
  /// that is out of range. That one can stay.
  ({String? error, String? note}) _numberHelp(String field) {
    final value = _draft.json[field] as num?;
    if (value == _stored.json[field]) {
      final old = limitError(field, value);
      return (error: null, note: old == null ? null : 'Please check. $old');
    }
    return (error: _checked ? limitError(field, value) : null, note: null);
  }

  Widget _header() {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final day = dateOf(widget.log.date);
    final title = switch (daysBetween(widget.today, widget.log.date)) {
      0 => 'Today',
      -1 => 'Yesterday',
      1 => 'Tomorrow',
      _ => DateFormat.EEEE(locale).format(day),
    };
    final large = TypeScale.isLarge(context);
    final titles = Column(
      children: [
        Semantics(
          header: true,
          child: Text(
            title,
            textAlign: TextAlign.center,
            style: TypeScale.heading,
          ),
        ),
        Text(
          [
            DateFormat.MMMMd(locale).format(day),
            if (widget.cycleDay case final day?) 'day $day',
          ].join(', '),
          textAlign: TextAlign.center,
          style: TypeScale.small.copyWith(color: p.soft),
        ),
      ],
    );
    final bar = Row(
      children: [
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 76),
          child: Align(
            alignment: Alignment.centerLeft,
            widthFactor: 1,
            child: RoundButton(
              glyph: Glyphs.close,
              label: 'Close',
              iconSize: 18,
              color: p.card,
              onTap: _leave,
            ),
          ),
        ),
        Expanded(child: large ? const SizedBox() : titles),
        ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 76),
          child: PillButton(
            _state == _SaveState.saved ? 'Saved' : 'Save',
            small: true,
            onTap: _save,
          ),
        ),
      ],
    );
    // Large text needs the whole width for the date.
    return large ? Column(children: [bar, titles]) : bar;
  }

  /// One tracker, or null when the search does not match it.
  Widget? _section(String id, String query) => switch (id) {
    'flow' => _flow(query),
    'symptoms' => _body(query),
    'mood' => _moods(query),
    'discharge' => _options(
      query,
      title: 'Discharge',
      search: 'Discharge',
      glyph: Glyphs.discharge,
      options: discharges,
      selected: (id) => _draft.discharge == id,
      onTap: (id) => toggleValue(_draft, 'discharge', id),
    ),
    'intimacy' => _options(
      query,
      title: 'Sex & drive',
      search: 'Sex and sex drive intimacy',
      text:
          'Choose every item that applies. These entries stay on your device.',
      glyph: Glyphs.intimacy,
      options: sexOptions,
      selected: (id) => _draft.intimacyEvents?.contains(id) ?? false,
      onTap: (id) => toggleIntimacy(_draft, id),
    ),
    'fertility' => _fertility(query),
    'digestion' => _structured(
      query,
      field: 'digestion',
      title: 'Digestion',
      text: 'Appetite, nausea, bloating, and stool changes',
      search: 'Digestion appetite stool',
      glyph: Glyphs.indigestion,
      options: digestionEvents,
    ),
    'movement' => _structured(
      query,
      field: 'activities',
      title: 'Movement',
      text: 'Choose every activity that applies',
      search: 'Movement activity exercise',
      glyph: Glyphs.activity,
      options: activityEvents,
    ),
    'wellbeing' => _structured(
      query,
      field: 'lifestyle',
      title: 'Daily context',
      text: 'Context for your own patterns—not a medical conclusion',
      search: 'Daily context lifestyle',
      glyph: Glyphs.lifestyle,
      options: lifestyleEvents,
    ),
    'measurements' => _measurements(query),
    'notes' => _notes(query),
    _ => _events(id, query),
  };

  /// Simple choices in place of petals, after a pregnancy has ended.
  bool get _plain => Palette.of(context).plain;

  Widget? _flow(String query) {
    final options = matchingOptions(
      query,
      'Period flow',
      flows,
      (option) => option.label,
    );
    if (options.isEmpty) return null;
    final flow = _draft.flow;
    return DesignCard(
      title: 'Flow',
      glyph: Glyphs.flow,
      tone: Tone.period,
      trailing:
          _imported('flow') ?? (flow == null ? null : 'Tap again to clear'),
      child: _plain
          ? _Choices([
              for (final option in options)
                ChoicePill(
                  option.label,
                  selected: flow == option.id,
                  hint: flow == option.id ? 'Tap again to clear' : null,
                  onTap: () => _edit(toggleValue(_draft, 'flow', option.id)),
                ),
            ])
          : ChoiceGrid(
              columns: flows.length,
              minWidth: 60,
              children: [
                for (final option in options)
                  AmountPetal(
                    label: option.label,
                    // Clots is a kind of flow and says nothing about the amount.
                    level: option.id == 'clots' ? 0 : flowLevels[option.id]!,
                    glyph: option.id == 'clots' ? Glyphs.clots : null,
                    selected: flow == option.id,
                    onTap: () {
                      Haptics.chip(context, on: flow != option.id);
                      _edit(toggleValue(_draft, 'flow', option.id));
                    },
                  ),
              ],
            ),
    );
  }

  Widget? _body(String query) {
    final searching = query.trim().isNotEmpty;
    final logged = _draft.symptoms ?? const <String>[];
    // Everything logged is always in view, also names from older versions.
    final all = <String>{..._firstSymptoms, ...symptoms, ...logged}.toList();
    final names = searching
        ? matchingOptions(
            query,
            'Symptoms severity routine impact',
            all,
            (name) => name,
          )
        : [
            for (final name in all)
              if (_allSymptoms ||
                  _firstSymptoms.contains(name) ||
                  logged.contains(name))
                name,
          ];
    if (names.isEmpty) return null;
    final shownLogged = names.where(logged.contains).toList();
    return DesignCard(
      title: 'Body',
      glyph: Glyphs.cramps,
      tone: Tone.body,
      trailing: _plain ? null : 'Tap again for stronger',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s12,
        children: [
          if (_plain) ...[
            _Choices([
              for (final name in names)
                ChoicePill(
                  key: ValueKey(name),
                  name,
                  selected: logged.contains(name),
                  onTap: () => _edit(toggleSymptom(_draft, name)),
                ),
            ]),
            if (shownLogged.isNotEmpty) _strengths(shownLogged),
          ] else
            ChoiceGrid(
              columns: 4,
              minWidth: 64,
              children: [
                for (final name in names)
                  StrengthPetal(
                    key: ValueKey(name),
                    label: name,
                    glyph: Glyphs.symptoms[name] ?? Glyphs.info,
                    strength: strengthOf(_draft, name),
                    onChanged: (strength) {
                      _rated = strength == Strength.off ? null : name;
                      _edit(withStrength(_draft, name, strength));
                    },
                  ),
              ],
            ),
          if (!_plain) _strengthSlider(names),
          Wrap(
            alignment: WrapAlignment.center,
            spacing: Space.s8,
            runSpacing: Space.s4,
            children: [
              if (!searching)
                _more(
                  _allSymptoms ? 'Fewer symptoms' : 'All symptoms',
                  () => setState(() => _allSymptoms = !_allSymptoms),
                ),
              if (shownLogged.isNotEmpty)
                _more(
                  _showImpact ? 'Hide effect' : 'Routine effect',
                  () => setState(() => _showImpact = !_showImpact),
                ),
            ],
          ),
          if (_showImpact && shownLogged.isNotEmpty) _impact(shownLogged),
        ],
      ),
    );
  }

  /// For the symptom that was touched last.
  Widget _strengthSlider(List<String> names) {
    final name = _rated;
    final shown =
        name != null &&
        names.contains(name) &&
        strengthOf(_draft, name) != Strength.off;
    return Closing(
      open: shown,
      child: name == null
          ? const SizedBox(width: double.infinity)
          : StrengthSlider(
              name: name,
              strength: strengthOf(_draft, name),
              onChanged: (strength) =>
                  _edit(withStrength(_draft, name, strength)),
            ),
    );
  }

  /// The strength of each logged symptom, in words.
  Widget _strengths(List<String> names) => _details(
    'How strong',
    names,
    (name) => [
      for (final MapEntry(key: strength, value: severity)
          in _severities.entries)
        ChoicePill(
          strength.word,
          selected: strengthOf(_draft, name) == strength,
          hint: strengthOf(_draft, name) == strength
              ? 'Tap again to clear'
              : null,
          onTap: () => _edit(rateSymptom(_draft, name, 'severity', severity)),
        ),
    ],
  );

  Widget _impact(List<String> names) => _details(
    'Effect on your routine',
    names,
    (name) => [
      for (final option in symptomImpairments)
        ChoicePill(
          option.label,
          selected:
              (_draft.symptomRatings?[name] as Map?)?['impairment'] ==
              option.id,
          onTap: () =>
              _edit(rateSymptom(_draft, name, 'impairment', option.id)),
        ),
    ],
  );

  Widget _details(
    String title,
    List<String> names,
    List<Widget> Function(String name) choices,
  ) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: Space.s8,
    children: [
      _Subtitle(title, note: 'Optional detail'),
      for (final name in names)
        Semantics(
          container: true,
          explicitChildNodes: true,
          label: '$name: ${title.toLowerCase()}',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: Space.s8,
            children: [
              ExcludeSemantics(child: Text(name, style: TypeScale.label)),
              _Choices(choices(name)),
            ],
          ),
        ),
    ],
  );

  Widget? _moods(String query) {
    final searching = query.trim().isNotEmpty;
    final logged = _draft.moods ?? const <String>[];
    final all = <String>{..._firstMoods, ...moods, ...logged}.toList();
    final names = searching
        ? matchingOptions(query, 'Mood', all, (name) => name)
        : [
            for (final name in all)
              if (_allMoods ||
                  _firstMoods.contains(name) ||
                  logged.contains(name))
                name,
          ];
    if (names.isEmpty) return null;
    return DesignCard(
      title: 'Mood',
      glyph: Glyphs.good,
      tone: Tone.mood,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s12,
        children: [
          if (_plain)
            _Choices([
              for (final name in names)
                ChoicePill(
                  key: ValueKey(name),
                  name,
                  selected: logged.contains(name),
                  onTap: () => _edit(
                    _draft.copyWith({'moods': toggled(_draft.moods, name)}),
                  ),
                ),
            ])
          else
            ChoiceGrid(
              columns: 5,
              children: [
                for (final name in names)
                  FaceChoice(
                    key: ValueKey(name),
                    label: name,
                    glyph: Glyphs.moods[name] ?? Glyphs.good,
                    selected: logged.contains(name),
                    onTap: () {
                      Haptics.chip(context, on: !logged.contains(name));
                      _edit(
                        _draft.copyWith({'moods': toggled(_draft.moods, name)}),
                      );
                    },
                  ),
              ],
            ),
          if (!searching)
            Center(
              child: _more(
                _allMoods ? 'Fewer moods' : 'All moods',
                () => setState(() => _allMoods = !_allMoods),
              ),
            ),
        ],
      ),
    );
  }

  Widget _more(String label, VoidCallback onTap) =>
      PillButton(label, small: true, look: ButtonLook.plain, onTap: onTap);

  Widget _group({
    required String title,
    required Glyph glyph,
    required Widget child,
    String? text,
    Tone? tone,
  }) => DesignCard(
    title: title,
    glyph: glyph,
    tone: tone,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s12,
      children: [
        if (text != null)
          Text(
            text,
            style: TypeScale.small.copyWith(color: Palette.of(context).soft),
          ),
        child,
      ],
    ),
  );

  Widget? _options(
    String query, {
    required String title,
    required String search,
    required Glyph glyph,
    required List<TaxonomyOption> options,
    required bool Function(String id) selected,
    required DailyLog Function(String id) onTap,
    String? text,
  }) {
    final shown = matchingOptions(
      query,
      search,
      options,
      (option) => option.label,
    );
    if (shown.isEmpty) return null;
    return _group(
      title: title,
      text: text,
      glyph: glyph,
      child: _Choices([
        for (final option in shown)
          ChoicePill(
            option.label,
            selected: selected(option.id),
            onTap: () => _edit(onTap(option.id)),
          ),
      ]),
    );
  }

  Widget? _structured(
    String query, {
    required String field,
    required String title,
    required String text,
    required String search,
    required Glyph glyph,
    required List<TaxonomyOption> options,
  }) {
    final chosen = structuredSelection(_draft, field, options);
    return _options(
      query,
      title: title,
      text: text,
      search: search,
      glyph: glyph,
      options: options,
      selected: chosen.contains,
      onTap: (id) => toggleStructured(_draft, field, options, id),
    );
  }

  Widget? _events(String id, String query) {
    final group = trackerGroups.where((group) => group.id == id).firstOrNull;
    if (group == null) return null;
    return _options(
      query,
      title: group.label,
      text: group.description,
      search: '${group.label} ${group.description}',
      glyph: switch (id) {
        'sleep' => Glyphs.sleep,
        'contraception' => Glyphs.contraception,
        _ => Glyphs.care,
      },
      options: [
        for (final item in group.items) TaxonomyOption(id: item, label: item),
      ],
      selected: (item) => _draft.events?.contains(item) ?? false,
      onTap: (item) =>
          _draft.copyWith({'events': toggled(_draft.events, item)}),
    );
  }

  Widget? _fertility(String query) {
    final tests = matchingOptions(
      query,
      'Pregnancy test fertility',
      pregnancyTestResults,
      (option) => option.label,
    );
    final bbt = _draft.bbt;
    final parts = [
      if (sectionMatches(query, const [
        'fertility',
        'basal body temperature bbt',
      ]))
        _NumberField(
          key: const ValueKey('bbt'),
          label: 'BBT (°C)',
          note: _imported('bbt'),
          initial: bbt == null ? '' : (bbt / 100).toStringAsFixed(2),
          hint: '36.50',
          decimals: true,
          help: _numberHelp('bbt'),
          onChanged: (value) => _edit(
            setValue(
              _draft,
              'bbt',
              value == null ? null : (value * 100).round(),
            ),
          ),
        ),
      if (sectionMatches(query, const ['fertility', 'ovulation test opk']))
        _single('Ovulation test', 'opk', _opkResults),
      if (tests.isNotEmpty) _single('Pregnancy test', 'pregnancyTest', tests),
    ];
    if (parts.isEmpty) return null;
    return _group(
      title: 'Fertility',
      glyph: Glyphs.fertile,
      tone: Tone.fertile,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Space.s16,
        children: parts,
      ),
    );
  }

  Widget _single(String title, String field, List<TaxonomyOption> options) =>
      Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: Space.s8,
        children: [
          _Subtitle(title, note: _imported(field)),
          _Choices([
            for (final option in options)
              ChoicePill(
                option.label,
                selected: _draft.json[field] == option.id,
                onTap: () => _edit(toggleValue(_draft, field, option.id)),
              ),
          ]),
        ],
      );

  Widget? _measurements(String query) {
    if (!sectionMatches(query, const [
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
      key: ValueKey(name),
      label: label,
      note: _imported(name),
      initial: value == null ? '' : jsNumberText(value),
      decimals: decimals,
      help: _numberHelp(name),
      onChanged: (value) => _edit(setValue(_draft, name, value)),
    );
    final fields = [
      field('Weight (kg)', 'weightKg', _draft.weightKg, decimals: true),
      field('Water (ml)', 'waterMl', _draft.waterMl),
      field('Sleep (minutes)', 'sleepMinutes', _draft.sleepMinutes),
      field('Steps', 'steps', _draft.steps),
    ];
    return _group(
      title: 'Daily measurements',
      glyph: Glyphs.weight,
      child: LayoutBuilder(
        builder: (context, constraints) => Wrap(
          spacing: Space.s12,
          runSpacing: Space.s12,
          children: [
            for (final field in fields)
              SizedBox(
                width: TypeScale.isLarge(context)
                    ? constraints.maxWidth
                    : (constraints.maxWidth - Space.s12) / 2,
                child: field,
              ),
          ],
        ),
      ),
    );
  }

  Widget? _notes(String query) =>
      !sectionMatches(query, const ['notes', 'journal free-form context'])
      ? null
      : _group(
          title: 'Notes',
          glyph: Glyphs.edit,
          child: Semantics(
            label: 'Notes',
            child: TextFormField(
              key: const ValueKey('notes'),
              initialValue: _draft.notes,
              minLines: 3,
              maxLines: 8,
              textCapitalization: TextCapitalization.sentences,
              onChanged: (value) => _edit(
                _draft.copyWith({'notes': value.isEmpty ? null : value}),
              ),
            ),
          ),
        );

  Widget _coverage() {
    final complete = _draft.checkInComplete == true;
    return _group(
      title: 'Check-in coverage',
      text: 'Mark this after you have reviewed today—even if nothing needs logging.',
      glyph: Glyphs.check,
      child: _Choices([
        ChoicePill(
          complete ? 'Complete' : 'Mark complete',
          selected: complete,
          onTap: () => _edit(
            _draft.copyWith({'checkInComplete': complete ? null : true}),
          ),
        ),
      ]),
    );
  }

  /// Says that a value came from a health import, before it is edited away.
  String? _imported(String field) {
    final provider = (_draft.healthImports?[field] as Map?)?['provider'];
    return provider == null
        ? null
        : 'Imported · ${_providers[provider] ?? provider}';
  }
}

class _Choices extends StatelessWidget {
  const _Choices(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ChipFlow(children: children);
}

class _Subtitle extends StatelessWidget {
  const _Subtitle(this.text, {this.note});
  final String text;
  final String? note;
  @override
  Widget build(BuildContext context) => Wrap(
    spacing: Space.s8,
    crossAxisAlignment: WrapCrossAlignment.center,
    children: [
      Text(text, style: TypeScale.smallStrong),
      if (note != null)
        Text(
          note!,
          style: TypeScale.caption.copyWith(color: Palette.of(context).soft),
        ),
    ],
  );
}

class _NumberField extends StatelessWidget {
  const _NumberField({
    super.key,
    required this.label,
    required this.initial,
    required this.onChanged,
    required this.help,
    this.note,
    this.hint,
    this.decimals = false,
  });
  final String label;
  final String initial;
  final ValueChanged<num?> onChanged;

  /// Shown under the field: a mistake in red, or a note.
  final ({String? error, String? note}) help;
  final String? note;
  final String? hint;
  final bool decimals;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Space.s8,
      children: [
        _Subtitle(label, note: note),
        TextFormField(
          initialValue: initial,
          keyboardType: TextInputType.numberWithOptions(decimal: decimals),
          inputFormatters: [
            FilteringTextInputFormatter.allow(
              RegExp(decimals ? r'^\d*[.,]?\d*' : r'\d'),
            ),
            LengthLimitingTextInputFormatter(8),
          ],
          // Some keyboards only offer a comma.
          onChanged: (text) =>
              onChanged(num.tryParse(text.replaceAll(',', '.'))),
          decoration: InputDecoration(
            hintText: hint,
            errorText: help.error,
            errorMaxLines: 4,
            helperText: help.note,
            helperMaxLines: 4,
          ),
        ),
      ],
    ),
  );
}

/// A day on a phone that shows someone else's data.
class ReadOnlyLogScreen extends StatelessWidget {
  const ReadOnlyLogScreen({
    super.key,
    required this.log,
    required this.label,
    required this.onClose,
  });
  final DailyLog log;

  /// Whose data it is, such as "Sam’s".
  final String label;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    final locale = Localizations.localeOf(context).toString();
    final bbt = log.bbt;
    final rows = [
      ('Flow', _labelOf(flows, log.flow)),
      ('Symptoms', log.symptoms?.join(', ')),
      ('Mood', log.moods?.join(', ')),
      ('Discharge', _labelOf(discharges, log.discharge)),
      (
        'Temperature',
        bbt == null ? null : '${(bbt / 100).toStringAsFixed(2)}°C',
      ),
      ('Ovulation test', _labelOf(_opkResults, log.opk)),
      ('Pregnancy test', _labelOf(pregnancyTestResults, log.pregnancyTest)),
      ('Notes', log.notes),
    ].where((row) => row.$2?.isNotEmpty ?? false);
    return Scaffold(
      body: DesignPage(
        header: Align(
          alignment: Alignment.centerLeft,
          child: RoundButton(
            glyph: Glyphs.close,
            label: 'Close',
            iconSize: 18,
            color: p.card,
            onTap: onClose,
          ),
        ),
        children: [
          DesignCard(
            title: formatLong(log.date, locale),
            child: Text(
              'You’re viewing $label data on this device — read-only. Logging happens on their device. '
              'Partner sharing is not available in this version, so new entries will not appear here.',
            ),
          ),
          DesignCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: Space.s12,
              children: [
                if (rows.isEmpty) const Text('Nothing logged for this day.'),
                for (final (name, value) in rows)
                  MergeSemantics(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TypeScale.small.copyWith(color: p.soft),
                        ),
                        Text(value!, style: TypeScale.heading),
                      ],
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
