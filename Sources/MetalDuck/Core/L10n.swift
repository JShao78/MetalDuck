import Foundation

/// Looks up localized strings from the SPM resource bundle (`en.lproj` / `zh-Hans.lproj`).
/// Falls back to `Bundle.main` and then to the key itself if the bundle cannot be loaded.
enum L10n {
    private static let bundle: Bundle = {
        guard let module = Bundle.safeModule else {
            return .main
        }
        return module
    }()

    static func string(_ key: String, table: String? = nil) -> String {
        bundle.localizedString(forKey: key, value: nil, table: table)
    }

    static func string(_ key: String, _ arguments: CVarArg...) -> String {
        let format = string(key)
        return String(format: format, locale: .current, arguments: arguments)
    }

    /// Looks up a string for an explicit localization identifier (e.g. `"en"` or `"zh-Hans"`).
    /// Useful for tests that need deterministic language checks regardless of host locale.
    static func string(_ key: String, localization: String) -> String? {
        // SwiftPM lowercases `.lproj` folder names (e.g. `zh-Hans.lproj` -> `zh-hans.lproj`),
        // so try `url(forResource:localization:)` which resolves case-insensitively.
        guard let url = bundle.url(forResource: "Localizable", withExtension: "strings", subdirectory: nil, localization: localization),
              let dict = NSDictionary(contentsOf: url) as? [String: String] else {
            return nil
        }
        return dict[key]
    }
}
