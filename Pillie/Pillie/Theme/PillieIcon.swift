import SwiftUI

/// One icon from Pillie's custom set, drawn in a tone.
///
///     PillieIcon(.bell, tone: .coral)            // ink line on a coral body
///     PillieIcon(.chevronRight, size: 16)        // line in the current foreground style
///     PillieIcon(.check, tone: .sageLine, size: 20)
///
/// Each icon is two template layers from `Assets.xcassets/PillieIcons` (line, and a
/// silhouette for the fill tones), tinted here. The set is drawn on a 24 grid for
/// 16, 20, 24 and 28. The size grows with Dynamic Type like text does; pin it with
/// `.dynamicTypeSize(_:)` where the layout cannot grow. The icon is hidden from
/// VoiceOver: label the control that holds it.
struct PillieIcon: View {
    enum Tone: CaseIterable, Sendable {
        /// Pillie's own things.
        case coral
        /// Done.
        case sage
        /// Late, missed.
        case amber
        /// Break.
        case lavender
        /// Patch change days.
        case rose
        /// Ring days.
        case ringCoral
        case ink
        case white
        case muted
        case coralLine
        case sageLine
        case amberLine
        /// Line only, in the current `foregroundStyle`, for any theme colour.
        case foreground

        /// Nil draws the line in the current foreground style.
        var line: Color? {
            switch self {
            case .coral, .ink: PillieTheme.IconTone.coral.line
            case .sage, .sageLine: PillieTheme.IconTone.sage.line
            case .amber, .amberLine: PillieTheme.IconTone.amber.line
            case .lavender: PillieTheme.IconTone.lavender.line
            case .rose: PillieTheme.IconTone.rose.line
            case .ringCoral: PillieTheme.IconTone.ringCoral.line
            case .white: .white
            case .muted: Color(hex: "A8A29E")
            case .coralLine: PillieTheme.IconTone.coral.fill
            case .foreground: nil
            }
        }

        /// The body under the line. Only the state tones have one.
        var fill: Color? {
            switch self {
            case .coral: PillieTheme.IconTone.coral.fill
            case .sage: PillieTheme.IconTone.sage.fill
            case .amber: PillieTheme.IconTone.amber.fill
            case .lavender: PillieTheme.IconTone.lavender.fill
            case .rose: PillieTheme.IconTone.rose.fill
            case .ringCoral: PillieTheme.IconTone.ringCoral.fill
            case .ink, .white, .muted, .coralLine, .sageLine, .amberLine, .foreground: nil
            }
        }
    }

    private let glyph: Glyph
    private let tone: Tone
    private let size: CGFloat
    @ScaledMetric(relativeTo: .body) private var scale: CGFloat = 1

    init(_ glyph: Glyph, tone: Tone = .foreground, size: CGFloat = 24) {
        self.glyph = glyph
        self.tone = tone
        self.size = size
    }

    var body: some View {
        ZStack {
            if glyph.hasFill, let fill = tone.fill {
                layer("\(glyph.rawValue)-fill").foregroundStyle(fill)
            }
            if let line = tone.line {
                layer(glyph.rawValue).foregroundStyle(line)
            } else {
                layer(glyph.rawValue)
            }
        }
        .frame(width: size * scale, height: size * scale)
        .flipsForRightToLeftLayoutDirection(glyph.mirrorsInRTL)
        .accessibilityHidden(true)
    }

    private func layer(_ name: String) -> some View {
        Image(decorative: "PillieIcons/\(name)")
            .renderingMode(.template)
            .resizable()
    }
}

extension PillieIcon.Glyph {
    /// The line layer as a template image, for a UIKit surface that tints it itself.
    var lineTemplateImage: UIImage? {
        UIImage(named: "PillieIcons/\(rawValue)")?.withRenderingMode(.alwaysTemplate)
    }
}

extension View {
    /// Sits an icon on a text line's first baseline the way an SF Symbol does:
    /// centred on the cap height of `fontSize` (Allo caps are 0.727 em).
    func pillieIconBaseline(_ fontSize: CGFloat) -> some View {
        alignmentGuide(.firstTextBaseline) { $0[VerticalAlignment.center] + fontSize * 0.3635 }
    }
}

extension ContraceptiveMethod {
    var icon: PillieIcon.Glyph {
        switch self {
        case .pill: .pill
        case .patch: .patch
        case .ring: .ring
        }
    }
}
