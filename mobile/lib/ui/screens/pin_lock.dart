import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/crypto.dart';
import '../../domain/setting_keys.dart';
import '../design/card.dart';
import '../design/day_strip.dart';
import '../design/glyphs.dart';
import '../design/haptics.dart';
import '../design/mark.dart';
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

class _PinLockScreenState extends ConsumerState<PinLockScreen>
    with SingleTickerProviderStateMixin {
  late final _shake = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 350),
  );
  String _entered = '';
  int _failCount = 0;
  int _lockUntil = 0;
  bool _checking = false;
  bool _authBusy = false;
  String? _authError;
  String _biometricKind = 'none';
  Timer? _ticker;
  AppLifecycleListener? _resume;

  int get _now => ref.read(clockProvider)().millisecondsSinceEpoch;
  int get _waitSeconds => math.max(0, ((_lockUntil - _now) / 1000).ceil());

  @override
  void initState() {
    super.initState();
    final settings = ref.read(settingsProvider).value ?? const {};
    _failCount = int.tryParse(settings[SK.pinFailCount] ?? '') ?? 0;
    _setLockUntil(int.tryParse(settings[SK.pinLockUntil] ?? '') ?? 0);
    if (settings[SK.biometricLock] == '1') _offerWhenActive();
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _resume?.dispose();
    _shake.dispose();
    super.dispose();
  }

  void _setLockUntil(int value) {
    _lockUntil = value;
    _ticker?.cancel();
    if (_waitSeconds == 0) return;
    _ticker = Timer.periodic(const Duration(seconds: 1), (timer) {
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
    if (_waitSeconds > 0) {
      _refuse();
      return;
    }
    setState(() => _entered += digit);
    if (_entered.length < 4) return;
    _checking = true;
    final store = ref.read(storeProvider);
    final salt = await store.setting(SK.pinSalt);
    final hash = await store.setting(SK.pinHash);
    final correct =
        salt != null && hash != null && await hashPin(_entered, salt) == hash;
    if (correct) {
      await store.removeSetting(SK.pinFailCount);
      await store.removeSetting(SK.pinLockUntil);
      if (mounted) ref.read(sessionProvider.notifier).unlock();
      return;
    }
    _failCount++;
    await store.setSetting(SK.pinFailCount, '$_failCount');
    if (_failCount >= 5) {
      final seconds = math.min(30 * math.pow(2, _failCount - 5), 300).toInt();
      final until = _now + seconds * 1000;
      await store.setSetting(SK.pinLockUntil, '$until');
      _setLockUntil(until);
    }
    if (!mounted) return;
    _refuse();
    setState(() {
      _entered = '';
      _checking = false;
    });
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
          child: LayoutBuilder(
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
                      16,
                      math.max(16, (short ? 24 : 74) - statusBar),
                      16,
                      short ? 16 : 64,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      spacing: short ? 16 : 24,
                      children: [
                        _header(context, short),
                        _keypad(size, across, short ? 10 : 14),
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
      SelenyaMark(size: short ? 64 : 96),
      const SizedBox(height: 16),
      Semantics(
        header: true,
        child: Text(
          'Enter your PIN',
          textAlign: TextAlign.center,
          // Larger would push the digits off a small phone.
          textScaler: MediaQuery.textScalerOf(context)
              .clamp(maxScaleFactor: 1.5),
          style: TypeScale.cardTitle.copyWith(fontSize: 24, height: 1.25),
        ),
      ),
      const SizedBox(height: 20),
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

  Widget _error(BuildContext context, String text) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Semantics(
      liveRegion: true,
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 8,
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
        padding: EdgeInsets.all(digit ? 4 : 0),
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          color: digit ? p.card : null,
        ),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            label,
            style:
                (digit
                        ? TypeScale.number(34)
                        : TypeScale.small.copyWith(fontWeight: FontWeight.w600))
                    .copyWith(color: onTap == null ? p.soft : p.ink),
          ),
        ),
      ),
    );
  }
}
