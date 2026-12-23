import Flutter
import UIKit

class SceneDelegate: FlutterSceneDelegate {
  /// Set from Dart while a PIN is on.
  static var hidesPages = false

  private var cover: UIView?

  /// iOS takes the app switcher's picture after this, so the page is covered first.
  override func sceneWillResignActive(_ scene: UIScene) {
    super.sceneWillResignActive(scene)
    guard SceneDelegate.hidesPages, cover == nil, let window else { return }
    let view = UIView(frame: window.bounds)
    view.autoresizingMask = [.flexibleWidth, .flexibleHeight]
    view.backgroundColor = UIColor(red: 0.984, green: 0.969, blue: 0.941, alpha: 1)
    window.addSubview(view)
    cover = view
  }

  override func sceneDidBecomeActive(_ scene: UIScene) {
    super.sceneDidBecomeActive(scene)
    cover?.removeFromSuperview()
    cover = nil
  }
}
