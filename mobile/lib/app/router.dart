import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../data/assistant_client.dart';
import '../domain/setting_keys.dart';
import '../services/secure_vault.dart';
import '../ui/design/floating_tab_bar.dart';
import '../ui/screens/app_icon.dart';
import '../ui/screens/about.dart';
import '../ui/screens/appearance.dart';
import '../ui/screens/apple_health.dart';
import '../ui/screens/article.dart';
import '../ui/screens/assistant.dart';
import '../ui/screens/backup.dart';
import '../ui/screens/calendar.dart';
import '../ui/screens/medicine.dart';
import '../ui/screens/bleeding.dart';
import '../ui/screens/completeness.dart';
import '../ui/screens/cycle_length.dart';
import '../ui/screens/cycles.dart';
import '../ui/screens/details.dart';
import '../ui/screens/doctor_report.dart';
import '../ui/screens/learn.dart';
import '../ui/screens/haptics_screen.dart';
import '../ui/screens/log.dart';
import '../ui/screens/onboarding.dart';
import '../ui/screens/partner_sharing.dart';
import '../ui/screens/perimenopause.dart';
import '../ui/screens/pregnancy.dart';
import '../ui/screens/privacy.dart';
import '../ui/screens/repeats.dart';
import '../ui/screens/reminders.dart';
import '../ui/screens/support_prompt.dart';
import '../ui/screens/summary.dart';
import '../ui/screens/symptoms.dart';
import '../ui/screens/temperature.dart';
import '../ui/screens/trackers.dart';
import '../ui/screens/ttc.dart';
import '../ui/screens/update_notice.dart';
import '../ui/screens/you.dart';
import '../ui/design/card.dart';
import '../ui/design/grow_route.dart';
import '../ui/design/motion.dart';
import '../ui/design/tokens.dart';
import 'providers.dart';

/// The groups of settings, each with its own page.
enum SettingsPart { reminders, backup, partner, health, about }

abstract final class Routes {
  static const onboarding = '/welcome';
  static const today = '/today';
  static const insights = '/insights';
  static const you = '/you';
  static const details = '/your-details';
  static const appearance = '/appearance';
  static const appIcon = '/app-icon';
  static const haptics = '/haptics';

  static const unreadable = '/unreadable-records';
  static String settings(SettingsPart part) => '/settings/${part.name}';
  static const calendar = '/calendar';
  static const cycles = '/cycles';
  static const cycleLength = '/cycle-length';
  static const privacy = '/privacy';
  static const bleeding = '/bleeding';
  static const symptoms = '/symptoms';
  static const symptomsByPhase = '/symptoms-by-phase';
  static const temperature = '/temperature';
  static const ovulationTests = '/ovulation-tests';
  static const completeness = '/completeness';
  static const repeats = '/repeats';
  static const ttc = '/ttc';
  static const pregnancy = '/pregnancy';
  static const perimenopause = '/perimenopause';
  static const trackers = '/trackers';
  static const contraception = '/contraception';
  static const assistant = '/assistant';
  static const doctorReport = '/doctor-report';
  static String article(String slug) => '/article/$slug';

  /// In the order of [MainTab].
  static const _tabs = [today, calendar, cycles];
}

final routerProvider = Provider<GoRouter>((ref) {
  final onboarded = ValueNotifier(ref.read(sessionProvider).onboarded);
  ref
    ..listen(
      sessionProvider.select((session) => session.onboarded),
      (_, value) => onboarded.value = value,
    )
    ..onDispose(onboarded.dispose);

  GoRoute page(String path, Widget Function(GoRouterState state) build) =>
      GoRoute(
        path: path,
        pageBuilder: (_, state) => GrowPage(
          key: state.pageKey,
          name: state.name ?? state.path,
          arguments: state.extra,
          child: build(state),
        ),
      );
  StatefulShellBranch tab(
    String path,
    Widget Function(ScrollController) build,
  ) => StatefulShellBranch(
    routes: [GoRoute(path: path, builder: (_, _) => build(_tabScroll[path]!))],
  );

  final router = GoRouter(
    initialLocation: Routes.today,
    refreshListenable: onboarded,
    redirect: (_, state) {
      final welcoming = state.matchedLocation == Routes.onboarding;
      if (!onboarded.value) return welcoming ? null : Routes.onboarding;
      return welcoming ? Routes.today : null;
    },
    routes: [
      page(Routes.onboarding, (_) => const OnboardingScreen()),
      StatefulShellRoute.indexedStack(
        pageBuilder: (_, state, shell) => _TabsPage(
          key: state.pageKey,
          child: _Tabs(shell: shell),
        ),
        branches: [
          tab(Routes.today, (scroll) => SummaryPage(scroll: scroll)),
          tab(Routes.calendar, (scroll) => CalendarPage(scroll: scroll)),
          tab(Routes.cycles, (scroll) => CyclesPage(scroll: scroll)),
        ],
      ),
      page(Routes.you, (_) => const YouScreen()),
      page(Routes.details, (_) => const DetailsScreen()),
      page(Routes.appearance, (_) => const AppearanceScreen()),
      page(Routes.haptics, (_) => const HapticsScreen()),
      page(Routes.appIcon, (_) => const AppIconScreen()),
      page(
        '/settings/:part',
        (state) =>
            switch (SettingsPart.values.byName(state.pathParameters['part']!)) {
              SettingsPart.reminders => const RemindersScreen(),
              SettingsPart.backup => const BackupScreen(),
              SettingsPart.partner => const PartnerSharingScreen(),
              SettingsPart.health => const AppleHealthScreen(),
              SettingsPart.about => const AboutScreen(),
            },
      ),
      page(Routes.unreadable, (_) => const UnreadableScreen()),
      page(Routes.insights, (_) => const LearnScreen()),
      page(Routes.cycleLength, (_) => const CycleLengthScreen()),
      page(Routes.privacy, (_) => const PrivacyScreen()),
      page(Routes.bleeding, (_) => const BleedingScreen()),
      page(Routes.symptoms, (_) => const SymptomsScreen()),
      page(Routes.symptomsByPhase, (_) => const SymptomsByPhaseScreen()),
      page(Routes.temperature, (_) => const TemperatureScreen()),
      page(Routes.ovulationTests, (_) => const OvulationTestsScreen()),
      page(Routes.completeness, (_) => const CompletenessScreen()),
      page(Routes.repeats, (_) => const RepeatsScreen()),
      page(Routes.ttc, (_) => const TtcScreen()),
      page(Routes.pregnancy, (_) => const PregnancyScreen()),
      page(Routes.perimenopause, (_) => const PerimenopauseScreen()),
      page(Routes.trackers, (_) => const TrackersScreen()),
      page(Routes.contraception, (_) => const ContraceptionScreen()),
      page(Routes.assistant, (_) => const AssistantScreen()),
      page(Routes.doctorReport, (_) => const DoctorReportScreen()),
      page(
        '/article/:slug',
        (state) => ArticleScreen(slug: state.pathParameters['slug']!),
      ),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// The tabs only ever arrive after setup. They fade in then, so that the ring
/// can move into its place. Under other pages they move as usual.
class _TabsPage extends Page<void> {
  const _TabsPage({super.key, required this.child});
  final Widget child;

  @override
  Route<void> createRoute(BuildContext context) => _TabsRoute(this);
}

class _TabsRoute extends PageRoute<void>
    with MaterialRouteTransitionMixin<void>, Grows<void> {
  _TabsRoute(_TabsPage page) : super(settings: page);

  @override
  Widget buildContent(BuildContext context) => (settings as _TabsPage).child;
  @override
  bool get maintainState => true;

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) => FadeTransition(
    opacity: animation,
    child: super.buildTransitions(
      context,
      kAlwaysCompleteAnimation,
      secondaryAnimation,
      child,
    ),
  );
}

/// Page scroll positions, so a second tap on a tab goes back to the top.
final _tabScroll = {for (final path in Routes._tabs) path: ScrollController()};

/// The three tabs with the bar over them.
class _Tabs extends ConsumerStatefulWidget {
  const _Tabs({required this.shell});
  final StatefulNavigationShell shell;
  @override
  ConsumerState<_Tabs> createState() => _TabsState();
}

class _TabsState extends ConsumerState<_Tabs> {
  void _select(MainTab tab) {
    final index = widget.shell.currentIndex;
    if (tab.index != index) return widget.shell.goBranch(tab.index);
    final scroll = _tabScroll[Routes._tabs[index]]!;
    if (!scroll.hasClients) return;
    MediaQuery.disableAnimationsOf(context)
        ? scroll.jumpTo(0)
        : scroll.animateTo(
            0,
            duration: Motion.standard.settling,
            curve: Motion.standard.curve,
          );
  }

  @override
  void initState() {
    super.initState();
    // Behind the lock until the PIN is entered, like the pages.
    WidgetsBinding.instance.addPostFrameCallback((_) => _tellWhatChanged());
  }

  Future<void> _tellWhatChanged() async {
    final store = ref.read(storeProvider);
    final vault = ref.read(vaultProvider);
    if (!await store.updateNoticeDue()) return;
    final sharing = await store.setting(SK.partnerShareCode) ?? '';
    final key = await vault.read(SecureSecretKeys.anthropicApiKey);
    if (!mounted) return;
    await showUpdateNotice(
      context,
      shared: sharing.isNotEmpty,
      subscriptionToken:
          ref.read(assistantAllowedProvider) && isSubscriptionToken(key ?? ''),
    );
    await store.updateNoticeDone();
  }

  Future<void> _askForSupport() async {
    // Stored first, so it is shown once even if the app is closed now.
    await ref.read(storeProvider).setSetting(SK.supportPromptShown, '1');
    if (!mounted) return;
    await showSupportPrompt(
      context,
      (uri) => ref.read(deviceProvider).openLink(uri),
    );
  }

  @override
  Widget build(BuildContext context) {
    final settings = ref.watch(settingsProvider).value;
    final prompted = settings == null || settings[SK.supportPromptShown] == '1';
    return PopScope(
      canPop: prompted,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) unawaited(_askForSupport());
      },
      child: TabFrame(
        active: MainTab.values[widget.shell.currentIndex],
        onSelect: _select,
        onLog: () => openLog(context, ref.read(todayProvider)),
        logLabel: ref.watch(partnerViewProvider).active
            ? 'See today’s log'
            : 'Log today',
        child: PageBackground(
          child: FadeOnChange(
            index: widget.shell.currentIndex,
            child: widget.shell,
          ),
        ),
      ),
    );
  }
}
