import SwiftUI

/// "It happens. Here's where to check." Names what was missed and hands over to one public
/// source for her country and method, or to the leaflet and a pharmacist where there is none.
/// Pillie gives no steps of its own. Links open in Safari. Nothing here is counted.
struct MissedDosePage: View {
    let content: MissedDosePageContent
    /// False while the surface is still growing or on its way back: everything waits, then
    /// rises in from the top (`surfaceEntrance`).
    let shown: Bool
    /// The tapped chip is standing in for the label, on its way in or out.
    var labelHandedOff = false
    /// Where the label sits, for the chip to land on.
    var labelSpot: ScreenSpot?
    let close: () -> Void

    @Environment(\.openURL) private var openURL

    var body: some View {
        GeometryReader { proxy in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    top
                    Spacer(minLength: 32)
                    bottom
                }
                .padding(.top, 12)
                .padding(.bottom, 22)
                .frame(minHeight: proxy.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .overlay(alignment: .topTrailing) { closeButton.surfaceEntrance(shown, order: 0) }
        // Covers Home, so VoiceOver reads the page alone.
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    private var top: some View {
        VStack(alignment: .leading, spacing: 0) {
            MissedDosePageLabelText(text: content.label)
                .modifier(ReportsSpot(spot: labelSpot))
                .padding(.trailing, 56)
                .accessibilitySortPriority(4)
                .modifier(LabelEntrance(shown: shown, handedOff: labelHandedOff))
            MissedDoseHero(hero: content.hero)
                .padding(.top, 21)
                .accessibilityHidden(true)
                .surfaceEntrance(shown, order: 1)
            VStack(alignment: .leading, spacing: 12) {
                Text(content.headline)
                    .font(.pillie(40, weight: .extraBold))
                    .tracking(-1)
                    .lineSpacing(0)
                    .foregroundStyle(MissedDosePageStyle.ink)
                    // Past this size a word of the headline no longer fits a line.
                    .dynamicTypeSize(...DynamicTypeSize.accessibility1)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilitySortPriority(3)
                Text(content.intro)
                    .font(.pillie(17))
                    .lineSpacing(3)
                    .foregroundStyle(MissedDosePageStyle.ink.opacity(0.82))
                    .accessibilitySortPriority(2)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 24)
            .surfaceEntrance(shown, order: 2)
        }
        .padding(.horizontal, 24)
    }

    private var bottom: some View {
        VStack(spacing: 10) {
            ticket
            Text(content.finePrint)
                .font(.pillie(12))
                .foregroundStyle(MissedDosePageStyle.ink.opacity(0.72))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, 12)
        }
        .padding(.horizontal, 16)
        .accessibilitySortPriority(1)
        .surfaceEntrance(shown, order: 3)
    }

    private var ticket: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach(Array(content.links.enumerated()), id: \.offset) { index, link in
                if index > 0 { divider }
                sourceRow(link)
            }
            if !content.links.isEmpty { divider }
            VStack(alignment: .leading, spacing: 12) {
                if let leaflet = content.leaflet {
                    helpRow(icon: .leaflet, row: leaflet)
                }
                helpRow(icon: .pharmacist, row: content.pharmacist)
                if let helpline = content.helpline, let callTitle = content.callTitle {
                    callRow(helpline, title: callTitle)
                }
            }
        }
        .padding(18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(.white, in: RoundedRectangle(cornerRadius: 28, style: .continuous))
        .shadow(color: MissedDosePageStyle.shadow.opacity(0.14), radius: 12, y: 8)
    }

    private var divider: some View {
        Rectangle().fill(MissedDosePageStyle.divider).frame(height: 1)
    }

    private func sourceRow(_ link: MissedDoseLink) -> some View {
        Button { openURL(link.url) } label: {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(verbatim: "\(link.publisher.name) · \(link.domain)")
                        .font(.pillie(13, weight: .semibold))
                        .foregroundStyle(MissedDosePageStyle.sourceGreen)
                        // A domain is one long word: shrink it rather than clip it.
                        .lineLimit(2)
                        .minimumScaleFactor(0.6)
                    Text(verbatim: link.title)
                        .font(.pillie(19, weight: .bold))
                        .foregroundStyle(MissedDosePageStyle.ink)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                MissedDoseOutArrow()
                    .stroke(PillieTheme.bg, style: StrokeStyle(lineWidth: 2.4, lineCap: .round, lineJoin: .round))
                    .frame(width: 18, height: 18)
                    .frame(width: 48, height: 48)
                    .background(MissedDosePageStyle.ink, in: Circle())
                    .accessibilityHidden(true)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(link.title), \(link.publisher.name)"))
        .accessibilityHint(Text(PillieLocalization.string("missed_dose.a11y.opens_safari")))
        .accessibilityAddTraits(.isLink)
        .accessibilityIdentifier("missedDoseSource.\(link.url.absoluteString)")
    }

    private enum HelpIcon { case leaflet, pharmacist, phone }

    private func helpRow(icon: HelpIcon, row: MissedDosePageContent.Row) -> some View {
        HStack(alignment: .center, spacing: 10) {
            helpIcon(icon)
            VStack(alignment: .leading, spacing: 0) {
                Text(row.title)
                    .font(.pillie(15, weight: .semibold))
                    .foregroundStyle(MissedDosePageStyle.ink)
                Text(row.detail)
                    .font(.pillie(13))
                    .foregroundStyle(PillieTheme.textMuted)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .accessibilityElement(children: .combine)
    }

    private func callRow(_ helpline: MissedDoseHelpline, title: String) -> some View {
        Button {
            if let dialable = helpline.dialable { openURL(dialable) }
        } label: {
            HStack(alignment: .center, spacing: 10) {
                helpIcon(.phone)
                VStack(alignment: .leading, spacing: 0) {
                    Text(title)
                        .font(.pillie(15, weight: .semibold))
                        .foregroundStyle(MissedDosePageStyle.ink)
                    Text(verbatim: helpline.name)
                        .font(.pillie(13))
                        .foregroundStyle(PillieTheme.textMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityHint(Text(PillieLocalization.string("missed_dose.a11y.calls")))
        .accessibilityIdentifier("missedDoseHelpline")
    }

    private func helpIcon(_ icon: HelpIcon) -> some View {
        let glyph: PillieIcon.Glyph = switch icon {
        case .leaflet: .note
        case .pharmacist: .chat
        case .phone: .handset
        }
        return PillieIcon(glyph, tone: .ink, size: 18)
    }

    private var closeButton: some View {
        Button(action: close) {
            PillieIcon(.x, tone: .ink, size: 16)
                .frame(width: 40, height: 40)
                .background(.white.opacity(0.6), in: Circle())
        }
        .buttonStyle(.plain)
        .padding(.top, 4)
        .padding(.trailing, 20)
        .accessibilityLabel(Text(PillieLocalization.string("global.action.close")))
        .accessibilityIdentifier("missedDoseClose")
    }
}

/// The "opens elsewhere" arrow on each source row, as board 2 draws it (24 pt grid).
private struct MissedDoseOutArrow: Shape {
    func path(in rect: CGRect) -> Path {
        let unit = rect.width / 24
        func point(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * unit, y: rect.minY + y * unit) }
        var path = Path()
        path.move(to: point(7, 17))
        path.addLine(to: point(17, 7))
        path.move(to: point(8, 7))
        path.addLine(to: point(17, 7))
        path.addLine(to: point(17, 16))
        return path
    }
}

/// The page's own colours, from board 2 on Paper (Pa16).
enum MissedDosePageStyle {
    static let background = Color(hex: "F4BAB4")
    static let ink = PillieTheme.textPrimary
    static let sourceGreen = Color(hex: "2F5230")
    static let divider = Color(hex: "F1EEE8")
    static let shadow = Color(hex: "96463C")
    static let pillCoral = Color(hex: "F28B82")
}

/// The small label at the top of the page. The chip that travels in turns into this.
struct MissedDosePageLabelText: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.pillie(14, weight: .semibold))
            .foregroundStyle(MissedDosePageStyle.ink.opacity(0.72))
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The label rises in with the rest of the top (`surfaceEntrance`, order 0), unless the chip is
/// carrying it: then it waits hidden in its place and appears the moment the chip lands.
private struct LabelEntrance: ViewModifier {
    let shown: Bool
    let handedOff: Bool

    func body(content: Content) -> some View {
        content
            .surfaceEntrance(shown || handedOff, order: 0)
            .transaction { if handedOff { $0.disablesAnimations = true } }
            .opacity(handedOff ? 0 : 1)
    }
}
