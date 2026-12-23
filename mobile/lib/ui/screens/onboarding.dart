// Setup, one question per page. onboarding_model.dart has the questions and
// what is stored; setup/ has the pages.
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/health_import.dart';
import '../../app/providers.dart';
import '../../data/health_store.dart';
import '../../domain/assistant_models.dart';
import '../../domain/daily_log.dart';
import '../../domain/dates.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/js_text.dart';
import '../../domain/setting_keys.dart';
import '../../services/secure_vault.dart';
import 'onboarding_model.dart';
import 'settings.dart' show privacyPolicyUri;
import 'setup/about.dart';
import 'setup/cycle.dart';
import 'setup/finish.dart';
import 'setup/frame.dart';
import 'setup/health.dart';
import 'setup/pages.dart';
import 'setup/pregnancy.dart';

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
      await store.saveEditedDay(log.copyWith({'flow': 'medium'}));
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
  // Every page starts at its top.
  final _scroll = ScrollController(keepScrollOffset: false);
  SetupPage _page = SetupPage.welcome;
  bool _saving = false;
  String? _saveError;
  bool _healthAvailable = false;
  bool _healthBusy = false;
  String? _healthMessage;

  late final ISODate _today = ref.read(todayProvider);
  List<SetupPage> get _pages => setupPages(_draft, dateOf(_today).year);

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

  void _move(int by) {
    final pages = _pages;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(
      () =>
          _page = pages[(pages.indexOf(_page) + by).clamp(0, pages.length - 1)],
    );
  }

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
    final questions = [
      for (final page in _pages)
        if (page != SetupPage.welcome && page != SetupPage.finish) page,
    ];
    final number = questions.indexOf(_page) + 1;
    final setup = SetupContext(
      draft: _draft,
      today: _today,
      edit: (change) => setState(change),
      next: () => _move(1),
      back: _page == SetupPage.welcome
          ? null
          : () {
              if (!_saving) _move(-1);
            },
      number: number == 0 ? null : number,
      total: questions.length,
      scroll: _scroll,
    );
    return PopScope(
      canPop: _page == SetupPage.welcome,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && !_saving) _move(-1);
      },
      child: Scaffold(
        body: KeyedSubtree(key: ValueKey(_page), child: _content(setup)),
      ),
    );
  }

  Widget _content(SetupContext setup) => switch (_page) {
    SetupPage.welcome => WelcomePage(setup),
    SetupPage.name => NamePage(setup),
    SetupPage.birthYear => BirthYearPage(setup),
    SetupPage.privacy => PrivacyPage(
      setup,
      healthAvailable: _healthAvailable,
      openPolicy: () => ref.read(deviceProvider).openLink(privacyPolicyUri),
    ),
    SetupPage.goal => GoalPage(setup),
    SetupPage.contraception => ContraceptionPage(setup),
    SetupPage.lastPeriod => LastPeriodPage(
      setup,
      health: _healthAvailable
          ? (busy: _healthBusy, message: _healthMessage, import: _importHealth)
          : null,
    ),
    SetupPage.earlierPeriods => EarlierPeriodsPage(setup),
    SetupPage.regularity => RegularityPage(setup),
    SetupPage.lengths => LengthsPage(setup),
    SetupPage.hormonal => HormonalPage(setup),
    SetupPage.pregnancyDate => PregnancyDatePage(setup),
    SetupPage.babies => BabiesPage(setup),
    SetupPage.tryingSince => TryingSincePage(setup),
    SetupPage.areas => AreasPage(setup),
    SetupPage.symptoms => SymptomsPage(setup),
    SetupPage.conditions => ConditionsPage(setup),
    SetupPage.cycleSignals => CycleSignalsPage(setup),
    SetupPage.otherChanges => OtherChangesPage(setup),
    SetupPage.impacts => ImpactsPage(setup),
    SetupPage.mood => MoodPage(setup),
    SetupPage.sexual => SexualPage(setup),
    SetupPage.activity => ActivityPage(setup),
    SetupPage.wearable => WearablePage(
      setup,
      healthAvailable: _healthAvailable,
    ),
    SetupPage.measurements => MeasurementsPage(setup),
    SetupPage.sleepGoals => SleepGoalsPage(setup),
    SetupPage.summary => SummaryPage(setup),
    SetupPage.assistant => AssistantPage(setup),
    SetupPage.finish => FinishPage(
      setup,
      saving: _saving,
      error: _saveError,
      finish: _finish,
    ),
  };
}
