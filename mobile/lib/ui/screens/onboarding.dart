import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/health_import.dart';
import '../../app/providers.dart';
import '../../data/assistant_client.dart';
import '../../data/health_store.dart';
import '../../domain/assistant_models.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/js_text.dart';
import '../../domain/setting_keys.dart';
import '../../services/secure_vault.dart';
import '../components/basics.dart';
import '../components/icons.dart';
import '../theme.dart';
import 'onboarding_model.dart';
import 'settings.dart' show privacyPolicyUri;
import 'today_hero.dart' show paintDashedOval;

/// Saves the finished questionnaire. The onboarded flag goes last, so an
/// interrupted save starts setup again instead of opening a half-filled app.
Future<void> saveOnboarding(
  HealthStore store,
  SecureVault vault,
  ObDraft draft,
  DateTime now,
) async {
  final decidedAt = jsIsoString(now);
  await store.putHealthProfile(draft.profile(year: now.year, now: decidedAt));
  final settings = {
    SK.goal: draft.goal!,
    SK.birthYear: draft.birthYear,
    SK.cycleLength: draft.typicalCycleLength,
    SK.aiProvider: draft.provider,
    SK.aiModel: draft.model.trim().isNotEmpty
        ? draft.model.trim()
        : draft.provider == 'anthropic'
        ? defaultAnthropicModel
        : defaultOpenAiModel,
    SK.aiBaseUrl: '',
    // Older pregnancy views read this instead of the profile.
    SK.pregnancyLMP: ?draft.pregnancyDating?.gestationalStart,
  };
  for (final MapEntry(:key, :value) in settings.entries) {
    await store.setSetting(key, value);
  }
  for (final date in draft.startsToLog) {
    final log = await store.dailyLog(date) ?? DailyLog.empty(date);
    if (log.flow == null) {
      await store.putDailyLog(log.copyWith({'flow': 'medium'}));
    }
  }
  final key = draft.apiKey.trim();
  if (key.isNotEmpty) {
    await vault.write(
      draft.provider == 'anthropic'
          ? SecureSecretKeys.anthropicApiKey
          : SecureSecretKeys.openAiApiKey,
      key,
    );
  }
  await store.setSetting(SK.onboarded, '1');
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _draft = ObDraft();
  final _scroll = ScrollController();
  ObStep _step = ObStep.welcome;
  bool _saving = false;
  String? _saveError;
  String? _numberError;
  bool _healthAvailable = false;
  bool _healthBusy = false;
  String? _healthMessage;

  late final ISODate _today = ref.read(todayProvider);
  int get _year => dateOf(_today).year;
  List<ObStep> get _steps => _draft.steps(_year);

  @override
  void initState() {
    super.initState();
    ref.read(healthDataProvider).status().then((status) {
      if (mounted) setState(() => _healthAvailable = status.available);
    });
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  void _edit(VoidCallback change) => setState(change);

  void _move(int by) {
    final steps = _steps;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _step = steps[(steps.indexOf(_step) + by).clamp(0, steps.length - 1)];
      _numberError = null;
    });
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  void _next() => _move(1);

  /// Goes on, unless a number on this page cannot be right.
  void _nextUnless(String? error) =>
      error == null ? _next() : setState(() => _numberError = error);

  Widget? get _numberProblem => _numberError == null
      ? null
      : Semantics(
          liveRegion: true,
          child: _Note.caution(title: 'Please check', text: _numberError!),
        );

  Future<void> _finish() async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await saveOnboarding(
        ref.read(storeProvider),
        ref.read(vaultProvider),
        _draft,
        ref.read(clockProvider)(),
      );
      if (mounted) ref.read(sessionProvider.notifier).finishOnboarding();
    } on Object {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _saveError = 'Could not finish setup. Please try again.';
      });
    }
  }

  Future<void> _importHealth() async {
    setState(() {
      _healthBusy = true;
      _healthMessage = null;
    });
    _draft.healthImportAttempted = true;
    String message;
    try {
      final store = ref.read(storeProvider);
      final (status, result) = await importApplePeriods(
        ref.read(healthDataProvider),
        store,
        _today,
      );
      _draft.healthAuthorization = status.authorization;
      if (result == null) {
        message = status.reason ?? 'Apple Health period import is unavailable.';
      } else if (result.samplesReceived == 0) {
        message = 'No period records were returned. Apple does not tell apps whether read access was denied or Health has no menstrual-flow history.';
      } else {
        final starts = periodStartsFromLogs(await store.dailyLogs()).reversed
            .take(3)
            .toList();
        for (var i = 0; i < 3; i++) {
          _draft.periodStarts[i] = starts.elementAtOrNull(i) ?? '';
        }
        if (starts.isNotEmpty) _draft.dateConfidence = 'known';
        final length = recentCycleLength(starts);
        if (length != null) _draft.typicalCycleLength = '$length';
        String counted(int count, String noun) =>
            '$count $noun${count == 1 ? '' : 's'}';
        message = starts.isEmpty
            ? 'Imported ${counted(result.uniqueSamples, 'menstrual-flow record')}, but none was marked as a cycle start. You can add recent start dates below.'
            : 'Imported ${counted(result.uniqueSamples, 'period record')} and found ${counted(starts.length, 'recent period start')}. You can correct the dates below.';
      }
    } on Object {
      message = 'Apple Health period import failed.';
    }
    if (!mounted) return;
    setState(() {
      _healthBusy = false;
      _healthMessage = message;
    });
  }

  @override
  Widget build(BuildContext context) {
    final page = _page();
    final numbered = [
      for (final step in _steps)
        if (step != ObStep.welcome && step != ObStep.finish) step,
    ];
    final showProgress = numbered.contains(_step);
    final number = numbered.indexOf(_step) + 1;
    return PopScope(
      canPop: _step == ObStep.welcome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _move(-1);
      },
      child: Scaffold(
        body: _Atmosphere(
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                _ShellBar(
                  onBack: showProgress ? () => _move(-1) : null,
                  onSkip: showProgress ? page.onSkip : null,
                  progress: showProgress
                      ? _Progress(
                          chapter: page.chapter,
                          number: number,
                          total: numbered.length,
                        )
                      : null,
                ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scroll,
                    padding: const EdgeInsets.fromLTRB(20, 22, 20, 28),
                    child: Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(
                          maxWidth: AppLayout.contentWidth,
                        ),
                        child: Column(
                          key: ValueKey(_step),
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: 17,
                          children: page.children,
                        ),
                      ),
                    ),
                  ),
                ),
                Container(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    10,
                    20,
                    10 + MediaQuery.paddingOf(context).bottom,
                  ),
                  decoration: const BoxDecoration(
                    color: Color(0xF0FBF7F0),
                    border: Border(top: BorderSide(color: AppColors.lineSoft)),
                    boxShadow: [
                      BoxShadow(
                        color: Color(0x0E4B2D32),
                        offset: Offset(0, -12),
                        blurRadius: 28,
                      ),
                    ],
                  ),
                  child: CtaButton(page.action, onTap: page.onAction),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  _StepPage _page() => switch (_step) {
    ObStep.welcome => _welcome(),
    ObStep.name => _name(),
    ObStep.birthYear => _birthYear(),
    ObStep.privacy => _privacy(),
    ObStep.goal => _goal(),
    ObStep.cycleContext => _cycleContext(),
    ObStep.cycleHistory => _cycleHistory(),
    ObStep.hormonalContext => _hormonalContext(),
    ObStep.pregnancyContext => _pregnancyContext(),
    ObStep.ttcContext => _ttcContext(),
    ObStep.tracking => _tracking(),
    ObStep.symptomBaseline => _symptomBaseline(),
    ObStep.conditions => _conditions(),
    ObStep.cycleSignals => _cycleSignals(),
    ObStep.wellbeing => _wellbeing(),
    ObStep.movement => _movement(),
    ObStep.biometrics => _biometrics(),
    ObStep.sleep => _sleep(),
    ObStep.summary => _summary(),
    ObStep.ai => _ai(),
    ObStep.finish => _finishPage(),
  };

  _StepPage _welcome() => _StepPage(
    action: 'Build my baseline  →',
    onAction: _next,
    children: [
      const _ArtPanel(
        height: 205,
        orbit: Size(208, 106),
        radius: BorderRadius.only(
          topLeft: Radius.circular(32),
          topRight: Radius.circular(32),
          bottomRight: Radius.circular(64),
          bottomLeft: Radius.circular(32),
        ),
        colors: [Color(0xE6FBE8E7), Color(0xE6E5F2EE)],
        glow: true,
        label: 'Built for private, local-first tracking',
        labelPill: true,
        child: Moonseed(scale: 1.16),
      ),
      const _Headline(
        eyebrow: 'Meet Selenya',
        title: 'A clearer map of your changing body.',
        body: 'Start with what you know. Selenya will adapt its questions, show when an estimate is uncertain, and keep core tracking on this device.',
      ),
      const _Principles(),
      Text(
        'Educational estimates only, not diagnosis or birth control.',
        textAlign: TextAlign.center,
        style: AppText.sans(9, color: AppColors.ink500, height: 1.45),
      ),
    ],
  );

  _StepPage _name() => _StepPage(
    chapter: 'About you',
    onSkip: _next,
    action: _draft.displayName.trim().isEmpty
        ? 'Continue'
        : 'Continue as ${_draft.firstName}',
    onAction: _next,
    children: [
      const _Question(
        eyebrow: 'Let’s make this feel like yours',
        title: 'What should Selenya call you?',
        body: 'A first name or nickname is enough. It never has to leave your device.',
      ),
      AppField(
        label: 'Name or nickname',
        child: TextFormField(
          initialValue: _draft.displayName,
          textCapitalization: TextCapitalization.words,
          autofillHints: const [AutofillHints.givenName],
          decoration: const InputDecoration(hintText: 'Optional'),
          onChanged: (value) => _edit(() => _draft.displayName = value),
        ),
      ),
    ],
  );

  _StepPage _birthYear() {
    final valid = _draft.birthYearValid(_year);
    return _StepPage(
      chapter: 'About you',
      action: 'Continue',
      onAction: valid ? _next : null,
      children: [
        _Question(
          eyebrow: _draft.displayName.trim().isEmpty
              ? 'A useful baseline'
              : 'Nice to meet you, ${_draft.firstName}',
          title: 'What year were you born?',
          body: 'Age changes which cycle ranges are considered typical. It does not decide what your body should do.',
        ),
        Container(
          constraints: const BoxConstraints(minHeight: 196),
          alignment: Alignment.center,
          decoration: _panel(
            26,
            gradient: const RadialGradient(
              center: Alignment(0.6, -0.9),
              radius: 0.8,
              colors: [Color(0x5CF6B4BD), Color(0xC2FFFDF9)],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 260,
                child: _BigNumber(
                  label: 'Birth year',
                  initial: _draft.birthYear,
                  hint: '1998',
                  size: 56,
                  maxLength: 4,
                  textAlign: TextAlign.center,
                  onChanged: (value) => _edit(() => _draft.birthYear = value),
                ),
              ),
              Semantics(
                liveRegion: true,
                child: Text(
                  valid
                      ? '${_draft.ageIn(_year)} years old'
                      : 'Age 13 or older',
                  style: AppText.sans(11, weight: 700, color: AppColors.ink500),
                ),
              ),
            ],
          ),
        ),
        const _Note(
          title: 'Why we ask',
          text: 'Cycle variability differs across adolescence, adulthood, and perimenopause.',
        ),
      ],
    );
  }

  _StepPage _privacy() => _StepPage(
    chapter: 'Privacy',
    action: 'Continue privately',
    onAction: _draft.privacyAccepted ? _next : null,
    children: [
      const _Question(
        eyebrow: 'Sensitive data deserves a clear boundary',
        title: 'Your core health history stays on this device.',
        body: 'Selenya needs permission to store the answers and logs you choose to enter. You can export or erase them from Settings.',
      ),
      _Summary([
        const (
          tag: 'Local',
          color: AppColors.teal600,
          title: 'Core tracking',
          text: 'Cycle dates, symptoms, notes, and your profile are stored in Selenya’s local database.',
        ),
        const (
          tag: 'Off',
          color: AppColors.ink500,
          title: 'Cloud account',
          text: 'No Selenya account, advertising profile, or background cloud sync is created.',
        ),
        (
          tag: 'Ask first',
          color: AppColors.purple500,
          title: _healthAvailable ? 'AI and health imports' : 'AI assistant',
          text: _healthAvailable
              ? 'They remain separate and require an explicit setup or operating-system permission later.'
              : 'It remains separate and works only after you set it up.',
        ),
      ]),
      if ((_draft.ageIn(_year) ?? 18) < 18)
        const _Note.caution(
          title: 'Age-aware setup',
          text: 'Optional AI setup is hidden for this profile. Regional or guardian requirements may also apply before distribution.',
        ),
      _Consent(
        value: _draft.privacyAccepted,
        onChanged: (value) => _edit(() => _draft.privacyAccepted = value),
      ),
      Center(
        child: Pressable(
          onTap: () => ref.read(deviceProvider).openLink(privacyPolicyUri),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
            child: Text(
              'Read the full privacy policy',
              style: AppText.sans(
                12,
                weight: 700,
                color: AppColors.rose700,
              ).copyWith(decoration: TextDecoration.underline),
            ),
          ),
        ),
      ),
    ],
  );

  _StepPage _goal() => _StepPage(
    chapter: 'Your mode',
    action: 'Shape my setup',
    onAction: _draft.goal == null ? null : _next,
    children: [
      const _Question(
        eyebrow: 'Choose your primary mode',
        title: 'What is happening in your life right now?',
        body: 'This changes the rest of setup. You can switch modes later without losing your history.',
      ),
      _Options.single(
        goalOptions,
        selected: _draft.goal,
        onTap: (id) => _edit(() => _draft.goal = id),
      ),
    ],
  );

  _StepPage _cycleContext() => _StepPage(
    chapter: 'Cycle context',
    onSkip: () {
      _draft.contraception = 'prefer-not-to-say';
      _next();
    },
    action: 'Continue',
    onAction: _draft.contraception == 'unknown' ? null : _next,
    children: [
      const _ChapterBand('Chapter 1', 'How your cycle is shaped'),
      const _Question(
        eyebrow: 'Prediction eligibility',
        title: 'Are you using contraception now?',
        body: 'Some hormonal methods suppress ovulation or create withdrawal bleeding. That changes which predictions are responsible to show.',
      ),
      _Options.single(
        contraceptionOptions,
        selected: _draft.contraception,
        onTap: (id) => _edit(() => _draft.contraception = id),
      ),
    ],
  );

  _StepPage _cycleHistory() => _StepPage(
    chapter: 'Cycle context',
    onSkip: () {
      _draft.dateConfidence = 'unknown';
      if (_draft.cycleNumbersError != null) {
        _draft
          ..typicalCycleLength = '28'
          ..typicalPeriodLength = '5';
      }
      _next();
    },
    action: 'Continue',
    onAction: () => _nextUnless(_draft.cycleNumbersError),
    children: [
      const _Question(
        eyebrow: 'Your real history beats a generic 28-day cycle',
        title: 'What do you know about your recent periods?',
        body: 'Add up to three true period starts, not spotting. Fewer dates are completely fine.',
      ),
      _Options.single(
        regularityOptions,
        selected: _draft.regularity,
        onTap: (id) => _edit(() => _draft.regularity = id),
      ),
      if (_healthAvailable) _healthCard(),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: _panel(21),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 9,
          children: [
            Text('Recent period starts', style: AppText.sans(12, weight: 700)),
            for (final (index, label) in const [
              'Most recent',
              'One before',
              'Two before',
            ].indexed)
              DateRow(
                label: label,
                value: _draft.periodStarts[index],
                last: _today,
                today: _today,
                onChanged: (date) => _edit(() {
                  _draft.periodStarts[index] = date;
                  if (date.isNotEmpty) _draft.dateConfidence = 'known';
                }),
              ),
          ],
        ),
      ),
      _FieldPair([
        _NumberCard(
          key: ValueKey('cycle-${_healthMessage ?? ''}'),
          label: 'Usual cycle',
          unit: 'days',
          initial: _draft.typicalCycleLength,
          onChanged: (value) => _draft.typicalCycleLength = value,
        ),
        _NumberCard(
          label: 'Usual bleeding',
          unit: 'days',
          initial: _draft.typicalPeriodLength,
          onChanged: (value) => _draft.typicalPeriodLength = value,
        ),
      ]),
      ?_numberProblem,
    ],
  );

  Widget _healthCard() => Container(
    padding: const EdgeInsets.all(14),
    decoration: _panel(20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        const SectionLabel('Optional shortcut', color: AppColors.teal700),
        Text(
          'Bring in period history from Apple Health',
          style: AppText.sans(13, weight: 700),
        ),
        Text(
          'Selenya requests read-only access to menstrual-flow records, keeps their source attached, and never replaces a period date you entered yourself.',
          style: AppText.sans(11, color: AppColors.ink650, height: 1.45),
        ),
        CtaButton(
          _healthBusy
              ? 'Checking Apple Health…'
              : _draft.healthImportAttempted
              ? 'Import again'
              : 'Import from Apple Health',
          tone: CtaTone.secondary,
          onTap: _healthBusy ? null : _importHealth,
        ),
        if (_healthMessage case final message?)
          Semantics(
            liveRegion: true,
            child: Text(
              message,
              style: AppText.sans(11, color: AppColors.ink650, height: 1.45),
            ),
          ),
      ],
    ),
  );

  _StepPage _hormonalContext() => _StepPage(
    chapter: 'Cycle context',
    action: 'Continue',
    onAction: _next,
    children: [
      const _Question(
        eyebrow: 'Your mode has adapted',
        title: 'What changes with this method',
        body: 'Selenya can track bleeding and medication adherence, but it will pause fertile-window estimates while this method makes them unreliable.',
      ),
      const _Note(
        icon: '◌',
        tone: AppColors.rose700,
        fill: Color(0xD1FBE8E7),
        title: 'Fertility forecast paused',
        text: 'Not a failure, this is the medically honest state for this context.',
      ),
    ],
  );

  _StepPage _pregnancyContext() {
    final assigned = _draft.datingMethod == 'clinician-edd';
    return _StepPage(
      chapter: 'Pregnancy baseline',
      onSkip: _next,
      action: 'Build pregnancy timeline',
      onAction: _draft.datingDate.isEmpty ? null : _next,
      children: [
        const _ChapterBand(
          'Pregnancy mode',
          'Start with a provisional timeline',
        ),
        const _Question(
          eyebrow: 'Dating source matters',
          title: 'Which date should anchor your timeline?',
          body: 'Selenya preserves the source instead of quietly treating every pregnancy as LMP-dated.',
        ),
        _Options.single(
          datingOptions,
          selected: _draft.datingMethod,
          onTap: (id) => _edit(() {
            _draft.datingMethod = id;
            _draft.datingDate = '';
          }),
        ),
        Container(
          padding: const EdgeInsets.all(15),
          decoration: _panel(21),
          child: DateRow(
            label: datingDateLabel(_draft.datingMethod),
            value: _draft.datingDate,
            first: assigned ? _today : null,
            last: assigned ? addDays(_today, 300) : _today,
            today: _today,
            onChanged: (date) => _edit(() {
              _draft.datingDate = date;
              _draft.dateConfidence = date.isEmpty ? 'unknown' : 'known';
            }),
          ),
        ),
        const _SubQuestion('How many babies are you expecting?'),
        _Segments(
          labels: const ['1', '2', '3+'],
          selected: _draft.numberOfBabies - 1,
          onTap: (index) => _edit(() => _draft.numberOfBabies = index + 1),
        ),
        const _Note(
          title: 'What this does not do',
          text: 'It does not confirm gestational age or replace prenatal care.',
        ),
      ],
    );
  }

  _StepPage _ttcContext() => _StepPage(
    chapter: 'Trying to conceive',
    onSkip: _next,
    action: 'Continue',
    onAction: _next,
    children: [
      const _Question(
        eyebrow: 'A more useful fertility plan',
        title: 'When did you start trying?',
        body: 'Optional. Selenya uses this only for age-aware education and clinician-conversation prompts, not to label infertility.',
      ),
      Container(
        padding: const EdgeInsets.all(15),
        decoration: _panel(21),
        child: DateRow(
          label: 'Month you started',
          value: _draft.tryingSince.isEmpty ? '' : '${_draft.tryingSince}-01',
          last: _today,
          today: _today,
          monthOnly: true,
          onChanged: (date) => _edit(
            () => _draft.tryingSince = date.isEmpty ? '' : date.substring(0, 7),
          ),
        ),
      ),
      const _Note(
        icon: '✦',
        title: 'Evidence, not certainty',
        text: 'OPKs can suggest an LH surge. A sustained temperature shift is retrospective. Neither confirms an exact ovulation day.',
      ),
    ],
  );

  _StepPage _tracking() => _StepPage(
    chapter: 'Your tracker',
    action: 'Personalize my tracker',
    onAction: _draft.trackingAreas.isEmpty ? null : _next,
    children: [
      const _ChapterBand(
        'Chapter 2',
        'Choose what deserves space',
        teal: false,
      ),
      const _Question(
        eyebrow: 'You control the tracker',
        title: 'What would you like to understand?',
        body: 'Choose as many as you want. This changes logging shortcuts and which questions appear next.',
      ),
      _AnswerChips(
        trackingAreas,
        values: _draft.trackingAreas,
        onChanged: (values) => _edit(() => _draft.trackingAreas = values),
      ),
      Container(
        padding: const EdgeInsets.symmetric(horizontal: 13, vertical: 11),
        decoration: BoxDecoration(
          color: const Color(0xADFBE8E7),
          border: Border.all(color: const Color(0x17D64B68)),
          borderRadius: BorderRadius.circular(15),
        ),
        child: Wrap(
          spacing: 10,
          runSpacing: 4,
          alignment: WrapAlignment.spaceBetween,
          children: [
            Text(
              '${_draft.trackingAreas.length} areas selected',
              style: AppText.sans(10, weight: 700, color: AppColors.rose700),
            ),
            Text(
              'Everything remains editable in Tracker settings.',
              style: AppText.sans(9.5, color: AppColors.ink500),
            ),
          ],
        ),
      ),
    ],
  );

  _StepPage _symptomBaseline() => _StepPage(
    chapter: 'Your tracker',
    onSkip: _next,
    action: 'Continue',
    onAction: _next,
    children: [
      const _Question(
        eyebrow: 'A baseline, not a diagnosis',
        title: 'What are you noticing today?',
        body: 'This seeds your first check-in. Selenya only calls something a pattern after it repeats across prospectively tracked cycles.',
      ),
      _AnswerChips(
        symptomOptions,
        values: _draft.baselineSymptoms,
        exclusive: 'none',
        onChanged: (values) => _edit(() => _draft.baselineSymptoms = values),
      ),
      const _Note(
        text:
            'An unlogged day is treated as missing, not as a symptom-free day.',
      ),
    ],
  );

  _StepPage _conditions() => _StepPage(
    chapter: 'Health context',
    onSkip: _next,
    action: 'Continue',
    onAction: _next,
    children: [
      const _Question(
        eyebrow: 'Use only what you already know',
        title: 'Have you been told you have any of these?',
        body: 'Choose diagnosed or clinician-discussed conditions only. Selenya will never infer one from this onboarding.',
      ),
      _Options(
        conditionOptions,
        values: _draft.conditions,
        selectedDetail:
            'Used to widen uncertainty and tailor caution, not as a diagnosis.',
        onTap: (id) => _edit(
          () => _draft.conditions = toggleAnswer(_draft.conditions, id),
        ),
      ),
    ],
  );

  _StepPage _cycleSignals() => _StepPage(
    chapter: 'Health context',
    onSkip: _next,
    action: 'Continue',
    onAction: _next,
    children: [
      const _Question(
        eyebrow: 'What you have already noticed',
        title: 'Do any of these describe your cycle?',
        body: 'These answers can add safety prompts or make estimates more cautious. They never identify the cause.',
      ),
      _AnswerChips(
        abnormalityOptions,
        values: _draft.abnormalities,
        exclusive: 'none',
        onChanged: (values) => _edit(() => _draft.abnormalities = values),
      ),
      const _SubQuestion('Any other changes?'),
      _AnswerChips(
        hormonalSignalOptions,
        values: _draft.hormonalSignals,
        exclusive: 'none',
        onChanged: (values) => _edit(() => _draft.hormonalSignals = values),
      ),
      const _Note.caution(
        title: 'Seek urgent care for severe symptoms.',
        text: 'Sudden severe pelvic pain, fainting, trouble breathing, or very heavy bleeding with dizziness cannot be assessed in an app.',
      ),
    ],
  );

  _StepPage _wellbeing() => _StepPage(
    chapter: 'Daily wellbeing',
    onSkip: _next,
    action: 'Continue',
    onAction: _next,
    children: [
      const _Question(
        eyebrow: 'Look beyond period dates',
        title: 'Where does your cycle seem to show up?',
        body: 'Your answers choose which check-ins and educational cards appear. They are not used to claim cause and effect.',
      ),
      IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 7,
          children: [
            _impact(
              'Sleep',
              '☾',
              _draft.sleepImpact,
              (id) => _draft.sleepImpact = id,
            ),
            _impact(
              'Skin',
              '✺',
              _draft.skinImpact,
              (id) => _draft.skinImpact = id,
            ),
            _impact(
              'Energy',
              '↗',
              _draft.activityImpact,
              (id) => _draft.activityImpact = id,
            ),
          ],
        ),
      ),
      const _SubQuestion('Mood or mental-health changes you want to track'),
      _AnswerChips(
        mentalHealthOptions,
        values: _draft.mentalHealthSignals,
        exclusive: 'none',
        onChanged: (values) => _edit(() => _draft.mentalHealthSignals = values),
      ),
      if (_draft.trackingAreas.contains('sexual-wellbeing')) ...[
        const _SubQuestion('Sexual-wellbeing goals'),
        _AnswerChips(
          sexualWellnessOptions,
          values: _draft.sexualWellnessGoals,
          exclusive: 'prefer-not',
          onChanged: (values) =>
              _edit(() => _draft.sexualWellnessGoals = values),
        ),
      ],
    ],
  );

  Widget _impact(
    String label,
    String icon,
    String? selected,
    ValueChanged<String> onTap,
  ) => Expanded(
    child: Container(
      padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 10),
      decoration: _panel(18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 5,
        children: [
          Text(
            '$icon $label',
            semanticsLabel: label,
            style: AppText.sans(12, weight: 700, color: AppColors.ink800),
          ),
          for (final option in impactOptions)
            Pressable(
              onTap: () => _edit(() => onTap(option.id)),
              label: '$label: ${option.label}',
              selected: selected == option.id,
              excludeChildSemantics: true,
              child: Container(
                constraints: const BoxConstraints(minHeight: 36),
                alignment: Alignment.center,
                padding: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: selected == option.id
                      ? AppColors.rose600
                      : AppColors.paper200,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Text(
                  option.label,
                  textAlign: TextAlign.center,
                  style: AppText.sans(
                    10,
                    weight: 800,
                    color: selected == option.id
                        ? AppColors.onAccent
                        : AppColors.ink500,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );

  _StepPage _movement() => _StepPage(
    chapter: 'Daily wellbeing',
    onSkip: _next,
    action: 'Continue',
    onAction: _next,
    children: [
      const _Question(
        eyebrow: 'Optional movement context',
        title: 'What does a typical day feel like?',
        body: 'This can shape movement check-ins. It does not improve period prediction on its own.',
      ),
      _Options.single(
        activityOptions,
        selected: _draft.activityLevel,
        onTap: (id) => _edit(() => _draft.activityLevel = id),
      ),
      const _SubQuestion('Do you use a wearable?'),
      _AnswerChips(
        wearableOptions,
        values: [_draft.wearable],
        single: true,
        onChanged: (values) => _edit(() => _draft.wearable = values.last),
      ),
      if (_healthAvailable)
        const _Note(
          icon: '↗',
          title: 'Permission comes later',
          text: 'Selenya explains the benefit before asking for health access.',
        ),
    ],
  );

  _StepPage _biometrics() => _StepPage(
    chapter: 'Optional measurements',
    onSkip: () {
      if (_draft.measurementsError != null) {
        _draft
          ..heightCm = ''
          ..weightKg = '';
      }
      _next();
    },
    action: 'Continue',
    onAction: () => _nextUnless(_draft.measurementsError),
    children: [
      const _Question(
        eyebrow: 'Your choice',
        title: 'Would you like to add body measurements?',
        body: 'Useful for weight trends and clinician reports. Selenya does not pretend these make a calendar estimate precise.',
      ),
      _FieldPair([
        _NumberCard(
          label: 'Height',
          unit: 'cm',
          hint: '165',
          decimals: true,
          tall: true,
          initial: _draft.heightCm,
          onChanged: (value) => _draft.heightCm = value,
        ),
        _NumberCard(
          label: 'Weight',
          unit: 'kg',
          hint: '65',
          decimals: true,
          tall: true,
          initial: _draft.weightKg,
          onChanged: (value) => _draft.weightKg = value,
        ),
      ]),
      ?_numberProblem,
      const _Note(
        icon: '◇',
        title: 'Stored as profile context',
        text: 'Daily changes belong in your timeline; this is only the starting value.',
      ),
    ],
  );

  _StepPage _sleep() => _StepPage(
    chapter: 'Sleep',
    onSkip: _next,
    action: 'Build my map',
    onAction: _next,
    children: [
      const _ArtPanel(
        height: 140,
        orbit: Size(250, 110),
        colors: [Color(0xFFE5F2EE), Color(0xFFE5DCF0)],
        child: Moonseed(scale: 0.93),
      ),
      _Question(
        eyebrow: 'Your final wellbeing chapter',
        title: 'What would make sleep feel better?',
        body:
            'You said sleep impact is “${switch (_draft.sleepImpact) {
              'yes' => 'Yes',
              'no' => 'No',
              'unsure' => 'Not sure yet',
              _ => 'Not answered',
            }}.” Choose any goals worth checking in on.',
      ),
      _Options(
        sleepGoalOptions,
        values: _draft.sleepGoals,
        onTap: (id) => _edit(
          () => _draft.sleepGoals = toggleAnswer(_draft.sleepGoals, id),
        ),
      ),
    ],
  );

  _StepPage _summary() {
    final pregnant = _draft.goal == 'pregnancy';
    // A method chosen before switching to pregnancy no longer matters.
    final paused = _draft.hormonal && !pregnant;
    return _StepPage(
      chapter: 'Your map',
      action: _draft.offersAssistant(_year)
          ? 'Continue to optional AI'
          : 'Continue',
      onAction: _next,
      children: [
        const _ArtPanel(
          height: 146,
          orbit: Size(250, 104),
          label: 'Baseline assembled on this device',
          child: Moonseed(scale: 0.83),
        ),
        _Question(
          eyebrow: 'Here is what your answers actually change',
          title:
              '${_draft.firstName.isEmpty ? 'Your' : _draft.firstName} setup is ready to learn.',
          body: 'No mystery score and no pretend diagnosis. Every active or paused feature has a reason.',
        ),
        _Summary([
          (
            tag: paused ? 'Paused' : 'Learning',
            color: paused ? AppColors.ink500 : AppColors.yellow600,
            title: pregnant ? 'Pregnancy' : 'Cycle & fertility',
            text: _draft.forecastSummary,
          ),
          (
            tag: 'Active',
            color: AppColors.teal600,
            title: 'Daily tracker',
            text:
                '${_draft.trackingAreas.length} areas prioritized; all other signals remain available.',
          ),
          const (
            tag: 'Cautious',
            color: AppColors.purple500,
            title: 'Pattern insights',
            text: 'Preliminary only after 2 complete cycles; stronger cards require at least 3.',
          ),
          const (
            tag: 'Local',
            color: AppColors.teal600,
            title: 'Health profile',
            text: 'Stored in Selenya’s on-device database and editable from Settings.',
          ),
        ]),
        const _Note(
          text: 'Conditions and baseline symptoms only tailor caution, logging, and education. They do not generate a condition result.',
        ),
      ],
    );
  }

  _StepPage _ai() {
    final anthropic = _draft.provider == 'anthropic';
    final subscription = anthropic && isSubscriptionToken(_draft.apiKey);
    return _StepPage(
      chapter: 'Optional companion',
      onSkip: () {
        if (subscription) _draft.apiKey = '';
        _next();
      },
      action: _draft.apiKey.trim().isEmpty ? 'Connect later' : 'Continue',
      onAction: subscription ? null : _next,
      children: [
        const _Question(
          eyebrow: 'AI is separate from prediction',
          title: 'Choose how the assistant runs.',
          body: 'Core tracking and calculations work without AI. You bring your own credential; Selenya never ships a shared key.',
        ),
        _Options.single(
          const [
            ObOption(
              'anthropic',
              'Anthropic',
              // Asks for the text form, not the green emoji.
              icon: '✳\uFE0E',
              detail: 'Bring your own API key from the Anthropic console.',
            ),
            ObOption(
              'openai',
              'OpenAI',
              icon: '✦',
              detail: 'Bring your own project key. Stored in Keychain or Keystore on native.',
            ),
          ],
          selected: _draft.provider,
          onTap: (id) => _edit(() => _draft.chooseProvider(id)),
        ),
        AppCard(
          radius: 21,
          padding: const EdgeInsets.all(15),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 13,
            children: [
              AppField(
                label: anthropic ? 'Anthropic API key' : 'OpenAI project key',
                child: TextFormField(
                  initialValue: _draft.apiKey,
                  obscureText: true,
                  autocorrect: false,
                  enableSuggestions: false,
                  decoration: InputDecoration(
                    hintText: 'Set up later if you prefer',
                    errorText: subscription ? subscriptionTokenMessage : null,
                    errorMaxLines: 4,
                  ),
                  onChanged: (value) => _edit(() => _draft.apiKey = value),
                ),
              ),
              AppField(
                label: 'Model',
                child: anthropic
                    ? DropdownButtonFormField<String>(
                        initialValue: _draft.model,
                        isExpanded: true,
                        items: [
                          for (final model in anthropicModels)
                            DropdownMenuItem(
                              value: model.id,
                              child: Text(
                                model.label,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: (value) => _draft.model = value!,
                      )
                    : TextFormField(
                        initialValue: _draft.model,
                        autocorrect: false,
                        onChanged: (value) => _draft.model = value,
                      ),
              ),
              Text(
                anthropic
                    ? 'Create a key for Selenya at console.anthropic.com. A Claude subscription does not include API use.'
                    : 'Use a dedicated project key with a spending limit. Never paste a personal or reused secret into screenshots or chat.',
                style: AppText.sans(11, color: AppColors.ink500, height: 1.5),
              ),
            ],
          ),
        ),
      ],
    );
  }

  _StepPage _finishPage() => _StepPage(
    action: _saving ? 'Securing your baseline…' : 'Enter Selenya',
    onAction: _saving ? null : _finish,
    children: [
      const _ArtPanel(height: 190, orbit: Size(240, 145), child: Moonseed()),
      const _Headline(
        eyebrow: 'Your baseline, not a verdict',
        title: 'Ready to notice what changes.',
        body: 'Selenya will start uncertain, show why, and learn from complete check-ins and real cycle history.',
      ),
      Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: const Color(0xC7E5F2EE),
          border: Border.all(color: const Color(0x1F2F8584)),
          borderRadius: BorderRadius.circular(18),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 7,
          children: [
            Text(
              'I’ll use estimates as context, not contraception or diagnosis.',
              style: AppText.sans(12, weight: 750),
            ),
            Text(
              'Predictions can be wrong, especially with irregular cycles, hormonal contraception, postpartum changes, or limited data.',
              style: AppText.sans(10, color: AppColors.ink500, height: 1.48),
            ),
          ],
        ),
      ),
      if (_saveError case final error?)
        Semantics(
          liveRegion: true,
          child: Text(
            error,
            style: AppText.sans(12, color: AppColors.red500, height: 1.45),
          ),
        ),
    ],
  );
}

class _StepPage {
  const _StepPage({
    required this.action,
    required this.onAction,
    required this.children,
    this.chapter = 'Your baseline',
    this.onSkip,
  });
  final String action;
  final VoidCallback? onAction;
  final List<Widget> children;
  final String chapter;
  final VoidCallback? onSkip;
}

BoxDecoration _panel(double radius, {Gradient? gradient}) => BoxDecoration(
  color: gradient == null ? const Color(0xCCFFFDF9) : null,
  gradient: gradient,
  border: Border.all(color: AppColors.lineSoft),
  borderRadius: BorderRadius.circular(radius),
  boxShadow: AppShadows.card,
);

/// The paper background with thin circles at the edges.
class _Atmosphere extends StatelessWidget {
  const _Atmosphere({required this.child});
  final Widget child;
  @override
  Widget build(BuildContext context) => PaperBackground(
    washes: const [
      RadialGradient(
        center: Alignment(1.04, -0.78),
        radius: 0.7,
        colors: [Color(0x4FF6B4BD), Color(0x00F6B4BD)],
      ),
      RadialGradient(
        center: Alignment(-1.16, 0.72),
        radius: 0.7,
        colors: [Color(0x75CAE7E1), Color(0x00CAE7E1)],
      ),
    ],
    child: CustomPaint(painter: const _AtmospherePainter(), child: child),
  );
}

class _AtmospherePainter extends CustomPainter {
  const _AtmospherePainter();
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawCircle(
        Offset(size.width + 6, size.height * 0.34),
        112,
        line..color = const Color(0x13D64B68),
      )
      ..drawCircle(
        Offset(size.width + 2, size.height * 0.365),
        78,
        line..color = const Color(0x122F8584),
      );
    paintDashedOval(
      canvas,
      Rect.fromCircle(center: Offset(-4, size.height * 0.84), radius: 58),
      line,
    );
  }

  @override
  bool shouldRepaint(_AtmospherePainter old) => false;
}

class _ShellBar extends StatelessWidget {
  const _ShellBar({this.onBack, this.onSkip, this.progress});
  final VoidCallback? onBack;
  final VoidCallback? onSkip;
  final Widget? progress;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.fromLTRB(20, 8, 20, 10),
    decoration: const BoxDecoration(
      color: Color(0xEBFBF7F0),
      border: Border(bottom: BorderSide(color: AppColors.lineSoft)),
    ),
    child: Column(
      spacing: 4,
      children: [
        SizedBox(
          height: 50,
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              SizedBox(
                width: 64,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: onBack == null
                      ? null
                      : BackSquare(label: 'Go back', onTap: onBack!),
                ),
              ),
              Semantics(label: 'Selenya', child: const BrandTile()),
              SizedBox(
                width: 64,
                child: Align(
                  alignment: Alignment.centerRight,
                  child: onSkip == null
                      ? null
                      : Pressable(
                          onTap: onSkip,
                          scale: 0.94,
                          child: Container(
                            height: 42,
                            width: 42,
                            padding: const EdgeInsets.symmetric(horizontal: 4),
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              color: const Color(0xB3FFFDF9),
                              border: Border.all(color: AppColors.lineSoft),
                              borderRadius: BorderRadius.circular(15),
                            ),
                            child: FittedBox(
                              child: Text(
                                'Skip',
                                style: AppText.sans(
                                  11,
                                  weight: 800,
                                  color: AppColors.ink500,
                                  tracking: 0.02,
                                ),
                              ),
                            ),
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
        ?progress,
      ],
    ),
  );
}

class _Progress extends StatelessWidget {
  const _Progress({
    required this.chapter,
    required this.number,
    required this.total,
  });
  final String chapter;
  final int number;
  final int total;

  @override
  Widget build(BuildContext context) {
    final style = AppText.sans(
      9,
      weight: 850,
      color: AppColors.ink500,
      tracking: 0.11,
    );
    return Semantics(
      label: '$chapter, step $number of $total',
      excludeSemantics: true,
      child: Column(
        spacing: 7,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Flexible(child: Text(chapter.toUpperCase(), style: style)),
              Text('$number OF $total', style: style),
            ],
          ),
          Container(
            height: 4,
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: AppColors.lineSoft,
              borderRadius: BorderRadius.circular(99),
            ),
            child: AnimatedFractionallySizedBox(
              duration: const Duration(milliseconds: 420),
              curve: AppMotion.easeOut,
              alignment: Alignment.centerLeft,
              widthFactor: number / total,
              child: Container(
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFF28B75), AppColors.rose600],
                  ),
                  borderRadius: BorderRadius.circular(99),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The brand mark inside its tilted orbit.
class Moonseed extends StatelessWidget {
  const Moonseed({super.key, this.scale = 1});
  final double scale;

  @override
  Widget build(BuildContext context) => ExcludeSemantics(
    child: Transform.scale(
      scale: scale,
      child: SizedBox(
        width: 112,
        height: 104,
        child: Stack(
          children: [
            const Positioned.fill(child: CustomPaint(painter: _OrbitPainter())),
            const Center(child: SelenyaMark(size: 58)),
            Positioned(
              top: 0,
              right: 0,
              child: Text(
                '✦',
                textScaler: TextScaler.noScaling,
                style: AppText.sans(14, color: AppColors.yellow500),
              ),
            ),
          ],
        ),
      ),
    ),
  );
}

class _OrbitPainter extends CustomPainter {
  const _OrbitPainter();
  @override
  void paint(Canvas canvas, Size size) {
    canvas
      ..save()
      ..translate(size.width / 2, size.height / 2 + 1)
      ..rotate(-14 * math.pi / 180)
      ..drawOval(
        Rect.fromCenter(center: Offset.zero, width: 104, height: 72),
        Paint()
          ..color = const Color(0x33D64B68)
          ..style = PaintingStyle.stroke,
      )
      ..drawCircle(
        const Offset(42, 21),
        3.5,
        Paint()..color = AppColors.rose500,
      )
      ..drawCircle(
        const Offset(-42, -21),
        2.5,
        Paint()..color = AppColors.yellow500,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(_OrbitPainter old) => false;
}

/// A soft gradient panel with two orbits around its child.
class _ArtPanel extends StatelessWidget {
  const _ArtPanel({
    required this.height,
    required this.orbit,
    required this.child,
    this.radius = const BorderRadius.all(Radius.circular(27)),
    this.colors = const [AppColors.teal100, AppColors.rose100],
    this.label,
    this.labelPill = false,
    this.glow = false,
  });
  final double height;
  final Size orbit;
  final Widget child;
  final BorderRadius radius;
  final List<Color> colors;
  final String? label;
  final bool labelPill;
  final bool glow;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: height),
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: LinearGradient(
        begin: const Alignment(-0.7, -1),
        end: const Alignment(0.7, 1),
        colors: colors,
      ),
      border: Border.all(color: AppColors.lineSoft),
      borderRadius: radius,
      boxShadow: AppShadows.card,
    ),
    child: CustomPaint(
      painter: _PanelOrbits(orbit),
      child: Stack(
        alignment: Alignment.center,
        children: [
          Container(
            width: double.infinity,
            height: height,
            decoration: glow
                ? const BoxDecoration(
                    gradient: RadialGradient(
                      center: Alignment(0, -0.2),
                      radius: 0.6,
                      colors: [Color(0xEBFFFFFF), Color(0x00FFFFFF)],
                    ),
                  )
                : null,
          ),
          child,
          if (label case final label?)
            Positioned(
              bottom: labelPill ? 15 : 11,
              right: labelPill ? 16 : null,
              child: Container(
                padding: labelPill
                    ? const EdgeInsets.symmetric(horizontal: 10, vertical: 7)
                    : null,
                decoration: labelPill
                    ? BoxDecoration(
                        color: const Color(0xC7FFFDF9),
                        border: Border.all(color: const Color(0x1F2F8584)),
                        borderRadius: BorderRadius.circular(99),
                      )
                    : null,
                child: Text(
                  label.toUpperCase(),
                  semanticsLabel: label,
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.4),
                  style: AppText.sans(
                    8,
                    weight: 900,
                    color: AppColors.teal700,
                    tracking: 0.08,
                  ),
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

class _PanelOrbits extends CustomPainter {
  const _PanelOrbits(this.orbit);
  final Size orbit;

  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()
      ..color = const Color(0x242F8584)
      ..style = PaintingStyle.stroke;
    void turned(double degrees, void Function() draw) {
      canvas
        ..save()
        ..translate(size.width / 2, size.height / 2)
        ..rotate(degrees * math.pi / 180);
      draw();
      canvas.restore();
    }

    turned(
      -14,
      () => canvas.drawOval(
        Rect.fromCenter(
          center: Offset.zero,
          width: orbit.width,
          height: orbit.height,
        ),
        line,
      ),
    );
    turned(
      13,
      () => paintDashedOval(
        canvas,
        Rect.fromCenter(
          center: Offset.zero,
          width: orbit.width * 0.83,
          height: orbit.height * 0.83,
        ),
        line,
      ),
    );
  }

  @override
  bool shouldRepaint(_PanelOrbits old) => old.orbit != orbit;
}

/// Eyebrow, title and text without a panel.
class _Headline extends StatelessWidget {
  const _Headline({required this.eyebrow, required this.title, this.body});
  final String eyebrow;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: 8,
    children: [
      Text(
        eyebrow.toUpperCase(),
        semanticsLabel: eyebrow,
        style: AppText.sans(
          9,
          weight: 900,
          color: AppColors.rose600,
          tracking: 0.12,
          height: 1.2,
        ),
      ),
      Semantics(
        header: true,
        child: Text(
          title,
          style: AppText.display(
            (MediaQuery.sizeOf(context).width * 0.082).clamp(30, 40).toDouble(),
            height: 1.01,
          ),
        ),
      ),
      if (body case final body?)
        Text(
          body,
          style: AppText.sans(13, color: AppColors.ink650, height: 1.52),
        ),
    ],
  );
}

class _Question extends StatelessWidget {
  const _Question({required this.eyebrow, required this.title, this.body});
  final String eyebrow;
  final String title;
  final String? body;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [Color(0xFFFBE9E7), Color(0xFFF8F1E9)],
      ),
      border: Border.all(color: const Color(0x1AD64B68)),
      borderRadius: BorderRadius.circular(28),
      boxShadow: AppShadows.card,
    ),
    child: CustomPaint(
      painter: const _CornerCircles(),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 21, 20, 22),
        child: _Headline(eyebrow: eyebrow, title: title, body: body),
      ),
    ),
  );
}

class _CornerCircles extends CustomPainter {
  const _CornerCircles();
  @override
  void paint(Canvas canvas, Size size) {
    final line = Paint()..style = PaintingStyle.stroke;
    canvas
      ..drawCircle(
        Offset(size.width - 27, 13),
        89,
        line..color = const Color(0x14D64B68),
      )
      ..drawCircle(
        Offset(size.width - 33, 17),
        51,
        line..color = const Color(0x122F8584),
      );
  }

  @override
  bool shouldRepaint(_CornerCircles old) => false;
}

class _SubQuestion extends StatelessWidget {
  const _SubQuestion(this.text);
  final String text;
  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(text, style: AppText.display(19, tracking: -0.025)),
  );
}

class _ChapterBand extends StatelessWidget {
  const _ChapterBand(this.chapter, this.title, {this.teal = true});
  final String chapter;
  final String title;
  final bool teal;

  @override
  Widget build(BuildContext context) => Container(
    constraints: const BoxConstraints(minHeight: 132),
    padding: const EdgeInsets.symmetric(horizontal: 17, vertical: 13),
    decoration: BoxDecoration(
      gradient: const LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.teal100, AppColors.rose100],
      ),
      border: Border.all(color: AppColors.lineSoft),
      borderRadius: BorderRadius.circular(27),
      boxShadow: AppShadows.card,
    ),
    child: Row(
      spacing: 13,
      children: [
        const Moonseed(scale: 0.83),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 6,
            children: [
              SectionLabel(chapter),
              Text(title, style: AppText.display(19, height: 1.04)),
            ],
          ),
        ),
      ],
    ),
  );
}

class _Principles extends StatelessWidget {
  const _Principles();
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: _panel(19),
    child: IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final (index, (title, text)) in const [
            ('Local', 'Core history'),
            ('Explainable', 'Every estimate'),
            ('Optional', 'Sensitive answers'),
          ].indexed)
            Expanded(
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 4,
                  vertical: 10,
                ),
                decoration: BoxDecoration(
                  border: index == 2
                      ? null
                      : const Border(
                          right: BorderSide(color: AppColors.lineSoft),
                        ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  spacing: 2,
                  children: [
                    Text(
                      title,
                      textAlign: TextAlign.center,
                      style: AppText.sans(
                        10,
                        weight: 700,
                        color: AppColors.ink800,
                      ),
                    ),
                    Text(
                      text,
                      textAlign: TextAlign.center,
                      style: AppText.sans(9, color: AppColors.ink500),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    ),
  );
}

/// A tinted explanation. The caution version is yellow and has no icon.
class _Note extends StatelessWidget {
  const _Note({
    this.title,
    required this.text,
    this.icon = 'i',
    this.tone = AppColors.teal700,
    this.fill = const Color(0xC2E5F2EE),
  }) : caution = false;
  const _Note.caution({required this.title, required this.text})
    : icon = '',
      tone = const Color(0xFF725D3B),
      fill = const Color(0xD6FFF3D6),
      caution = true;
  final String? title;
  final String text;
  final String icon;
  final Color tone;
  final Color fill;
  final bool caution;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
    decoration: BoxDecoration(
      color: fill,
      border: Border.all(color: tone.withValues(alpha: 0.13)),
      borderRadius: BorderRadius.circular(17),
    ),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 10,
      children: [
        if (!caution)
          ExcludeSemantics(
            child: Container(
              width: 27,
              height: 27,
              alignment: Alignment.center,
              decoration: const BoxDecoration(
                color: Color(0xB3FFFFFF),
                shape: BoxShape.circle,
              ),
              child: Text(
                icon,
                textScaler: TextScaler.noScaling,
                style: AppText.sans(14, weight: 900, color: tone),
              ),
            ),
          ),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                if (title case final title?)
                  TextSpan(
                    text: '$title${caution ? '\n' : ' '}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w800,
                      color: AppColors.ink800,
                    ),
                  ),
                TextSpan(text: text),
              ],
            ),
            style: AppText.sans(
              11,
              color: caution ? tone : AppColors.ink650,
              height: 1.48,
            ),
          ),
        ),
      ],
    ),
  );
}

typedef _SummaryRow = ({String tag, Color color, String title, String text});

class _Summary extends StatelessWidget {
  const _Summary(this.rows);
  final List<_SummaryRow> rows;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 7,
    children: [
      for (final row in rows)
        Container(
          padding: const EdgeInsets.all(12),
          decoration: _panel(17),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 11,
            children: [
              Container(
                constraints: const BoxConstraints(minWidth: 58),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 5),
                decoration: BoxDecoration(
                  color: row.color,
                  borderRadius: BorderRadius.circular(99),
                ),
                child: Text(
                  row.tag.toUpperCase(),
                  semanticsLabel: row.tag,
                  textAlign: TextAlign.center,
                  textScaler: MediaQuery.textScalerOf(context)
                      .clamp(maxScaleFactor: 1.4),
                  style: AppText.sans(
                    8,
                    weight: 900,
                    color: const Color(0xFFFFFFFF),
                    tracking: 0.05,
                  ),
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 3,
                  children: [
                    Text(row.title, style: AppText.sans(12, weight: 750)),
                    Text(
                      row.text,
                      style: AppText.sans(
                        10,
                        color: AppColors.ink500,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
    ],
  );
}

class _Consent extends StatelessWidget {
  const _Consent({required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => MergeSemantics(
    child: Semantics(
      checked: value,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onChanged(!value),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 13),
          decoration: BoxDecoration(
            color: value ? const Color(0xE6E5F2EE) : const Color(0xCCFFFDF9),
            border: Border.all(
              color: value ? const Color(0x3D2F8584) : AppColors.lineMedium,
            ),
            borderRadius: BorderRadius.circular(19),
            boxShadow: AppShadows.card,
          ),
          child: Row(
            spacing: 11,
            children: [
              ExcludeSemantics(
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 180),
                  width: 23,
                  height: 23,
                  decoration: BoxDecoration(
                    color: value ? AppColors.teal600 : const Color(0xFFFFFFFF),
                    border: Border.all(
                      color: value ? AppColors.teal600 : AppColors.ink300,
                    ),
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: value
                      ? const Icon(
                          Icons.check,
                          size: 16,
                          color: Color(0xFFFFFFFF),
                        )
                      : null,
                ),
              ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 4,
                  children: [
                    Text(
                      'Store my selected health information locally',
                      style: AppText.sans(12, weight: 750, height: 1.3),
                    ),
                    Text(
                      'I understand Selenya provides educational estimates, not diagnosis or contraception.',
                      style: AppText.sans(
                        10,
                        color: AppColors.ink500,
                        height: 1.45,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

/// A joined list of answers. The chosen ones show their explanation.
class _Options extends StatelessWidget {
  const _Options(
    this.options, {
    required this.values,
    required this.onTap,
    this.selectedDetail,
  });
  _Options.single(
    this.options, {
    required String? selected,
    required this.onTap,
  }) : values = [?selected],
       selectedDetail = null;
  final List<ObOption> options;
  final List<String> values;
  final ValueChanged<String> onTap;
  final String? selectedDetail;

  @override
  Widget build(BuildContext context) => Container(
    clipBehavior: Clip.antiAlias,
    decoration: _panel(22),
    child: Column(
      children: [
        for (final option in options)
          _row(option, last: option == options.last),
      ],
    ),
  );

  Widget _row(ObOption option, {required bool last}) {
    final selected = values.contains(option.id);
    final detail = selected ? selectedDetail ?? option.detail : null;
    final ink = selected ? AppColors.onAccent : AppColors.ink800;
    return Pressable(
      onTap: () => onTap(option.id),
      scale: 1,
      selected: selected,
      label: [option.label, ?detail].join('. '),
      excludeChildSemantics: true,
      haptic: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 62),
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: selected
                ? const [AppColors.rose600, Color(0xFFE56E78)]
                : const [Color(0x00D64B68), Color(0x00E56E78)],
          ),
          border: last
              ? null
              : const Border(bottom: BorderSide(color: AppColors.lineSoft)),
        ),
        child: Row(
          spacing: 11,
          children: [
            if (option.icon case final icon?)
              Container(
                width: 39,
                height: 39,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: selected ? const Color(0x33FFFFFF) : AppColors.rose100,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Text(
                  icon,
                  textScaler: TextScaler.noScaling,
                  style: AppText.sans(
                    17,
                    weight: 800,
                    color: selected ? AppColors.onAccent : AppColors.rose700,
                  ),
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: 3,
                children: [
                  Text(
                    option.label,
                    style: AppText.sans(
                      13,
                      weight: 750,
                      color: ink,
                      height: 1.3,
                    ),
                  ),
                  if (detail != null)
                    Text(
                      detail,
                      style: AppText.sans(
                        10,
                        color: const Color(0xE6FFFAF7),
                        height: 1.42,
                      ),
                    ),
                ],
              ),
            ),
            Container(
              width: 21,
              height: 21,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: selected ? const Color(0xFFFFFAF7) : null,
                border: Border.all(color: AppColors.lineMedium),
              ),
              child: selected
                  ? const Icon(Icons.check, size: 13, color: AppColors.rose600)
                  : null,
            ),
          ],
        ),
      ),
    );
  }
}

class _AnswerChips extends StatelessWidget {
  const _AnswerChips(
    this.options, {
    required this.values,
    required this.onChanged,
    this.exclusive,
    this.single = false,
  });
  final List<ObOption> options;
  final List<String> values;
  final ValueChanged<List<String>> onChanged;
  final String? exclusive;
  final bool single;

  @override
  Widget build(BuildContext context) => Wrap(
    spacing: 8,
    runSpacing: 8,
    children: [for (final option in options) _chip(option)],
  );

  Widget _chip(ObOption option) {
    final selected = values.contains(option.id);
    final ink = selected ? AppColors.onAccent : AppColors.ink800;
    return Pressable(
      onTap: () => onChanged(
        single ? [option.id] : toggleAnswer(values, option.id, exclusive),
      ),
      scale: 0.96,
      label: option.label,
      toggled: single ? null : selected,
      selected: single ? selected : null,
      excludeChildSemantics: true,
      haptic: true,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        constraints: const BoxConstraints(minHeight: 42),
        padding: const EdgeInsets.fromLTRB(11, 7, 9, 7),
        decoration: BoxDecoration(
          color: selected ? AppColors.rose600 : const Color(0xC7FFFDF9),
          border: Border.all(
            color: selected ? const Color(0x42B83E58) : AppColors.lineSoft,
          ),
          borderRadius: BorderRadius.circular(99),
          boxShadow: [
            BoxShadow(
              color: selected
                  ? const Color(0x26BE3B57)
                  : const Color(0x084B2D32),
              offset: const Offset(0, 6),
              blurRadius: 15,
            ),
          ],
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 7,
          children: [
            if (option.icon case final icon?)
              Container(
                width: 24,
                height: 24,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: selected ? const Color(0x33FFFFFF) : AppColors.rose100,
                ),
                child: Text(
                  icon,
                  textScaler: TextScaler.noScaling,
                  style: AppText.sans(
                    12,
                    weight: 700,
                    color: selected ? AppColors.onAccent : AppColors.rose700,
                  ),
                ),
              ),
            Flexible(
              child: Text(
                option.label,
                style: AppText.sans(12, weight: 700, color: ink, height: 1.25),
              ),
            ),
            Container(
              width: 19,
              height: 19,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? const Color(0x57FFFFFF)
                      : AppColors.lineMedium,
                ),
              ),
              child: Icon(
                selected ? Icons.check : Icons.add,
                size: 12,
                color: selected ? AppColors.onAccent : AppColors.ink500,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Segments extends StatelessWidget {
  const _Segments({
    required this.labels,
    required this.selected,
    required this.onTap,
  });
  final List<String> labels;
  final int selected;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(4),
    decoration: BoxDecoration(
      color: const Color(0x12523941),
      border: Border.all(color: AppColors.lineSoft),
      borderRadius: BorderRadius.circular(16),
    ),
    child: Row(
      spacing: 4,
      children: [
        for (final (index, label) in labels.indexed)
          Expanded(
            child: Pressable(
              onTap: () => onTap(index),
              selected: index == selected,
              child: Container(
                constraints: const BoxConstraints(minHeight: 42),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: index == selected ? const Color(0xF5FFFDF9) : null,
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  label,
                  style: AppText.sans(
                    13,
                    weight: 800,
                    color: index == selected
                        ? AppColors.rose700
                        : AppColors.ink500,
                  ),
                ),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A labelled date that opens the system-style date picker.
class DateRow extends StatelessWidget {
  const DateRow({
    super.key,
    required this.label,
    required this.value,
    required this.last,
    required this.today,
    required this.onChanged,
    this.first,
    this.monthOnly = false,
  });
  final String label;

  /// Empty when not given.
  final ISODate value;
  final ISODate? first;
  final ISODate last;
  final ISODate today;
  final ValueChanged<ISODate> onChanged;
  final bool monthOnly;

  @override
  Widget build(BuildContext context) {
    final locale = Localizations.localeOf(context).toString();
    final text = value.isEmpty
        ? monthOnly
              ? 'Choose a month'
              : 'Choose a date'
        : (monthOnly ? DateFormat.yMMMM(locale) : DateFormat.yMMMd(locale))
              .format(dateOf(value));
    Future<void> choose() async {
      final earliest = first ?? addDays(last, -365 * 40);
      final start = value.isNotEmpty
          ? value
          : today.compareTo(last) > 0
          ? last
          : today;
      final picked = await showDatePicker(
        context: context,
        firstDate: dateOf(start.compareTo(earliest) < 0 ? start : earliest),
        lastDate: dateOf(start.compareTo(last) > 0 ? start : last),
        initialDate: dateOf(start),
        currentDate: dateOf(today),
        helpText: label,
        initialDatePickerMode: monthOnly
            ? DatePickerMode.year
            : DatePickerMode.day,
      );
      if (picked != null) onChanged(isoDateOf(picked));
    }

    return Container(
      constraints: const BoxConstraints(minHeight: 50),
      padding: const EdgeInsets.only(left: 11),
      decoration: BoxDecoration(
        color: const Color(0xB3F7F0E8),
        borderRadius: BorderRadius.circular(13),
      ),
      child: Row(
        children: [
          Expanded(
            child: Pressable(
              label: '$label, $text',
              excludeChildSemantics: true,
              scale: 1,
              onTap: choose,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 14),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  spacing: 10,
                  runSpacing: 4,
                  children: [
                    Text(
                      label,
                      style: AppText.sans(
                        11,
                        weight: 800,
                        color: AppColors.ink650,
                      ),
                    ),
                    Text(
                      text,
                      style: AppText.sans(
                        12,
                        weight: 700,
                        color: value.isEmpty
                            ? AppColors.ink500
                            : AppColors.ink900,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          if (value.isEmpty)
            const SizedBox(width: 11)
          else
            Pressable(
              label: 'Clear $label',
              onTap: () => onChanged(''),
              child: const SizedBox.square(
                dimension: 44,
                child: Icon(Icons.close, size: 16, color: AppColors.ink500),
              ),
            ),
        ],
      ),
    );
  }
}

class _FieldPair extends StatelessWidget {
  const _FieldPair(this.children);
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => IntrinsicHeight(
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 9,
      children: [for (final child in children) Expanded(child: child)],
    ),
  );
}

class _NumberCard extends StatelessWidget {
  const _NumberCard({
    super.key,
    required this.label,
    required this.unit,
    required this.initial,
    required this.onChanged,
    this.hint,
    this.decimals = false,
    this.tall = false,
  });
  final String label;
  final String unit;
  final String initial;
  final String? hint;
  final ValueChanged<String> onChanged;
  final bool decimals;
  final bool tall;

  @override
  Widget build(BuildContext context) => Container(
    constraints: BoxConstraints(minHeight: tall ? 134 : 106),
    padding: const EdgeInsets.all(13),
    decoration: _panel(tall ? 23 : 19),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        ExcludeSemantics(
          child: Text(
            label.toUpperCase(),
            style: AppText.sans(
              9,
              weight: 900,
              color: AppColors.ink500,
              tracking: 0.09,
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          spacing: 5,
          children: [
            Expanded(
              child: _BigNumber(
                label: '$label, $unit',
                initial: initial,
                hint: hint,
                size: tall ? 38 : 31,
                maxLength: 6,
                decimals: decimals,
                onChanged: onChanged,
              ),
            ),
            ExcludeSemantics(
              child: Text(
                unit,
                style: AppText.sans(11, weight: 800, color: AppColors.ink500),
              ),
            ),
          ],
        ),
      ],
    ),
  );
}

class _BigNumber extends StatelessWidget {
  const _BigNumber({
    required this.label,
    required this.initial,
    required this.size,
    required this.maxLength,
    required this.onChanged,
    this.hint,
    this.decimals = false,
    this.textAlign = TextAlign.start,
  });
  final String label;
  final String initial;
  final double size;
  final int maxLength;
  final ValueChanged<String> onChanged;
  final String? hint;
  final bool decimals;
  final TextAlign textAlign;

  @override
  Widget build(BuildContext context) => MediaQuery.withClampedTextScaling(
    maxScaleFactor: 1.3,
    child: Semantics(
      label: label,
      child: TextFormField(
        initialValue: initial,
        textAlign: textAlign,
        keyboardType: TextInputType.numberWithOptions(decimal: decimals),
        inputFormatters: [
          FilteringTextInputFormatter.allow(
            RegExp(decimals ? r'^\d*[.,]?\d*' : r'\d'),
          ),
          LengthLimitingTextInputFormatter(maxLength),
        ],
        style: AppText.display(size, tracking: -0.05),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: AppText.display(
            size,
            tracking: -0.05,
            color: AppColors.ink300,
          ),
          filled: false,
          isDense: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          enabledBorder: InputBorder.none,
          focusedBorder: InputBorder.none,
        ),
        onChanged: onChanged,
      ),
    ),
  );
}
