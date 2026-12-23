import Flutter
import UIKit

public final class DynamicAppIconPlugin: NSObject, FlutterPlugin {
    public static func register(with registrar: FlutterPluginRegistrar) {
        let channel = FlutterMethodChannel(
            name: "com.finvoras/dynamic_app_icon", binaryMessenger: registrar.messenger())
        registrar.addMethodCallDelegate(DynamicAppIconPlugin(), channel: channel)
    }

    public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
        let app = UIApplication.shared
        let key = UIDevice.current.userInterfaceIdiom == .pad ? "CFBundleIcons~ipad" : "CFBundleIcons"
        let plist = Bundle.main.infoDictionary ?? [:]
        let icons = (plist[key] ?? plist["CFBundleIcons"]) as? [String: Any]
        let alternatives = icons?["CFBundleAlternateIcons"] as? [String: Any] ?? [:]
        let supported = app.supportsAlternateIcons && !alternatives.isEmpty
        switch call.method {
        case "isSupported":
            result(supported)
        case "current":
            result(app.alternateIconName)
        case "setIcon":
            guard supported else {
                result(FlutterError(code: "unsupported", message: "Alternate icons unavailable", details: nil))
                return
            }
            let name = call.arguments as? String
            if let name, alternatives[name] == nil {
                result(FlutterError(code: "unknown_icon", message: "Unknown icon: \(name)", details: nil))
                return
            }
            guard name != app.alternateIconName else { result(nil); return }
            app.setAlternateIconName(name) { error in
                if let error {
                    result(FlutterError(code: "launcher", message: error.localizedDescription, details: nil))
                } else {
                    result(nil)
                }
            }
        default:
            result(FlutterMethodNotImplemented)
        }
    }
}
