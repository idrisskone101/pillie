import SwiftUI

/// The pill under a Home card's title: the white or amber time tag, or the ink chip that
/// takes its place once a dose runs late or is missed (Paper "The ink chip · how it moves").
/// One view for both, so SwiftUI morphs it: the fill and width ease, the words swap in place,
/// and the header keeps its height whatever the pill says.
struct HomeHeaderPill: View {
    enum Face: Equatable {
        /// The time tag. Amber once today's patch or ring task is late.
        case tag(glyph: PillieIcon.Glyph, text: String, amber: Bool = false)
        /// The ink chip. One button that opens the missed dose page.
        case chip(MissedDoseChip)
    }

    /// Which card's header it sits in, for the tag's identifier.
    enum Card {
        case pack, countdown
    }

    let face: Face
    let card: Card
    /// Where the corners stop when the tag wraps at a large text size.
    var maxRadius: CGFloat = 28

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.openMissedDosePage) private var openMissedDosePage
    /// The face before the last change, so the change knows what it came from.
    @State private var previous: Face?
    /// When the app last came back. A change in the first moment is one that happened away.
    @State private var activeSince = Date.distantPast
    @State private var spot = ScreenSpot()

    var body: some View {
        let change = HomeHeaderPillChange(from: previous ?? face, to: face, reduceMotion: reduceMotion)
        let animates = scenePhase == .active && Date.now.timeIntervalSince(activeSince) > 1
        Button(action: open) {
            HomeHeaderPillFace(face: face, locale: locale, maxRadius: maxRadius, words: animates ? change.words : nil)
                // The button reads the full sentence; the short words stay unread.
                .accessibilityHidden(true)
        }
        .buttonStyle(HomeHeaderPillPress())
        .allowsHitTesting(chip != nil)
        // Every modifier stays on in both looks, so the tag and the chip are one view.
        .modifier(ReportsSpot(spot: spot))
        .animation(animates ? change.container : nil, value: face)
        .onAppear { previous = face }
        .onChange(of: face) { _, new in previous = new }
        .onChange(of: scenePhase, initial: true) { _, phase in
            if phase == .active { activeSince = .now }
        }
        .accessibilityLabel(accessibilityText)
        .accessibilityHint(chip == nil ? "" : PillieLocalization.string("missed_dose.chip.get_help", locale: locale))
        .accessibilityAddTraits(chip == nil ? [] : .isButton)
        .accessibilityRemoveTraits(chip == nil ? .isButton : [])
        .accessibilityIdentifier(accessibilityIdentifier)
    }

    private var accessibilityText: String {
        switch face {
        case .tag(_, let text, _): text
        case .chip(let chip): chip.accessibilityLabel(now: PillieClock.now, calendar: .current, locale: locale)
        }
    }

    /// The card's own tag id, or the chip's, which is the same on every card.
    var accessibilityIdentifier: String {
        guard chip == nil else { return "missedDoseChip" }
        return switch card {
        case .pack: "homePackDueTag"
        case .countdown: "homeCountdownTag"
        }
    }

    private var chip: MissedDoseChip? {
        if case .chip(let chip) = face { chip } else { nil }
    }

    private func open() {
        guard let chip else { return }
        let now = PillieClock.now
        openMissedDosePage(
            chip.pageLabel,
            chip: MissedDoseChipTraveler(
                spot: spot,
                chip: chip,
                text: chip.text(now: now, calendar: .current, locale: locale)
            )
        )
    }
}

/// How a pill change moves (MOTION.md rule 4). Nobody caused the tag turning into a chip or
/// back at midnight, so it drifts. Taking the pill while late is hers, so the width commits.
/// Undo and the rest are corrections. Reduce Motion: a 160 ms cross-fade.
struct HomeHeaderPillChange: Equatable {
    enum Kind: Equatable {
        case drift, commit, standard, calm
    }

    let kind: Kind

    init(from old: HomeHeaderPill.Face, to new: HomeHeaderPill.Face, reduceMotion: Bool) {
        kind = Self.kind(from: old, to: new, reduceMotion: reduceMotion)
    }

    private static func kind(from old: HomeHeaderPill.Face, to new: HomeHeaderPill.Face, reduceMotion: Bool) -> Kind {
        if reduceMotion { return .calm }
        switch (old, new) {
        case (.tag, .chip), (.chip, .tag):
            return .drift
        case (.chip(.late(_, let a)), .chip(.late(_, let b))) where a == b:
            // The hour ticking over.
            return .drift
        case (.chip(.late), .chip(.takenLate)):
            return .commit
        default:
            return .standard
        }
    }

    /// The fill, the width and the corner.
    var container: Animation {
        switch kind {
        case .drift: PillieMotion.animation(for: .drift)
        case .commit: PillieMotion.animation(for: .commitSpring)
        case .standard: PillieMotion.animation(for: .standard)
        case .calm: .easeInOut(duration: 0.16)
        }
    }

    /// The old words leave by `out`; the new ones arrive from `inDelay` over `inDuration`.
    var words: Words {
        switch kind {
        case .drift: Words(out: 0.16, inDelay: 0.16, inDuration: 0.24)
        case .commit: Words(out: 0.12, inDelay: 0.12, inDuration: 0.16)
        case .standard: Words(out: 0.125, inDelay: 0.125, inDuration: 0.125)
        case .calm: Words(out: 0.16, inDelay: 0, inDuration: 0.16)
        }
    }

    struct Words: Equatable {
        let out: Double
        let inDelay: Double
        let inDuration: Double

        var transition: AnyTransition {
            .asymmetric(
                insertion: .opacity.animation(.linear(duration: inDuration).delay(inDelay)),
                removal: .opacity.animation(.linear(duration: out))
            )
        }
    }
}

/// What the pill draws: the tag's look or the chip's, never both. The traveler on the way into
/// the missed dose page draws the chip with this too, so the two match to the point.
struct HomeHeaderPillFace: View {
    let face: HomeHeaderPill.Face
    let locale: Locale
    var maxRadius: CGFloat = 28
    /// How the words swap. Nil: they change in place.
    var words: HomeHeaderPillChange.Words?

    var body: some View {
        HStack(alignment: .center, spacing: 6) {
            icon
                .frame(width: 16, height: 16)
                .dynamicTypeSize(.large)
            HStack(alignment: .center, spacing: 2) {
                Text(text)
                    .font(.pillie(16, weight: .bold))
                    .foregroundStyle(ink)
                    .fixedSize(horizontal: false, vertical: true)
                if isChip {
                    PillieIcon(.chevronRight, tone: .white, size: 14)
                        .dynamicTypeSize(.large)
                }
            }
            // A new sentence is a new view, so the old one fades out where it stood.
            .id(text)
            .transition(words?.transition ?? .identity)
        }
        .padding(.vertical, 6)
        .padding(.leading, 9)
        .padding(.trailing, 13)
        .background(PillieCappedCapsule(maxRadius: isChip ? 18 : maxRadius).fill(fill))
        .contentShape(PillieCappedCapsule(maxRadius: isChip ? 18 : maxRadius))
        .padding(.leading, -2)
    }

    private var isChip: Bool {
        if case .chip = face { true } else { false }
    }

    private var text: String {
        switch face {
        case .tag(_, let text, _): text
        case .chip(let chip): chip.text(now: PillieClock.now, calendar: .current, locale: locale)
        }
    }

    private var fill: Color {
        switch face {
        case .tag(_, _, let amber): amber ? Self.amberFill : .white
        case .chip: PillieTheme.textPrimary
        }
    }

    private var ink: Color {
        switch face {
        case .tag(_, _, let amber): amber ? PillieTheme.lateAmberText : PillieTheme.textPrimary
        case .chip: .white
        }
    }

    @ViewBuilder
    private var icon: some View {
        switch face {
        case .tag(let glyph, _, let amber):
            PillieIcon(glyph, tone: amber ? .amber : .ink, size: 16)
        case .chip(let chip):
            switch chip.icon {
            case .clock:
                PillieIcon(.clock, tone: .white, size: 16)
            case .hollowRing:
                // 14 pt, a 2 pt dash in eight pieces, white at 80% (the hollow pill's look).
                Circle()
                    .strokeBorder(.white.opacity(0.8), style: StrokeStyle(lineWidth: 2, dash: [2, 12 * .pi / 8 - 2]))
                    .frame(width: 14, height: 14)
            }
        }
    }

    private static let amberFill = Color(hex: "FFF3E6")
}

/// Touch down presses the chip on Commit; release opens the page (board row 4).
private struct HomeHeaderPillPress: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(PillieMotion.animation(for: .commitSpring, accessibilityReduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

/// A capsule while it is one line tall; taller, its corners stop at `maxRadius`.
struct PillieCappedCapsule: Shape {
    let maxRadius: CGFloat

    func path(in rect: CGRect) -> Path {
        RoundedRectangle(cornerRadius: min(rect.height / 2, maxRadius), style: .continuous).path(in: rect)
    }
}
