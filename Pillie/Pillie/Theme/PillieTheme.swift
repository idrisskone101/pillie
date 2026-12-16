//
//  PillieTheme.swift
//  Pillie
//

import SwiftUI
#if os(iOS)
import CoreText
import UIKit
#endif

// MARK: - Color Hex Extension

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet(charactersIn: "#"))
        let scanner = Scanner(string: hex)
        var rgbValue: UInt64 = 0
        scanner.scanHexInt64(&rgbValue)
        let r = Double((rgbValue & 0xFF0000) >> 16) / 255.0
        let g = Double((rgbValue & 0x00FF00) >> 8) / 255.0
        let b = Double(rgbValue & 0x0000FF) / 255.0
        self.init(red: r, green: g, blue: b)
    }
}

// MARK: - Design Tokens

enum PillieTheme {
    // Colors
    static let bg = Color(hex: "FDFCF8")
    static let textPrimary = Color(hex: "292524")
    static let textMuted = Color(hex: "78716C")
    static let coral = Color(hex: "FFB7B2")
    static let coralLight = Color(hex: "FFF0ED")
    static let coralFaded = Color(hex: "FFB7B2").opacity(0.2)
    static let amber = Color(hex: "E8A87C")
    static let amberFaded = Color(hex: "E8A87C").opacity(0.2)
    static let amberText = Color(hex: "B4713F")
    static let sage = Color(hex: "E8EFE8")
    static let sageHalf = Color(hex: "E8EFE8").opacity(0.5)
    /// The app's established muted green for positive/"verified" accents (also
    /// used in the free-plan and reminder-plan screens), named here for reuse.
    /// The `sage` surface tint is too pale to read as a foreground.
    static let verifiedGreen = Color(hex: "7DA37B")
    static let lavender = Color(hex: "EFEDF4")
    /// The garden's row on the paywall and the success screen.
    static let butter = Color(hex: "FAF1D6")
    static let patchChangeRose = Color(hex: "E07A8F")
    /// The change-day chip's body in History.
    static let changeRoseTint = Color(hex: "F8E3E8")
    static let changeCoralTint = Color(hex: "F9E6DF")
    static let ringReinsertCoral = Color(hex: "D4826A")
    static let cardWhite = Color.white
    /// Neutral 1px borders and grab handles on white surfaces.
    static let hairline = Color(hex: "E7E5E4")
    /// The line between rows of a list on a white card, and the streak chip's edge.
    static let listLine = Color(hex: "F0EEEA")
    /// Slightly darker hairline for unselected radio/check rings.
    static let hairlineStrong = Color(hex: "D6D3D1")

    // A2 state colors
    /// The one green for done, everywhere.
    static let doneGreen = Color(hex: "CFE0CE")
    /// Ink for words on a `sage` tag, such as the time zone sheet's "24 h apart".
    static let sageInk = Color(hex: "3F6B3D")
    static let lateAmber = Color(hex: "F4B383")
    /// Text and tags on `lateAmber`.
    static let lateAmberText = Color(hex: "9A5B2E")
    static let breakLavender = lavender
    static let breakLavenderText = Color(hex: "6B6394")
    /// The dashed outline of a break week that has not come yet.
    static let breakLavenderLine = Color(hex: "D5CFE6")
    /// Day numbers before pill 1 and in a coming break, weekday initials.
    static let textFaint = Color(hex: "A8A29E")
    /// Day numbers that carry no state: days ahead, pills taken before Pillie.
    static let textSoft = Color(hex: "57534E")
    /// The day card's surface inside History's white month card.
    static let daySurface = Color(hex: "FAF8F3")
    /// The taken, missed and break buttons on the day card.
    static let dayButton = Color(hex: "EFEDE8")

    /// A2 icon tones: an icon's line color and the lighter fill from the same family.
    struct IconTone {
        let line: Color
        let fill: Color

        static let coral = IconTone(line: PillieTheme.textPrimary, fill: PillieTheme.coral)
        static let sage = IconTone(line: Color(hex: "4F7A4D"), fill: PillieTheme.doneGreen)
        static let amber = IconTone(line: PillieTheme.lateAmberText, fill: Color(hex: "F6CFAE"))
        static let lavender = IconTone(line: PillieTheme.breakLavenderText, fill: Color(hex: "DDD8EE"))
        /// Patch change days, from the rose change-day dot.
        static let rose = IconTone(line: Color(hex: "A94A60"), fill: Color(hex: "F2C4CE"))
        /// Ring days, from the coral ring-day dot.
        static let ringCoral = IconTone(line: Color(hex: "A6563F"), fill: Color(hex: "F3CDC1"))
    }

    // Dark background (for CTA + pill pack)
    static let dark = Color(hex: "292524")

    // Corner Radii
    static let cardRadius: CGFloat = 28
    static let buttonRadius: CGFloat = 24

    // Shadows
    static let cardShadow = Color.black.opacity(0.05)
    static let cardShadowRadius: CGFloat = 15
    static let cardShadowY: CGFloat = 8

    // CTA Height
    static let ctaHeight: CGFloat = 64

    // Animation
    static let stagger1: Double = 0.05
    static let stagger2: Double = 0.10
    static let stagger3: Double = 0.15
    static let stagger4: Double = 0.20
    static let stagger5: Double = 0.25

    static let secondaryButtonHeight: CGFloat = 56
    static let quietButtonHeight: CGFloat = 40

    // Layout constants
    static let scrollBottomPaddingDefault: CGFloat = 100
    static let scrollTopPadding: CGFloat = 12
    static let screenHorizontalPadding: CGFloat = 20
    /// Where the first content of Today, History and Settings starts, below the top safe area.
    static let tabRootTopPadding: CGFloat = 68
    /// Bottom inset (above the safe area) for the fixed CTA stack on onboarding
    /// screens whose CTAs respect the safe area. Single source of truth so every
    /// such screen shares one baseline — and so the bottom button of a two-option
    /// stack lands on the same y as a single-option CTA. Lowered from the legacy
    /// 34pt so the CTAs sit lower and hand more vertical room back to the content.
    static let onboardingCTABottomPadding: CGFloat = 16
    static let primaryTitleAccessoryHeight: CGFloat = 44
    static let primaryTitleAccessoryToTitleSpacing: CGFloat = 16

    // Custom fade-in-up curve matching design's cubic-bezier
    static let fadeInUpCurve: Animation = .timingCurve(0.2, 0.8, 0.2, 1.0, duration: 0.5)
}

// MARK: - Font Helpers

enum PillieFontWeight {
    case thin
    case extraLight
    case light
    case regular
    case medium
    case semibold
    case bold
    case extraBold
    case black

    /// Named instances of the bundled Allo variable font, one per `wght` stop.
    var fontName: String {
        switch self {
        case .thin: return "AlloVariable-Thin"
        case .extraLight: return "AlloVariable-ExtraLight"
        case .light: return "AlloVariable-Light"
        case .regular: return "AlloVariable-Regular"
        case .medium: return "AlloVariable-Medium"
        case .semibold: return "AlloVariable-SemiBold"
        case .bold: return "AlloVariable-Bold"
        case .extraBold: return "AlloVariable-ExtraBold"
        case .black: return "AlloVariable-Black"
        }
    }

    #if os(iOS)
    /// The system weight whose stems match this Allo stop (400 to 800 = Regular to Heavy).
    var systemWeight: UIFont.Weight {
        switch self {
        case .thin: return .thin
        case .extraLight: return .ultraLight
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .extraBold: return .heavy
        case .black: return .black
        }
    }
    #endif

    fileprivate var fallbackWeight: Font.Weight {
        switch self {
        case .thin: return .thin
        case .extraLight: return .ultraLight
        case .light: return .light
        case .regular: return .regular
        case .medium: return .medium
        case .semibold: return .semibold
        case .bold: return .bold
        case .extraBold: return .heavy
        case .black: return .black
        }
    }
}

extension Font {
    /// Allo's natural line height (ascent plus descent) as a multiple of the point size.
    static let pillieNaturalLineHeight: CGFloat = 1.21

    private static func pillieCustomFont(
        _ name: String,
        size: CGFloat,
        fallbackWeight: Font.Weight,
        fallbackDesign: Font.Design = .rounded
    ) -> Font {
        #if os(iOS)
        if UIFont(name: name, size: size) != nil {
            return .custom(name, size: size)
        }
        #endif
        return .system(size: size, weight: fallbackWeight, design: fallbackDesign)
    }

    static func pillie(_ size: CGFloat, weight: PillieFontWeight = .regular) -> Font {
        #if os(iOS)
        if let cascaded = ScriptFontCascade.font(weight: weight, size: size) {
            return Font(cascaded)
        }
        #endif
        return pillieCustomFont(
            weight.fontName,
            size: size,
            fallbackWeight: weight.fallbackWeight
        )
    }

    /// Pass `text` for localized copy: Reenie Beanie only has Latin glyphs, so
    /// other scripts get the app face at a matching size instead of an oversized system fallback.
    static func pillieHandwriting(size: CGFloat = 24, for text: String? = nil) -> Font {
        if let text, !handwritingDraws(text, size: size) {
            return .pillie((size * 0.65).rounded(), weight: .semibold)
        }
        return pillieCustomFont(
            handwritingFontName,
            size: size,
            fallbackWeight: .regular,
            fallbackDesign: .serif
        )
    }

    private static let handwritingFontName = "ReenieBeanie"

    private static func handwritingDraws(_ text: String, size: CGFloat) -> Bool {
        #if os(iOS)
        guard let font = UIFont(name: handwritingFontName, size: size) else { return false }
        let characters = Array(text.utf16)
        var glyphs = [CGGlyph](repeating: 0, count: characters.count)
        return CTFontGetGlyphsForCharacters(font as CTFont, characters, &glyphs, characters.count)
        #else
        return true
        #endif
    }

    static func pillieTitle() -> Font {
        .pillie(42, weight: .bold)
    }

    static func pillieHeadline() -> Font {
        .pillie(32, weight: .bold)
    }

    static func pillieBody() -> Font {
        .pillie(16, weight: .regular)
    }

    static func pillieBodyLarge() -> Font {
        .pillie(18, weight: .regular)
    }

    static func pillieCaption() -> Font {
        .pillie(10, weight: .bold)
    }

    static func pillieCaptionMedium() -> Font {
        .pillie(12, weight: .bold)
    }

    static func pillieDate() -> Font {
        .pillie(14, weight: .medium)
    }

    static func pillieHuge() -> Font {
        .pillie(40, weight: .bold)
    }

    static func pillieExtraBold(_ size: CGFloat) -> Font {
        .pillie(size, weight: .black)
    }

    static func pillieBodySemibold() -> Font {
        .pillie(16, weight: .semibold)
    }

    static func pillieBodyBold() -> Font {
        .pillie(18, weight: .bold)
    }

    static func pillieSubtitleBold() -> Font {
        .pillie(16, weight: .bold)
    }
}

/// Keeps compact localized labels on one line at standard text sizes without
/// forcing Accessibility Dynamic Type to shrink or truncate them. Accessibility
/// sizes may use the extra line only when the available width requires it.
private struct PillieAdaptiveLineLimit: ViewModifier {
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    let regularLineLimit: Int
    let minimumScaleFactor: CGFloat
    let accessibilityLineLimit: Int?

    func body(content: Content) -> some View {
        content
            .lineLimit(
                dynamicTypeSize.isAccessibilitySize
                    ? accessibilityLineLimit
                    : regularLineLimit
            )
            .minimumScaleFactor(
                dynamicTypeSize.isAccessibilitySize ? 1 : minimumScaleFactor
            )
            .allowsTightening(!dynamicTypeSize.isAccessibilitySize)
    }
}

extension View {
    func pillieAdaptiveLineLimit(
        regular: Int = 1,
        minimumScaleFactor: CGFloat,
        accessibility: Int? = 2
    ) -> some View {
        modifier(PillieAdaptiveLineLimit(
            regularLineLimit: regular,
            minimumScaleFactor: minimumScaleFactor,
            accessibilityLineLimit: accessibility
        ))
    }
}

extension View {
    /// Paper's CSS line height on top of the app font's natural line: half
    /// the difference above and below, the rest between lines. SwiftUI drops
    /// negative line spacing, so a tighter multi-line block needs split lines.
    func paperLineHeight(_ lineHeight: CGFloat, fontSize: CGFloat) -> some View {
        let extra = lineHeight - fontSize * Font.pillieNaturalLineHeight
        return lineSpacing(max(extra, 0)).padding(.vertical, extra / 2)
    }
}
