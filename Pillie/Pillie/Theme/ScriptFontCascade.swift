#if os(iOS)
import CoreText
import UIKit

/// Allo with Apple's rounded system font behind it, then that font's own
/// fallback list for the app language. Naming the cascade also keeps
/// measurement and drawing in step: with `Font.custom`'s implicit fallback,
/// SwiftUI measured a wrapped CJK title narrower than it drew it and cut the last line.
enum ScriptFontCascade {
    private static let cache = NSCache<NSString, UIFont>()

    /// The app font with the cascade attached, or nil for Latin languages and when Allo is missing.
    static func font(weight: PillieFontWeight, size: CGFloat) -> UIFont? {
        let language = appLanguageIdentifier()
        guard let script = ScriptFallback.of(Locale(identifier: language)) else { return nil }
        // Matches the body-relative scaling `Font.custom(_:size:)` applies.
        let scaledSize = UIFontMetrics(forTextStyle: .body).scaledValue(for: size)
        let key = "\(weight.fontName)|\(scaledSize)|\(language)" as NSString
        if let cached = cache.object(forKey: key) { return cached }

        guard let font = font(
            name: weight.fontName,
            systemWeight: script.fallbackWeight(for: weight).systemWeight,
            size: scaledSize,
            language: language
        ) else { return nil }
        cache.setObject(font, forKey: key)
        return font
    }

    static func font(name: String, systemWeight: UIFont.Weight, size: CGFloat, language: String) -> UIFont? {
        guard UIFont(name: name, size: size) != nil else { return nil }
        let system = UIFont.systemFont(ofSize: size, weight: systemWeight).fontDescriptor
        let rounded = system.withDesign(.rounded) ?? system
        let roundedFont = UIFont(descriptor: rounded, size: size)
        let systemList = CTFontCopyDefaultCascadeListForLanguages(roundedFont as CTFont, [language] as CFArray)
            as? [UIFontDescriptor] ?? []
        let descriptor = UIFontDescriptor(name: name, size: size)
            .addingAttributes([.cascadeList: [rounded] + systemList])
        return UIFont(descriptor: descriptor, size: size)
    }

    /// The in-app language choice wins over the device language, as in `AppLanguage.resolvedLocale`.
    private static func appLanguageIdentifier() -> String {
        let stored = UserDefaults.standard.string(forKey: AppLanguage.storageKey)
        return AppLanguage(rawValue: stored ?? "")?.catalogIdentifier
            ?? Locale.preferredLanguages.first
            ?? ""
    }
}
#endif
