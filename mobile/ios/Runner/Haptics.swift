import CoreHaptics
import Flutter
import UIKit

/// Plays the effects that haptics.dart describes. The values live there. Each
/// effect is one pattern, so its timing is exact.
final class Haptics {
  private static let shared = Haptics()
  private var engine: CHHapticEngine?
  private var player: CHHapticPatternPlayer?
  private let supported = CHHapticEngine.capabilitiesForHardware().supportsHaptics

  static func register(messenger: FlutterBinaryMessenger) {
    let channel = FlutterMethodChannel(
      name: "app.lunara.mobile/haptics", binaryMessenger: messenger)
    channel.setMethodCallHandler { call, result in
      switch call.method {
      case "prepare":
        // Answered when the engine runs, so the opening can wait for it.
        return shared.prepare { DispatchQueue.main.async { result(nil) } }
      case "stop":
        try? shared.player?.stop(atTime: CHHapticTimeImmediate)
      case "play":
        shared.play(call.arguments as? [String: Any] ?? [:])
      default:
        return result(FlutterMethodNotImplemented)
      }
      result(nil)
    }
  }

  private func prepare(_ done: (() -> Void)? = nil) {
    guard supported else {
      done?()
      return
    }
    if engine == nil {
      engine = try? CHHapticEngine()
      engine?.playsHapticsOnly = true
      // Stops the engine when nothing plays for a while. Every effect starts
      // it again, also after a call or a time in the background.
      engine?.isAutoShutdownEnabled = true
      // After a server error every player is dead. The next effect makes one.
      engine?.resetHandler = { [weak self] in
        DispatchQueue.main.async { self?.player = nil }
      }
    }
    guard let engine else {
      done?()
      return
    }
    engine.start { _ in done?() }
  }

  private func play(_ effect: [String: Any]) {
    if let system = effect["system"] as? String {
      UINotificationFeedbackGenerator().notificationOccurred(system == "error" ? .error : .warning)
      return
    }
    guard supported else { return }
    do {
      if engine == nil { prepare() }
      guard let engine else { return fallBack(effect) }
      try engine.start()
      let player = try engine.makePlayer(with: Haptics.pattern(effect))
      try player.start(atTime: CHHapticTimeImmediate)
      self.player = player
    } catch {
      fallBack(effect)
    }
  }

  static func pattern(_ effect: [String: Any]) throws -> CHHapticPattern {
    let touches = effect["touches"] as? [[String: Double]] ?? []
    let events = touches.map { touch -> CHHapticEvent in
      let parameters = [
        CHHapticEventParameter(
          parameterID: .hapticIntensity, value: Float(touch["intensity"] ?? 0)),
        CHHapticEventParameter(
          parameterID: .hapticSharpness, value: Float(touch["sharpness"] ?? 0)),
      ]
      let at = touch["at"] ?? 0
      let length = touch["length"] ?? 0
      return length > 0
        ? CHHapticEvent(
          eventType: .hapticContinuous, parameters: parameters, relativeTime: at, duration: length)
        : CHHapticEvent(eventType: .hapticTransient, parameters: parameters, relativeTime: at)
    }
    let points = (effect["fade"] as? [[Double]] ?? []).filter { $0.count == 2 }.map {
      CHHapticParameterCurve.ControlPoint(relativeTime: $0[0], value: Float($0[1]))
    }
    let curves =
      points.isEmpty
      ? []
      : [
        CHHapticParameterCurve(
          parameterID: .hapticIntensityControl, controlPoints: points, relativeTime: 0)
      ]
    return try CHHapticPattern(events: events, parameterCurves: curves)
  }

  /// The standard generators, when Core Haptics does not start.
  private func fallBack(_ effect: [String: Any]) {
    switch effect["fallback"] as? String {
    case "tick": UISelectionFeedbackGenerator().selectionChanged()
    case "click": UIImpactFeedbackGenerator(style: .medium).impactOccurred()
    case "heavy": UIImpactFeedbackGenerator(style: .heavy).impactOccurred()
    case "doubleClick": UINotificationFeedbackGenerator().notificationOccurred(.success)
    default: break
    }
  }
}
