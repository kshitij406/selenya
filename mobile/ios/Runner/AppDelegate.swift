import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SecureVault") {
      SecureVault.register(messenger: registrar.messenger())
      AppIcon.register(messenger: registrar.messenger())
      Biometrics.register(messenger: registrar.messenger())
      Haptics.register(messenger: registrar.messenger())
      FlutterMethodChannel(
        name: "app.lunara.mobile/device", binaryMessenger: registrar.messenger()
      ).setMethodCallHandler { call, result in
        switch call.method {
        case "uptime":
          // Counts on while the phone sleeps. Nobody can set it.
          result(Int64(clock_gettime_nsec_np(CLOCK_MONOTONIC_RAW) / 1_000_000))
        case "timeZone":
          result(TimeZone.current.identifier)
        case "hidePages":
          SceneDelegate.hidesPages = call.arguments as? Bool ?? false
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
  }
}

/// The app icon the user picked. iOS itself remembers it, so the choice is in no
/// setting, export or backup.
enum AppIcon {
  /// Names match AppIconChoice in Dart, icon sets match Assets.xcassets.
  private static let sets: [String: String?] = [
    "selenya": nil, "pride": "AppIcon-Pride", "trans": "AppIcon-Trans",
  ]

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "app.lunara.mobile/icon", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let app = UIApplication.shared
      switch call.method {
      case "current":
        guard app.supportsAlternateIcons else { return result(nil) }
        result(sets.first { $0.value == app.alternateIconName }?.key ?? "selenya")
      case "set":
        guard let name = (call.arguments as? [String: Any])?["name"] as? String,
          let set = sets[name]
        else {
          return result(FlutterError(code: "INVALID_ARGUMENT", message: "Unknown icon.", details: nil))
        }
        app.setAlternateIconName(set) { error in
          DispatchQueue.main.async {
            result(
              error == nil
                ? nil : FlutterError(code: "ICON_FAILED", message: "The icon did not change.", details: nil))
          }
        }
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }
}

/// Keychain secrets. Port of the vault in app/ios/App/App/LunaraNativePlugin.swift.
/// The service name and accessibility must not change, or existing secrets are lost.
enum SecureVault {
  private static let service = "app.lunara.mobile.vault"

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(name: "app.lunara.mobile/vault", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      let arguments = call.arguments as? [String: Any]
      let key = validatedKey(arguments?["key"] as? String)
      switch call.method {
      case "status":
        result(["available": true, "persistence": "keychain", "hardwareBacked": false])
      case "read":
        guard let key else { return result(invalidArgument) }
        read(key, result)
      case "write":
        guard let key, let data = (arguments?["value"] as? String)?.data(using: .utf8) else {
          return result(invalidArgument)
        }
        write(key, data, result)
      case "delete":
        guard let key else { return result(invalidArgument) }
        finishDelete(SecItemDelete(query(key) as CFDictionary), result)
      case "clear":
        finishDelete(SecItemDelete(query(nil) as CFDictionary), result)
      default:
        result(FlutterMethodNotImplemented)
      }
    }
  }

  private static let invalidArgument = FlutterError(
    code: "INVALID_ARGUMENT", message: "A valid key and value are required.", details: nil)

  private static func failure(_ code: String, _ status: OSStatus) -> FlutterError {
    FlutterError(code: code, message: "Keychain error \(status).", details: nil)
  }

  private static func validatedKey(_ key: String?) -> String? {
    guard let key, key.range(of: "^[A-Za-z0-9._-]{1,128}$", options: .regularExpression) != nil
    else { return nil }
    return key
  }

  private static func query(_ key: String?) -> [String: Any] {
    var query: [String: Any] = [
      kSecClass as String: kSecClassGenericPassword,
      kSecAttrService as String: service,
    ]
    if let key { query[kSecAttrAccount as String] = key }
    return query
  }

  private static func read(_ key: String, _ result: FlutterResult) {
    var request = query(key)
    request[kSecReturnData as String] = true
    request[kSecMatchLimit as String] = kSecMatchLimitOne
    var item: CFTypeRef?
    let status = SecItemCopyMatching(request as CFDictionary, &item)
    if status == errSecItemNotFound { return result(nil) }
    guard status == errSecSuccess, let data = item as? Data,
      let value = String(data: data, encoding: .utf8)
    else { return result(failure("KEYCHAIN_READ_FAILED", status)) }
    result(value)
  }

  private static func write(_ key: String, _ data: Data, _ result: FlutterResult) {
    let attributes: [String: Any] = [
      kSecValueData as String: data,
      kSecAttrAccessible as String: kSecAttrAccessibleWhenUnlockedThisDeviceOnly,
    ]
    var status = SecItemUpdate(query(key) as CFDictionary, attributes as CFDictionary)
    if status == errSecItemNotFound {
      status = SecItemAdd(
        query(key).merging(attributes) { $1 } as CFDictionary, nil)
    }
    result(status == errSecSuccess ? nil : failure("KEYCHAIN_WRITE_FAILED", status))
  }

  private static func finishDelete(_ status: OSStatus, _ result: FlutterResult) {
    let done = status == errSecSuccess || status == errSecItemNotFound
    result(done ? nil : failure("KEYCHAIN_DELETE_FAILED", status))
  }
}
