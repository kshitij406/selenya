import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/providers.dart';
import '../../data/crypto.dart';
import '../../domain/setting_keys.dart';
import '../components/basics.dart';
import '../theme.dart';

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

  Future<void> _press(String digit) async {
    if (_checking) return;
    if (_waitSeconds > 0) {
      unawaited(_shake.forward(from: 0));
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
    unawaited(_shake.forward(from: 0));
    setState(() {
      _entered = '';
      _checking = false;
    });
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    body: PaperBackground(
      child: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(vertical: 24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              spacing: 28,
              children: [
                Semantics(
                  header: true,
                  child: Text(
                    'Enter PIN',
                    style: AppText.display(22, weight: 800),
                  ),
                ),
                Semantics(
                  label: '${_entered.length} of 4 digits entered',
                  liveRegion: true,
                  child: AnimatedBuilder(
                    animation: _shake,
                    builder: (context, child) => Transform.translate(
                      offset: Offset(
                        math.sin(_shake.value * math.pi * 6) *
                            8 *
                            (1 - _shake.value),
                        0,
                      ),
                      child: child,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 12,
                      children: [
                        for (var i = 0; i < 4; i++)
                          AnimatedContainer(
                            duration: const Duration(milliseconds: 180),
                            width: 12,
                            height: 12,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: i < _entered.length
                                  ? AppColors.rose500
                                  : null,
                              border: Border.all(
                                color: AppColors.rose500,
                                width: 1.5,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
                if (_biometricKind != 'none')
                  AppChip(
                    _authBusy
                        ? 'Checking…'
                        : _biometricKind == 'face'
                        ? 'Unlock with Face ID'
                        : 'Unlock with biometrics',
                    selected: false,
                    onTap: _authBusy ? null : _unlockWithBiometrics,
                  ),
                if (_authError case final error?) _error(error),
                if (_waitSeconds > 0)
                  _error('Too many attempts. Try again in ${_waitSeconds}s.'),
                MediaQuery.withClampedTextScaling(
                  maxScaleFactor: 1.6,
                  child: Column(
                    spacing: 14,
                    children: [
                      for (final row in const [
                        ['1', '2', '3'],
                        ['4', '5', '6'],
                        ['7', '8', '9'],
                        ['', '0', '⌫'],
                      ])
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 14,
                          children: [for (final key in row) _key(key)],
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    ),
  );

  Widget _error(String text) => Semantics(
    liveRegion: true,
    child: Text(
      text,
      textAlign: TextAlign.center,
      style: AppText.sans(11, color: AppColors.red500, height: 1.45),
    ),
  );

  Widget _key(String key) => key.isEmpty
      ? const SizedBox(width: 70, height: 70)
      : Pressable(
          label: key == '⌫' ? 'Delete' : key,
          excludeChildSemantics: true,
          scale: 0.94,
          onTap: () => key == '⌫'
              ? setState(() {
                  if (_entered.isNotEmpty && !_checking) {
                    _entered = _entered.substring(0, _entered.length - 1);
                  }
                })
              : _press(key),
          child: Container(
            width: 70,
            height: 70,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: AppColors.surfaceRaised,
              border: Border.all(color: AppColors.lineSoft),
              boxShadow: const [
                BoxShadow(
                  color: Color(0x0D4B2D32),
                  offset: Offset(0, 8),
                  blurRadius: 20,
                ),
              ],
            ),
            child: Text(key, style: AppText.display(25, tracking: 0)),
          ),
        );
}
