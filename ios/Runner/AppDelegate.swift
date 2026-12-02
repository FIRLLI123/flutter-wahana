import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate {
  private let prefsPrefix = "wahana_pos_session."

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    if let controller = window?.rootViewController as? FlutterViewController {
      let channel = FlutterMethodChannel(
        name: "wahana_pos/prefs",
        binaryMessenger: controller.binaryMessenger
      )
      channel.setMethodCallHandler { [weak self] call, result in
        guard let self = self else {
          result(nil)
          return
        }
        let defaults = UserDefaults.standard
        switch call.method {
        case "getAll":
          var out: [String: Any] = [:]
          for (k, v) in defaults.dictionaryRepresentation() where k.hasPrefix(self.prefsPrefix) {
            let shortKey = String(k.dropFirst(self.prefsPrefix.count))
            out[shortKey] = v
          }
          result(out)
        case "saveAll":
          if let dict = call.arguments as? [String: Any] {
            for (k, v) in dict {
              defaults.set(v, forKey: self.prefsPrefix + k)
            }
          }
          result(nil)
        case "clear":
          for k in defaults.dictionaryRepresentation().keys where k.hasPrefix(self.prefsPrefix) {
            defaults.removeObject(forKey: k)
          }
          result(nil)
        default:
          result(FlutterMethodNotImplemented)
        }
      }
    }
    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
