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
      FlutterMethodChannel(
        name: "app.lunara.mobile/device", binaryMessenger: registrar.messenger()
      ).setMethodCallHandler { call, result in
        call.method == "timeZone"
          ? result(TimeZone.current.identifier) : result(FlutterMethodNotImplemented)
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
