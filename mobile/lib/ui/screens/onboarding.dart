// Setup, one question per page. onboarding_model.dart has the questions and
// what is stored; setup/ has the pages.
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/opening.dart';
import '../../app/health_import.dart';
import '../../app/providers.dart';
import '../../data/health_store.dart';
import '../../domain/assistant_models.dart';
import '../../domain/daily_log.dart';
import '../../domain/engine/cycle.dart';
import '../../domain/js_text.dart';
import '../../domain/setting_keys.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/glyphs.dart';
import '../design/haptics.dart';
import '../design/tokens.dart';
import 'onboarding_model.dart';
import 'settings.dart' show privacyPolicyUri;
import 'setup/about.dart';
import 'setup/cycle.dart';
import 'setup/frame.dart';
import 'setup/ring.dart';
import 'summary.dart' show summaryProvider;

/// Saves the finished questionnaire. The onboarded flag goes last, so an
/// interrupted save starts setup again instead of opening a half-filled app.
Future<void> saveOnboarding(
  HealthStore store,
  ObDraft draft,
  DateTime now,
) async {
  final decidedAt = jsIsoString(now);
  await store.putHealthProfile(draft.profile(year: now.year, now: decidedAt));
  final settings = {
    ...draft.settings,
    SK.aiProvider: 'anthropic',
    SK.aiModel: defaultAnthropicModel,
    SK.aiBaseUrl: '',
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
  await store.setSetting(SK.onboarded, '1');
}

class OnboardingScreen extends ConsumerStatefulWidget {
  const OnboardingScreen({super.key});
  @override
  ConsumerState<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends ConsumerState<OnboardingScreen> {
  final _draft = ObDraft();
  SetupPage _page = SetupPage.welcome;
  bool _saving = false;
  String? _saveError;
  bool _healthAvailable = false;
  bool _healthBusy = false;
  String? _healthMessage;

  late final ISODate _today = ref.read(todayProvider);

  /// How full the bar is. Kept, because an answer can change how many pages are
  /// left, and the bar goes back only when the person does.
  double _done = 0;
  bool _forward = true;

  /// The example on the first page plays only once.
  bool _exampleSeen = false;

  @override
  void initState() {
    super.initState();
    // Read already, so that Summary is there when setup ends.
    ref.listenManual(summaryProvider, (_, _) {});
    ref.read(healthDataProvider).status().then((status) {
      if (mounted) setState(() => _healthAvailable = status.available);
    });
  }

  /// From [from], so that a second tap on a page that is leaving does nothing.
  void _move(SetupPage from, int by) {
    if (_saving || from != _page) return;
    final pages = _draft.pages;
    final index = (pages.indexOf(_page) + by).clamp(0, pages.length - 1);
    // The first page with a bar is the one after the goal.
    final asked = pages.length - SetupPage.birthYear.index;
    final done = (index - SetupPage.goal.index) / asked;
    FocusManager.instance.primaryFocus?.unfocus();
    setState(() {
      _page = pages[index];
      _forward = by > 0;
      _exampleSeen = true;
      _done = by > 0 ? math.max(_done, done) : done;
    });
  }

  Future<void> _finish() async {
    setState(() {
      _saving = true;
      _saveError = null;
    });
    try {
      await saveOnboarding(
        ref.read(storeProvider),
        _draft,
        ref.read(clockProvider)(),
      );
      await _summaryIsReady();
      if (!mounted) return;
      Haptics.saved(context);
      ref.read(sessionProvider.notifier).finishOnboarding();
    } on Object {
      if (!mounted) return;
      Haptics.error(context);
      setState(() {
        _saving = false;
        _saveError = 'Could not finish setup. Please try again.';
      });
    }
  }

  /// The same ring has to be there when the page changes. Never waits long.
  Future<void> _summaryIsReady() async {
    final last = _draft.startsToLog.firstOrNull;
    for (var i = 0; i < 20 && mounted; i++) {
      final summary = ref.read(summaryProvider);
      if (summary != null &&
          summary.model.goal == _draft.goal &&
          (last == null || summary.starts.contains(last))) {
        return;
      }
      await Future<void>.delayed(const Duration(milliseconds: 16));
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
        _draft.periodStarts = starts;
        final length = recentCycleLength(starts);
        if (length != null) _draft.cycleLength = length;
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
    final page = _page;
    final first = page == SetupPage.welcome;
    final setup = SetupContext(
      draft: _draft,
      today: _today,
      edit: (change) => setState(change),
      next: () => _move(page, 1),
    );
    final insets = MediaQuery.paddingOf(context);
    return PopScope(
      canPop: first,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _move(page, -1);
      },
      child: Scaffold(
        body: PageBackground(
          child: Stack(
            fit: StackFit.expand,
            children: [
              _Slide(
                forward: _forward,
                child: KeyedSubtree(
                  key: ValueKey(page),
                  child: _content(setup),
                ),
              ),
              if (!first)
                Positioned(
                  top: insets.top + Space.s16,
                  left: insets.left + Space.side,
                  right: insets.right + Space.side,
                  child: Row(
                    children: [
                      RoundButton(
                        color: Palette.of(context).card,
                        glyph: Glyphs.back,
                        label: 'Back',
                        onTap: () => _move(page, -1),
                      ),
                      // The goal decides how many pages there are, so there is
                      // no bar before it.
                      Expanded(
                        child: Center(
                          child: page == SetupPage.goal
                              ? null
                              : SetupBar(_done),
                        ),
                      ),
                      const SizedBox(width: Space.smallButton),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _content(SetupContext setup) => switch (_page) {
    SetupPage.welcome => WelcomePage(
      setup,
      openPolicy: () => ref.read(deviceProvider).openLink(privacyPolicyUri),
      exampleStarts: ref.watch(
        openingProvider.select((state) => state.phase != OpeningPhase.playing),
      ),
      exampleSeen: _exampleSeen,
    ),
    SetupPage.goal => GoalPage(setup),
    SetupPage.birthYear => BirthYearPage(setup),
    SetupPage.contraception => ContraceptionPage(setup),
    SetupPage.lastPeriod => LastPeriodPage(
      setup,
      health: _healthAvailable
          ? (busy: _healthBusy, message: _healthMessage, import: _importHealth)
          : null,
    ),
    SetupPage.cycleLength => CycleLengthPage(setup),
    SetupPage.conditions => ConditionsPage(setup),
    SetupPage.pregnancyDate => PregnancyDatePage(setup),
    SetupPage.ring => RingPage(
      setup,
      saving: _saving,
      error: _saveError,
      finish: _finish,
    ),
  };
}

/// The next page comes from the right and the last one leaves to the left, or
/// the other way when going back. With less motion they fade.
class _Slide extends StatelessWidget {
  const _Slide({required this.forward, required this.child});
  final bool forward;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final reduced = Motion.reduced(context);
    return AnimatedSwitcher(
      duration: reduced ? Motion.fade : Motion.standard.settling,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      transitionBuilder: (page, animation) {
        if (reduced) return FadeTransition(opacity: animation, child: page);
        final comes = page.key == child.key;
        return SlideTransition(
          position:
              CurvedAnimation(
                parent: animation,
                curve: Motion.standard.curve,
                reverseCurve: Motion.standard.curve.flipped,
              ).drive(
                Tween(
                  begin: Offset(comes == forward ? 1 : -1, 0),
                  end: Offset.zero,
                ),
              ),
          child: IgnorePointer(ignoring: !comes, child: page),
        );
      },
      child: child,
    );
  }
}
