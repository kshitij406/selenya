import 'package:flutter/services.dart';

import 'native_services.dart';

/// The system's fingerprint or face prompt, through Biometrics.kt and
/// Biometrics.swift.
class PlatformBiometrics implements BiometricService {
  const PlatformBiometrics();
  static const _channel = MethodChannel('app.lunara.mobile/biometrics');

  @override
  Future<BiometricStatus> status() async {
    final status = (await _channel.invokeMapMethod<String, Object?>('status'))!;
    final reason = status['reason']! as String;
    return BiometricStatus(
      available: status['available']! as bool,
      enrolled: status['enrolled']! as bool,
      kind: status['kind']! as String,
      reason: reason.isEmpty ? null : reason,
    );
  }

  @override
  Future<BiometricResult> authenticate(String reason) async {
    try {
      final code = await _channel.invokeMethod<String>('authenticate', {
        'reason': reason,
      });
      return (authenticated: code == null, errorCode: code);
    } on PlatformException catch (error) {
      return (authenticated: false, errorCode: error.code);
    }
  }
}
