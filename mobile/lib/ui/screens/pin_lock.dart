import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/crypto.dart';
import '../../domain/setting_keys.dart';
import '../design/buttons.dart';
import '../design/card.dart';
import '../design/day_strip.dart';
import '../design/glyphs.dart';
import '../design/haptics.dart';
import '../design/mark.dart';
import '../design/opening.dart';
import '../design/tappable.dart';
import '../design/tokens.dart';

const _delete = 'Delete';

/// Covers the app until the PIN is entered. From the fifth wrong PIN in a row
/// each attempt starts a wait of 30 seconds, doubling up to 5 minutes.
class PinLockScreen extends ConsumerStatefulWidget {
  const PinLockScreen({super.key});
  @override
  ConsumerState<PinLockScreen> createState() => _PinLockScreenState();
}

enum _Page { pin, help, erase, eraseLast }

class _PinLockScreenState extends ConsumerState<PinLockScreen>
    with SingleTickerProviderStateMixin {
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );
  _Page _page = _Page.pin;
  bool _erasing = false;
  bool _eraseFailed = false;
  bool _biometricsOn = false;
  String _entered = '';
  int _failCount = 0;

  /// Both count from when the phone was switched on, so the wait does not move
  /// with the phone's clock.
  int _waitEnds = 0;
  int _uptime = 0;
  late final Future<void> _waitRead;
  bool _checking = false;
  bool _authBusy = false;
  String? _authError;
  String _biometricKind = 'none';
  Timer? _ticker;
  AppLifecycleListener? _resume;

  int get _waitSeconds => math.max(0, ((_waitEnds - _uptime) / 1000).ceil());

  /// Used when the phone does not answer. It starts again with the app, so a
  /// wait can only get longer.
  static final _sinceStart = Stopwatch()..start();

  Future<void> _readUptime() async {
    try {
      _uptime = (await ref.read(deviceProvider).uptime()).inMilliseconds;
    } on Object {
      _uptime = _sinceStart.elapsedMilliseconds;
    }
  }

  static const _longestWait = 300;

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider).value ?? const {};
    _failCount = int.tryParse(settings[SK.pinFailCount] ?? '') ?? 0;
    _waitRead = _readWait(settings);
    _biometricsOn = settings[SK.biometricLock] == '1';
    if (_biometricsOn) _offerWhenActive();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _resume?.dispose();
    _shake.dispose();
    super.dispose();
  }

  /// Goes on with a wait from before. When the phone was restarted in between,
  /// nobody can tell how long that took, so the wait starts again.
  Future<void> _readWait(Map<String, String> settings) async {
    final saved = settings[SK.pinLockWait]?.split(':').map(int.tryParse);
    var start = 0, seconds = 0;
    if (saved?.toList() case [final int from, final int length]) {
      (start, seconds) = (from, length);
    } else if (int.tryParse(settings[SK.pinLockUntil] ?? '')
        case final until?) {
      final now = ref.read(clockProvider)().millisecondsSinceEpoch;
      start = -1;
      seconds = ((until - now) / 1000).ceil();
    }
    seconds = seconds.clamp(0, _longestWait);
    if (seconds == 0) return;
    await _readUptime();
    if (!mounted) return;
    if (start >= 0 && start <= _uptime) {
      _count(start + seconds * 1000);
    } else {
      final from = _uptime;
      _count(from + seconds * 1000);
      await _saveWait(from, seconds).onError<Object>((_, _) {});
    }
  }

  Future<void> _saveWait(int start, int seconds) async {
    final store = ref.read(storeProvider);
    await store.setSetting(SK.pinLockWait, '$start:$seconds');
    await store.removeSetting(SK.pinLockUntil);
  }

  void _count(int ends) {
    _waitEnds = ends;
    _ticker?.cancel();
    if (_waitSeconds == 0) return;
    setState(() {});
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) async {
      await _readUptime();
      if (!mounted) return;
      if (_waitSeconds == 0) timer.cancel();
      setState(() {});
    });
  }

  /// This screen can be built while the app is still coming back to the front,
  /// and an iPhone refuses to show Face ID before it is there.
  void _offerWhenActive() {
    final state = WidgetsBinding.instance.lifecycleState;
    if (state == null || state == AppLifecycleState.resumed) {
      unawaited(_offerBiometrics());
      return;
    }
    _resume = AppLifecycleListener(
      onResume: () {
        _resume?.dispose();
        _resume = null;
        unawaited(_offerBiometrics());
      },
    );
  }

  Future<void> _offerBiometrics() async {
    final status = await ref.read(biometricsProvider).status();
    if (!mounted || !status.usable) return;
    setState(() => _biometricKind = status.kind);
    await _unlockWithBiometrics();
  }

  Future<void> _unlockWithBiometrics() async {
    setState(() {
      _authBusy = true;
      _authError = null;
    });
    final result = await ref
        .read(biometricsProvider)
        .authenticate('Unlock your private Selenya data');
    if (!mounted) return;
    if (result.authenticated) {
      ref.read(sessionProvider.notifier).unlock();
      return;
    }
    setState(() {
      _authBusy = false;
      if (result.errorCode != null && result.errorCode != 'USER_CANCELLED') {
        _authError = 'Biometric unlock was unavailable. Use your PIN.';
      }
    });
  }

  void _refuse() {
    Haptics.wrongPin(context);
    if (!Motion.reduced(context)) unawaited(_shake.forward(from: 0));
  }

  Future<void> _press(String digit) async {
    if (_checking) return;
    if (_failCount >= 5) await _waitRead;
    if (!mounted) return;
    if (_waitSeconds > 0) {
      _refuse();
      return;
    }
    setState(() => _entered += digit);
    if (_entered.length < 4) return;
    _checking = true;
    try {
      await _check(_entered);
    } on Object {
      // Storage did not answer. The PIN may be right, so nothing is counted.
      if (mounted) {
        setState(() => _authError = 'That did not work. Please try again.');
      }
    } finally {
      _checking = false;
      if (mounted) setState(() => _entered = '');
    }
  }

  Future<void> _check(String pin) async {
    final store = ref.read(storeProvider);
    final salt = await store.setting(SK.pinSalt);
    final hash = await store.setting(SK.pinHash);
    final correct =
        salt != null && hash != null && await hashPin(pin, salt) == hash;
    if (correct) {
      await store.removeSetting(SK.pinFailCount);
      await store.removeSetting(SK.pinLockUntil);
      await store.removeSetting(SK.pinLockWait);
      if (mounted) ref.read(sessionProvider.notifier).unlock();
      return;
    }
    _failCount++;
    await store.setSetting(SK.pinFailCount, '$_failCount');
    if (_failCount >= 5) {
      final seconds = math
          .min(30 * math.pow(2, _failCount - 5), _longestWait)
          .toInt();
      await _readUptime();
      final from = _uptime;
      await _saveWait(from, seconds);
      if (mounted) _count(from + seconds * 1000);
    }
    if (mounted) _refuse();
  }

  void _show(_Page page) => setState(() {
    _page = page;
    _entered = '';
    _eraseFailed = false;
  });

  Future<void> _eraseThisPhone() async {
    if (_erasing) return;
    setState(() => _erasing = true);
    try {
      await eraseThisPhone(ref);
    } on Object {
      if (mounted) {
        setState(() {
          _erasing = false;
          _eraseFailed = true;
        });
      }
    }
  }

  void _erase() {
    if (_entered.isEmpty || _checking) return;
    setState(() => _entered = _entered.substring(0, _entered.length - 1));
  }

  String get _biometricName {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    return switch (_biometricKind) {
      'face' when ios => 'Face ID',
      'fingerprint' => ios ? 'Touch ID' : 'Fingerprint',
      _ when ios => 'Biometric unlock',
      _ => 'Fingerprint or face',
    };
  }

  @override
  Widget build(BuildContext context) {
    final statusBar = MediaQuery.viewPaddingOf(context).top;
    // Neutral on purpose: no category colour and nothing about the person.
    return Scaffold(
      body: PageBackground(
        plain: true,
        child: SafeArea(
          child: _page != _Page.pin
              ? _help(context)
              : LayoutBuilder(
                  builder: (context, box) {
                    final short = box.maxHeight < 720;
                    final across = short ? 14.0 : 22.0;
                    final size = math
                        .min(
                          (box.maxWidth - 32 - 2 * across) / 3,
                          (box.maxHeight - (short ? 250 : 360)) / 4,
                        )
                        .clamp(60.0, 84.0);
                    return SingleChildScrollView(
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          minWidth: box.maxWidth,
                          minHeight: box.maxHeight,
                        ),
                        child: Padding(
                          padding: EdgeInsets.fromLTRB(
                            Space.s16,
                            math.max(
                              Space.s16,
                              (short ? Space.s24 : 74) - statusBar,
                            ),
                            Space.s16,
                            short ? Space.s16 : Space.s48,
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            spacing: short ? Space.s16 : Space.s24,
                            children: [
                              _header(context, short),
                              _keypad(size, across, short ? 10 : 14),
                              PillButton(
                                'Can’t unlock?',
                                look: ButtonLook.plain,
                                small: true,
                                onTap: () => _show(_Page.help),
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _header(BuildContext context, bool short) => Column(
    children: [
      OpeningPlace.mark(child: SelenyaMark(size: short ? 64 : 96)),
      const SizedBox(height: Space.s16),
      Semantics(
        header: true,
        child: Text(
          'Enter your PIN',
          textAlign: TextAlign.center,
          // Larger would push the digits off a small phone.
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.5),
          style: TypeScale.section,
        ),
      ),
      const SizedBox(height: Space.s16),
      AnimatedBuilder(
        animation: _shake,
        builder: (context, child) => Transform.translate(
          offset: Offset(
            math.sin(_shake.value * math.pi * 6) * 8 * (1 - _shake.value),
            0,
          ),
          child: child,
        ),
        child: CodePetals(filled: _entered.length, of: 4),
      ),
      if (_authError case final error?) _error(context, error),
      if (_waitSeconds > 0)
        _error(context, 'Too many attempts. Try again in ${_waitSeconds}s.'),
    ],
  );

  /// Three plain pages. The pages behind the lock own the dialogs, so none can
  /// be shown here. The red button never lies where the last one was.
  Widget _help(BuildContext context) {
    final ios = defaultTargetPlatform == TargetPlatform.iOS;
    final name = _biometricKind != 'none'
        ? _biometricName
        : ios
        ? 'Face ID or Touch ID'
        : 'fingerprint or face unlock';
    Widget back(String label, _Page page) => PillButton(
      label,
      look: ButtonLook.dark,
      onTap: _erasing ? null : () => _show(page),
    );
    final (title, children) = switch (_page) {
      _Page.erase => (
        'Erase Selenya on this phone?',
        [
          const Text(
            'All your entries, settings and the PIN are deleted from this '
            'phone. Without a backup they cannot be brought back, by you or by '
            'anyone else.',
          ),
          const Text(
            'Copies on a backup server are not deleted. To open one you need '
            'its recovery code.',
          ),
          // Last here and first on the next page, where "Keep my data" takes
          // its place. So a double tap never erases.
          back('Keep my data', _Page.pin),
          PillButton(
            'Continue to erase',
            look: ButtonLook.plain,
            onTap: () => _show(_Page.eraseLast),
          ),
        ],
      ),
      _Page.eraseLast => (
        'Are you sure? This cannot be undone',
        [
          const Text(
            'Do you have a backup file or a recovery code? If not, everything '
            'you logged is gone after this.',
          ),
          if (_eraseFailed)
            _error(context, 'Your data could not be erased. Please try again.'),
          PillButton(
            _erasing ? 'Erasing…' : 'Erase everything now',
            look: ButtonLook.plain,
            glyph: Glyphs.delete,
            onTap: _erasing ? null : _eraseThisPhone,
          ),
          back('Keep my data', _Page.pin),
        ],
      ),
      _ => (
        'Can’t unlock?',
        [
          DesignCard(
            title: 'Use $name',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s12,
              children: [
                Text(
                  _biometricKind != 'none'
                      ? 'You turned this on, so it opens Selenya without the '
                            'PIN.'
                      : _biometricsOn
                      ? 'You turned this on, but the phone does not offer it '
                            'now. Check in the phone’s settings that it is set '
                            'up, then open Selenya again.'
                      : 'This is not turned on for Selenya. It can only be '
                            'turned on inside the app, so it cannot help now.',
                ),
                if (_biometricKind != 'none')
                  PillButton(
                    'Try $_biometricName',
                    look: ButtonLook.dark,
                    onTap: _authBusy ? null : _unlockWithBiometrics,
                  ),
                if (_authError case final error?) _error(context, error),
              ],
            ),
          ),
          DesignCard(
            title: 'If you forgot the PIN',
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: Space.s12,
              children: [
                const Text(
                  'A PIN cannot be recovered. You can erase Selenya on this '
                  'phone, set it up again and restore a backup in You, under '
                  'Backup and export. You need a file you exported, or the '
                  'recovery code of a cloud backup.',
                ),
                PillButton(
                  'Erase Selenya on this phone',
                  look: ButtonLook.plain,
                  onTap: () => _show(_Page.erase),
                ),
              ],
            ),
          ),
          back('Back to the PIN', _Page.pin),
        ],
      ),
    };
    return Center(
      child: SingleChildScrollView(
        key: ValueKey(_page),
        padding: const EdgeInsets.symmetric(
          horizontal: Space.s16,
          vertical: Space.s24,
        ),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 520),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: Space.s16,
            children: [
              Semantics(
                header: true,
                child: Text(title, style: TypeScale.section),
              ),
              ...children,
            ],
          ),
        ),
      ),
    );
  }

  Widget _error(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: Space.s16),
    child: Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: Space.s8,
        children: [
          GlyphIcon(Glyphs.warning, color: Palette.of(context).ink),
          Flexible(child: Text(text, style: TypeScale.small)),
        ],
      ),
    ),
  );

  Widget _keypad(double size, double across, double down) =>
      MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.6,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: down,
          children: [
            for (final row in const [
              ['1', '2', '3'],
              ['4', '5', '6'],
              ['7', '8', '9'],
              ['', '0', _delete],
            ])
              Row(
                mainAxisSize: MainAxisSize.min,
                spacing: across,
                children: [
                  for (final key in row)
                    switch (key) {
                      '' when _biometricKind != 'none' => _Key(
                        _authBusy ? 'Checking…' : _biometricName,
                        size: size,
                        onTap: _authBusy ? null : _unlockWithBiometrics,
                      ),
                      '' => SizedBox.square(dimension: size),
                      _delete => _Key(key, size: size, onTap: _erase),
                      _ => _Key(
                        key,
                        size: size,
                        digit: true,
                        onTap: () => _press(key),
                      ),
                    },
                ],
              ),
          ],
        ),
      );
}

/// A round button for a digit, or a bare word beside the zero.
class _Key extends StatelessWidget {
  const _Key(
    this.label, {
    required this.size,
    required this.onTap,
    this.digit = false,
  });
  final String label;
  final double size;
  final VoidCallback? onTap;
  final bool digit;

  @override
  Widget build(BuildContext context) {
    final p = Palette.of(context);
    return Tappable(
      label: label,
      onTap: onTap,
      scale: 0.96,
      focusRadius: size,
      child: Container(
        width: size,
        height: size,
        alignment: Alignment.center,
        padding: EdgeInsets.all(digit ? Space.s4 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: digit ? p.card : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style: (digit ? TypeScale.number(34) : TypeScale.smallStrong)
                .copyWith(color: onTap == null ? p.soft : p.ink),
          ),
        ),
      ),
    );
  }
}
