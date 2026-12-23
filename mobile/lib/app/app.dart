import 'dart:async';
import 'dart:ui' as ui;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/widget_snapshot.dart';
import '../ui/components/startup_error.dart';
import '../ui/design/card.dart';
import '../ui/design/haptics.dart';
import '../ui/design/loading.dart';
import '../ui/design/opening.dart';
import '../ui/design/tokens.dart';
import '../ui/design/week_start.dart';
import '../ui/screens/pin_lock.dart';
import 'opening.dart';
import 'providers.dart';
import 'reminders.dart';
import 'router.dart';

/// The app's text is English, so dates follow the reader's kind of English and
/// fall back to the first entry.
const _locales = [
  Locale('en', 'US'),
  Locale('en', 'GB'),
  Locale('en', 'IE'),
  Locale('en', 'IN'),
  Locale('en', 'AU'),
  Locale('en', 'NZ'),
  Locale('en', 'CA'),
  Locale('en', 'ZA'),
  Locale('en', 'SG'),
];

class SelenyaApp extends ConsumerStatefulWidget {
  const SelenyaApp({super.key});
  @override
  ConsumerState<SelenyaApp> createState() => _SelenyaAppState();
}

class _SelenyaAppState extends ConsumerState<SelenyaApp>
    with WidgetsBindingObserver {
  ProviderSubscription<bool>? _pin;
  ProviderSubscription<Brightness?>? _appearance;
  ProviderSubscription<HapticLevel>? _haptics;

  /// How the opening plays. Decided once, when the data is there.
  OpeningStyle? _opening;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_goStraightToWhatWasTapped());
  }

  Future<void> _goStraightToWhatWasTapped() async {
    final direct = await ref
        .read(deviceProvider)
        .openedDirectly()
        .onError<Object>((_, _) => false);
    if (direct && mounted) ref.read(openingProvider.notifier).skip();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    switch (state) {
      case AppLifecycleState.hidden || AppLifecycleState.paused:
        ref.read(sessionProvider.notifier).lockIfPinSet();
        ref.read(openingProvider.notifier).left();
      case AppLifecycleState.resumed:
        ref.invalidate(todayProvider);
        ref.read(openingProvider.notifier).cameBack();
      case AppLifecycleState.inactive || AppLifecycleState.detached:
    }
  }

  static Brightness get _phoneBrightness =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness;

  /// Follows the phone until another choice has been read.
  Brightness _brightness = _phoneBrightness;

  @override
  void didChangePlatformBrightness() {
    final brightness = _appearance?.read() ?? _phoneBrightness;
    if (brightness != _brightness) setState(() => _brightness = brightness);
  }

  Future<void> _emptyWidget() => ref
      .read(widgetServiceProvider)
      .publish(lockedWidgetSnapshot(ref.read(clockProvider)()))
      .onError<Object>((_, _) {});

  /// Back must not reach the pages behind the lock or the opening.
  @override
  Future<bool> didPopRoute() async =>
      ref.read(sessionProvider).locked ||
      ref.read(openingProvider).phase == OpeningPhase.playing;

  Widget _app({required Widget home}) => MaterialApp(
    title: 'Selenya',
    debugShowCheckedModeBanner: false,
    theme: designTheme(_brightness),
    home: home,
  );

  /// The opening lies over whatever loads behind it, which stays unseen.
  @override
  Widget build(BuildContext context) {
    final playing = ref.watch(
      openingProvider.select((state) => state.phase == OpeningPhase.playing),
    );
    final app = _content(context, playing: playing);
    return Directionality(
      textDirection: ui.TextDirection.ltr,
      child: Stack(
        fit: StackFit.expand,
        children: [
          app,
          if (playing)
            Localizations(
              locale: const Locale('en', 'US'),
              // At once, so the first frame has the groove.
              delegates: const [
                DefaultMaterialLocalizations.delegate,
                DefaultWidgetsLocalizations.delegate,
              ],
              child: Theme(
                data: designTheme(_brightness),
                child: Opening(
                  style: _opening,
                  onDone: (skipped) => ref
                      .read(openingProvider.notifier)
                      .played(
                        plain:
                            skipped ||
                            _opening == OpeningStyle.plain ||
                            Motion.reduced(context),
                      ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _content(BuildContext context, {required bool playing}) {
    ref.listen(movingDataProvider, (_, moving) {
      if (moving) ref.read(openingProvider.notifier).skip();
    });
    ref.listen(startupProvider, (_, startup) {
      if (startup.hasError) ref.read(openingProvider.notifier).skip();
      if (startup.isLoading || startup.hasError) return;
      _haptics ??= ref.listenManual(
        hapticLevelProvider,
        (_, level) => Haptics.level = level,
        fireImmediately: true,
      );
      _opening ??= ref.read(openingProvider.notifier).style();
      ref.read(reminderRunnerProvider).start();
      // Not before: the settings must stay closed until the data has moved.
      _pin ??= ref.listenManual(pinSetProvider, (_, set) {
        unawaited(ref.read(deviceProvider).hidePages(hide: set));
        // Summary fills the widget, but may not be drawn for a while.
        if (set) unawaited(_emptyWidget());
      }, fireImmediately: true);
      _appearance ??= ref.listenManual(
        appearanceProvider,
        (_, _) => didChangePlatformBrightness(),
      );
      didChangePlatformBrightness();
    });
    final startup = ref.watch(startupProvider);
    if (startup.isLoading) {
      return _app(
        home: ref.watch(movingDataProvider)
            ? const LoadingPage(
                label: 'Moving your data to the new version',
                visible: true,
              )
            : playing
            ? const PageBackground(child: SizedBox())
            : const LoadingPage(label: 'Loading Selenya'),
      );
    }
    if (startup.error case final error?) {
      return _app(
        home: StartupErrorScreen(
          error: error,
          onRetry: () => ref
            ..invalidate(storeProvider)
            ..invalidate(startupProvider),
          onLeaveOut: (records) {
            ref.read(leaveOutProvider.notifier).accept(records);
            ref
              ..invalidate(storeProvider)
              ..invalidate(startupProvider);
          },
        ),
      );
    }
    return MaterialApp.router(
      title: 'Selenya',
      debugShowCheckedModeBanner: false,
      theme: designTheme(_brightness),
      localizationsDelegates: [
        WeekStartLocalizations(weekStart(context)),
        ...GlobalMaterialLocalizations.delegates,
      ],
      supportedLocales: _locales,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        // Dates written without a locale follow the reader's kind of English.
        Intl.defaultLocale = Localizations.localeOf(context).toString();
        return _LockGate(child: child!);
      },
    );
  }
}

/// Puts the lock over the app. The pages stay alive behind it, unseen and
/// unreachable, so an unfinished entry is still there after unlocking.
class _LockGate extends ConsumerWidget {
  const _LockGate({required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final locked = ref.watch(
      sessionProvider.select((session) => session.locked),
    );
    final phase = ref.watch(openingProvider.select((state) => state.phase));
    final playing = phase == OpeningPhase.playing;
    final unseen = locked || playing;
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: unseen,
          child: TickerMode(
            enabled: !unseen,
            child: ExcludeFocus(
              excluding: unseen,
              child: _FadeIn(
                starts: phase == OpeningPhase.fading && !locked,
                onEnd: () => ref.read(openingProvider.notifier).finished(),
                child: child,
              ),
            ),
          ),
        ),
        // Its own messenger, or a note from the pages behind would show here.
        if (locked && !playing) const ScaffoldMessenger(child: PinLockScreen()),
      ],
    );
  }
}

/// Fades [child] in once [starts] is true.
class _FadeIn extends StatefulWidget {
  const _FadeIn({
    required this.starts,
    required this.onEnd,
    required this.child,
  });
  final bool starts;
  final VoidCallback onEnd;
  final Widget child;

  @override
  State<_FadeIn> createState() => _FadeInState();
}

class _FadeInState extends State<_FadeIn> with SingleTickerProviderStateMixin {
  late final _fade = AnimationController(
    vsync: this,
    // With less motion a fade still plays at this length.
    animationBehavior: AnimationBehavior.preserve,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );

  @override
  void didUpdateWidget(_FadeIn old) {
    super.didUpdateWidget(old);
    if (widget.starts && !old.starts) {
      _fade.forward(from: 0).whenCompleteOrCancel(() {
        if (mounted) widget.onEnd();
      });
    }
  }

  @override
  void dispose() {
    _fade.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FadeTransition(opacity: _fade, child: widget.child);
}
