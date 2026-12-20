import Foundation

/// The app, widget extension and Mac companion have different product IDs
/// but use the same base identifier for shared data and diagnostics.
enum LumiConfiguration {
    static let bundleID = Bundle.main.object(forInfoDictionaryKey: "LumiBundleID") as? String
        ?? "com.example.lumi"

    static let sharedDefaults = UserDefaults(suiteName: "group.\(bundleID)")
}
