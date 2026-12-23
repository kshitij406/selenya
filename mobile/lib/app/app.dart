import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:material_ui/material_ui.dart';

import '../ui/components/basics.dart';
import '../ui/components/startup_error.dart';
import '../ui/screens/pin_lock.dart';
import '../ui/theme.dart';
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

  @override
  void initState() {
    super.initState();
    AppColors.brightness = _phoneBrightness;
    WidgetsBinding.instance.addObserver(this);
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
      case AppLifecycleState.resumed:
        ref.invalidate(todayProvider);
      case AppLifecycleState.inactive || AppLifecycleState.detached:
    }
  }

  static Brightness get _phoneBrightness =>
      WidgetsBinding.instance.platformDispatcher.platformBrightness;

  /// Pages that read [AppColors] do not depend on the theme, so everything is
  /// drawn again. What the user has typed stays.
  @override
  void didChangePlatformBrightness() {
    final brightness = _appearance?.read() ?? _phoneBrightness;
    if (brightness == AppColors.brightness) return;
    AppColors.brightness = brightness;
    void redraw(Element element) {
      element
        ..markNeedsBuild()
        ..visitChildren(redraw);
    }

    redraw(context as Element);
  }

  /// Back must not reach the pages behind the lock.
  @override
  Future<bool> didPopRoute() async => ref.read(sessionProvider).locked;

  Widget _app({required Widget home}) => MaterialApp(
    title: 'Selenya',
    debugShowCheckedModeBanner: false,
    theme: designTheme(AppColors.brightness),
    home: home,
  );

  @override
  Widget build(BuildContext context) {
    ref.listen(startupProvider, (_, startup) {
      if (startup.isLoading || startup.hasError) return;
      ref.read(reminderRunnerProvider).start();
      // Not before: the settings must stay closed until the data has moved.
      _pin ??= ref.listenManual(
        pinSetProvider,
        (_, set) => unawaited(ref.read(deviceProvider).hidePages(hide: set)),
        fireImmediately: true,
      );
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
      theme: designTheme(AppColors.brightness),
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      supportedLocales: _locales,
      routerConfig: ref.watch(routerProvider),
      builder: (context, child) {
        // Dates written without a locale follow the reader's kind of English.
        Intl.defaultLocale = Localizations.localeOf(context).toString();
        return AnnotatedRegion<SystemUiOverlayStyle>(
          value: appSystemUi,
          child: _LockGate(child: child!),
        );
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
    return Stack(
      fit: StackFit.expand,
      children: [
        Offstage(
          offstage: locked,
          child: TickerMode(
            enabled: !locked,
            child: ExcludeFocus(excluding: locked, child: child),
          ),
        ),
        // Its own messenger, or a note from the pages behind would show here.
        if (locked) const ScaffoldMessenger(child: PinLockScreen()),
      ],
    );
  }
}
