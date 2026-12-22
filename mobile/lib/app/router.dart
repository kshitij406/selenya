import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/setting_keys.dart';
import '../ui/components/app_tab_bar.dart';
import '../ui/components/basics.dart';
import '../ui/screens/calendar.dart';
import '../ui/screens/log_sheet.dart';
import '../ui/screens/onboarding.dart';
import '../ui/screens/settings.dart';
import '../ui/screens/support_prompt.dart';
import '../ui/screens/today.dart';
import '../ui/theme.dart';
import 'providers.dart';

abstract final class Routes {
  static const onboarding = '/welcome';
  static const today = '/today';
  static const insights = '/insights';
  static const graphs = '/graphs';
  static const settings = '/settings';
  static const calendar = '/calendar';
  static const cycleReport = '/cycle-report';
  static const ttc = '/ttc';
  static const pregnancy = '/pregnancy';
  static const perimenopause = '/perimenopause';
  static const trackers = '/trackers';
  static const contraception = '/contraception';
  static const assistant = '/assistant';
  static const doctorReport = '/doctor-report';
  static String article(String slug) => '/article/$slug';

  static const _tabs = [today, insights, graphs, settings];
}

/// Opens the calendar, then the log sheet for the day picked there.
Future<void> openCalendar(BuildContext context) async {
  final date = await context.push<String>(Routes.calendar);
  if (date != null && context.mounted) await openLogSheet(context, date);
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
      GoRoute(path: path, builder: (_, state) => build(state));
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
        builder: (_, _, shell) => _Tabs(shell: shell),
        branches: [
          tab(Routes.today, (scroll) => TodayScreen(scroll: scroll)),
          tab(Routes.insights, (_) => const _Pending('Insights')),
          tab(Routes.graphs, (_) => const _Pending('Trends')),
          tab(Routes.settings, (scroll) => SettingsScreen(scroll: scroll)),
        ],
      ),
      page(Routes.calendar, (_) => const CalendarScreen()),
      page(Routes.cycleReport, (_) => const _PendingOverlay('Cycle report')),
      page(Routes.ttc, (_) => const _PendingOverlay('TTC daily guide')),
      page(Routes.pregnancy, (_) => const _PendingOverlay('Pregnancy')),
      page(Routes.perimenopause, (_) => const _PendingOverlay('Perimenopause')),
      page(Routes.trackers, (_) => const _PendingOverlay('Daily trackers')),
      page(Routes.contraception, (_) => const _PendingOverlay('Contraception')),
      page(Routes.assistant, (_) => const _PendingOverlay('Selenya AI')),
      page(Routes.doctorReport, (_) => const _PendingOverlay('Doctor report')),
      page('/article/:slug', (_) => const _PendingOverlay('Article')),
    ],
  );
  ref.onDispose(router.dispose);
  return router;
});

/// Page scroll positions, so a second tap on a tab goes back to the top.
final _tabScroll = {for (final path in Routes._tabs) path: ScrollController()};

/// The four tabs with the bar below them.
class _Tabs extends ConsumerStatefulWidget {
  const _Tabs({required this.shell});
  final StatefulNavigationShell shell;
  @override
  ConsumerState<_Tabs> createState() => _TabsState();
}

class _TabsState extends ConsumerState<_Tabs> {
  void _select(AppTab tab) {
    final index = widget.shell.currentIndex;
    if (tab.index != index) return widget.shell.goBranch(tab.index);
    final scroll = _tabScroll[Routes._tabs[index]]!;
    if (!scroll.hasClients) return;
    MediaQuery.disableAnimationsOf(context)
        ? scroll.jumpTo(0)
        : scroll.animateTo(
            0,
            duration: const Duration(milliseconds: 420),
            curve: AppMotion.easeOut,
          );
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
      child: AnnotatedRegion<SystemUiOverlayStyle>(
        value: appSystemUi,
        child: Scaffold(
          extendBody: true,
          body: PaperBackground(child: widget.shell),
          bottomNavigationBar: AppTabBar(
            active: AppTab.values[widget.shell.currentIndex],
            onSelect: _select,
          ),
        ),
      ),
    );
  }
}

/// Holds the place of a screen that milestone 6 ports.
class _Pending extends StatelessWidget {
  const _Pending(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => AppPage(
    children: [
      PageTitleBlock(title: title, text: 'This screen is not ported yet.'),
    ],
  );
}

class _PendingOverlay extends StatelessWidget {
  const _PendingOverlay(this.title);
  final String title;
  @override
  Widget build(BuildContext context) => OverlayPage(
    title: title,
    child: Text('This screen is not ported yet.', style: AppText.muted),
  );
}
