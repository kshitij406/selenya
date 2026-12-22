import Flutter
import LocalAuthentication

/// App unlock with Face ID or Touch ID. Port of the biometrics part of
/// app/ios/App/App/LunaraNativePlugin.swift.
enum Biometrics {
  private static let policy = LAPolicy.deviceOwnerAuthenticationWithBiometrics

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "app.lunara.mobile/biometrics", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "status":
        result(status())
      case "authenticate":
        let reason = (call.arguments as? [String: Any])?["reason"] as? String
        guard let reason = reason?.trimmingCharacters(in: .whitespaces), !reason.isEmpty else {
          return result(
            FlutterError(code: "INVALID_ARGUMENT", message: "A reason is required.", details: nil))
        }
        authenticate(reason, result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static func status() -> [String: Any] {
    let context = LAContext()
    var error: NSError?
    let ready = context.canEvaluatePolicy(policy, error: &error)
    return [
      "available": ready,
      "enrolled": ready,
      // Known only after canEvaluatePolicy.
      "kind": kind(context),
      "reason": ready ? "" : reason(error),
    ]
  }

  private static func kind(_ context: LAContext) -> String {
    switch context.biometryType {
    case .faceID: return "face"
    case .touchID: return "fingerprint"
    case .opticID: return "iris"
    default: return "none"
    }
  }

  private static func reason(_ error: NSError?) -> String {
    switch errorCode(error) {
    case "NOT_ENROLLED": return "Face ID or Touch ID is not set up on this device."
    case "LOCKED_OUT": return "Face ID or Touch ID is locked. Unlock the device with its passcode first."
    case "PASSCODE_NOT_SET": return "Set a passcode on this device first."
    default: return "Face ID or Touch ID is not available, or not allowed for Selenya in Settings."
    }
  }

  /// Answers with nil when unlocked, otherwise with a code.
  private static func authenticate(_ reason: String, _ result: @escaping FlutterResult) {
    let context = LAContext()
    context.localizedCancelTitle = "Cancel"
    // The app has its own PIN, so the system offers no other way in.
    context.localizedFallbackTitle = ""
    context.evaluatePolicy(policy, localizedReason: reason) { success, error in
      let code = success ? nil : errorCode(error as NSError?)
      DispatchQueue.main.async { result(code) }
    }
  }

  private static func errorCode(_ error: NSError?) -> String {
    switch error.flatMap({ LAError.Code(rawValue: $0.code) }) {
    case .userCancel, .appCancel, .systemCancel, .userFallback: return "USER_CANCELLED"
    case .biometryNotAvailable: return "BIOMETRIC_UNAVAILABLE"
    case .biometryNotEnrolled: return "NOT_ENROLLED"
    case .biometryLockout: return "LOCKED_OUT"
    case .passcodeNotSet: return "PASSCODE_NOT_SET"
    default: return "AUTHENTICATION_FAILED"
    }
  }
}
