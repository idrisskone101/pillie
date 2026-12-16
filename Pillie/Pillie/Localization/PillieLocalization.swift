import Foundation

enum PillieLocalization {
    private final class BundleToken {}

    /// The language picked in Pillie's Settings, or the phone's language under System.
    /// Copy built outside a view (notifications, schedulers, presenters called without a
    /// locale) reads this, since it can't see the SwiftUI environment's locale.
    static var appLocale: Locale {
        let stored = UserDefaults.standard.string(forKey: AppLanguage.storageKey)
        return (stored.flatMap(AppLanguage.init(rawValue:)) ?? .system).resolvedLocale
    }

    static func string(
        _ key: String,
        table: String? = nil,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        localizedBundle(for: locale).localizedString(
            forKey: key,
            value: nil,
            table: table ?? tableName(for: key)
        )
    }

    static func formatted(
        _ key: String,
        table: String? = nil,
        locale: Locale = PillieLocalization.appLocale,
        arguments: CVarArg...
    ) -> String {
        String(
            format: string(key, table: table, locale: locale),
            locale: locale,
            arguments: arguments
        )
    }

    private static func tableName(for key: String) -> String {
        if key.hasPrefix("notification.") {
            return "Notifications"
        }
        if key == "onboarding.demo.free_body"
            || key == "onboarding.blocking_setup.plus_locked" {
            return "Commerce"
        }
        return "Localizable"
    }

    /// Finding a language's folder takes string and path work, and a view drawn on every frame
    /// asks for its copy on every frame, so each language's bundle is found once.
    private static let bundles = BundleCache()

    private nonisolated final class BundleCache: @unchecked Sendable {
        private let lock = NSLock()
        private var byLocale: [String: Bundle] = [:]

        subscript(identifier: String) -> Bundle? {
            get { lock.withLock { byLocale[identifier] } }
            set { lock.withLock { byLocale[identifier] = newValue } }
        }
    }

    private static func localizedBundle(for locale: Locale) -> Bundle {
        if let bundle = bundles[locale.identifier] { return bundle }
        let bundle = findBundle(for: locale)
        bundles[locale.identifier] = bundle
        return bundle
    }

    private static func findBundle(for locale: Locale) -> Bundle {
        let appBundle = Bundle(for: BundleToken.self)
        for identifier in bundleCandidates(for: locale) {
            if let path = appBundle.path(forResource: identifier, ofType: "lproj"),
               let bundle = Bundle(path: path) {
                return bundle
            }
        }
        return appBundle
    }

    /// Catalog folders are `ms.lproj`, `zh-Hans.lproj`. `Locale.current` often
    /// reports `ms_MY` / `zh_CN` instead, so try the identifier, hyphen form,
    /// language code, and script from `maximalIdentifier`.
    static func bundleCandidates(for locale: Locale) -> [String] {
        var candidates: [String] = [
            locale.identifier,
            locale.identifier.replacingOccurrences(of: "_", with: "-"),
        ]
        if let code = locale.language.languageCode?.identifier {
            candidates.append(code)
        }
        if let head = locale.identifier.split(whereSeparator: { $0 == "_" || $0 == "-" }).first {
            candidates.append(String(head))
        }
        let maximalParts = locale.language.maximalIdentifier.split(separator: "-").map(String.init)
        if maximalParts.count >= 2, maximalParts[1] == "Hans" || maximalParts[1] == "Hant" {
            candidates.append("\(maximalParts[0])-\(maximalParts[1])")
        }

        var seen = Set<String>()
        return candidates.filter { seen.insert($0).inserted && !$0.isEmpty }
    }
}
