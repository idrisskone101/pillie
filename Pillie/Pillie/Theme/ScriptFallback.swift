import SwiftUI

/// How a non-Latin language sits behind Allo. Allo draws Latin only (Vietnamese
/// included), so these languages get Apple's rounded system font behind it
/// (ENG-250, option B). Latin languages have no entry and keep plain Allo.
struct ScriptFallback: Equatable {
    /// Thai and Urdu system fonts ship Regular and Bold only, and iOS draws
    /// Medium as Bold, so Medium goes to Regular for them.
    let hasMediumWeight: Bool
    /// Spacing breaks Arabic joins, the Devanagari headline and Thai marks.
    let keepsLetterSpacing: Bool

    static func of(_ locale: Locale) -> ScriptFallback? {
        guard let code = locale.language.languageCode?.identifier else { return nil }
        return byLanguageCode[code]
    }

    /// The weight the system font behind Allo is asked for.
    func fallbackWeight(for weight: PillieFontWeight) -> PillieFontWeight {
        weight == .medium && !hasMediumWeight ? .regular : weight
    }

    private static let spaced = ScriptFallback(hasMediumWeight: true, keepsLetterSpacing: true)
    private static let unspaced = ScriptFallback(hasMediumWeight: true, keepsLetterSpacing: false)
    private static let twoWeightsUnspaced = ScriptFallback(hasMediumWeight: false, keepsLetterSpacing: false)

    private static let byLanguageCode: [String: ScriptFallback] = [
        "ru": spaced, "uk": spaced, "el": spaced,
        "ja": spaced, "ko": spaced, "zh": spaced,
        "ar": unspaced,
        "hi": unspaced, "mr": unspaced, "bn": unspaced, "gu": unspaced, "pa": unspaced,
        "or": unspaced, "ta": unspaced, "te": unspaced, "kn": unspaced, "ml": unspaced,
        "th": twoWeightsUnspaced, "ur": twoWeightsUnspaced
    ]
}

extension View {
    /// Letter spacing that drops to zero for scripts it breaks (`ScriptFallback.keepsLetterSpacing`).
    func pillieTracking(_ tracking: CGFloat) -> some View {
        modifier(ScriptAwareTracking(tracking: tracking))
    }
}

private struct ScriptAwareTracking: ViewModifier {
    let tracking: CGFloat
    @Environment(\.locale) private var locale

    func body(content: Content) -> some View {
        content.tracking(ScriptFallback.of(locale)?.keepsLetterSpacing == false ? 0 : tracking)
    }
}
