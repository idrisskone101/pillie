import SwiftUI

/// What opens the missed dose page. The country is read fresh on each open, so a move or a
/// region change shows up the next time.
struct MissedDosePageRequest: Equatable, Identifiable {
    let label: MissedDosePageLabel
    /// `live` reads the storefront, then the region. A debug link pins it.
    var country: CountryChoice = .live
    var entrance: Entrance = .card
    let id = UUID()

    enum CountryChoice: Equatable {
        case live
        case pinned(String?)
    }

    /// Where the page comes from (board 3G). A Home card grows into it (How C moves). A menu
    /// row and the Settings row have no pill on screen to grow from, so the page comes up
    /// from below.
    enum Entrance: Equatable {
        /// Grows out of the card the reader finds. With no reader (a History day, a debug
        /// link) the page scales in where it stands.
        case grow(MissedDosePageOrigin.Reader?)
        case sheet

        /// What a card asks for. Home fills in where the card is.
        static var card: Entrance { .grow(nil) }
    }

    @MainActor
    func content(now: Date = PillieClock.now, calendar: Calendar = .current) -> MissedDosePageContent {
        let locale = PillieLocalization.appLocale
        let country = switch self.country {
        case .live: MissedDoseCountry.current
        case .pinned(let pinned): pinned
        }
        let sources = MissedDoseLinkTable.shipped.sources(
            country: country,
            task: label.task,
            language: locale.language.languageCode?.identifier
        )
        return MissedDosePageContent(label: label, sources: sources, now: now, calendar: calendar, locale: locale)
    }
}

/// The card the page grows out of and the pill that travels to its drawing, in global points.
struct MissedDosePageOrigin: Equatable {
    var card: CGRect
    /// The pill, patch or ring the page names. Nil: only the card grows (a late new pack).
    var pill: CGRect?
    /// The card's colour, which turns into the page's as it grows.
    var fill: Color

    /// Reads the card as it is on screen now: when the page opens, and again when it closes,
    /// because by then the question has folded away and the pill is a hollow ring.
    struct Reader: Equatable {
        let read: @MainActor () -> MissedDosePageOrigin?

        /// Every request carries its own id, so two readers never need telling apart.
        static func == (lhs: Reader, rhs: Reader) -> Bool { true }
    }
}

extension View {
    /// Shows the missed dose page over this view while `request` is set. From a Home card it
    /// grows out of the card with the pill carried to its drawing (How C moves, board on
    /// Paper Pa16), on Surface open, and shrinks back on Surface close. Otherwise it scales
    /// in or comes up from below. Reduce Motion cross-fades.
    func missedDosePage(_ request: Binding<MissedDosePageRequest?>) -> some View {
        modifier(MissedDosePagePresenter(request: request))
    }
}

extension EnvironmentValues {
    /// Opens the missed dose page over the whole app. The root sets it beside the presenter,
    /// and Home wraps it so its cards say where they are. A Home card calls it as `.card`;
    /// the pack menu and Settings call it as `.sheet` (board 3G).
    @Entry var openMissedDosePage: (MissedDosePageLabel, MissedDosePageRequest.Entrance) -> Void = { _, _ in }
}

private struct MissedDosePagePresenter: ViewModifier {
    @Binding var request: MissedDosePageRequest?
    @State private var shown: Shown?
    @State private var growth: Growth?
    /// Where the page draws its pill, read when the pill sets off and when it comes back.
    @State private var heroSpot = ScreenSpot()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Shown: Equatable {
        let id: UUID
        let entrance: MissedDosePageRequest.Entrance
        let content: MissedDosePageContent
    }

    /// The card-to-page move. `grown` drives the surface and the pill on one spring; the
    /// words arrive on their own delays.
    private struct Growth: Equatable {
        let reader: MissedDosePageOrigin.Reader
        var origin: MissedDosePageOrigin
        /// The page's drawing, where the pill lands.
        var hero: CGRect?
        var grown = false
        var surfaceShown = false
        var arrival: MissedDosePage.Arrival
    }

    func body(content: Content) -> some View {
        content
            .overlay {
                if let shown {
                    if let growth {
                        grownPage(shown, growth: growth)
                            .id(shown.id)
                            .zIndex(1)
                    } else {
                        MissedDosePage(content: shown.content) { request = nil }
                            .id(shown.id)
                            .transition(transition(for: shown.entrance))
                            .zIndex(1)
                    }
                }
            }
            .onChange(of: request, initial: true) { _, new in
                if let new { open(new) } else if shown != nil { close() }
            }
    }

    // MARK: Growing out of the card

    private func grownPage(_ shown: Shown, growth: Growth) -> some View {
        ZStack {
            GeometryReader { proxy in
                let screen = proxy.frame(in: .global)
                let card = growth.origin.card.offsetBy(dx: -screen.minX, dy: -screen.minY)
                MissedDoseSurfaceShape(
                    frame: growth.grown ? CGRect(origin: .zero, size: proxy.size) : card,
                    radius: growth.grown ? Self.screenRadius : PillieTheme.cardRadius
                )
                .fill(growth.grown ? MissedDosePageStyle.background : growth.origin.fill)
                .opacity(growth.surfaceShown ? 1 : 0)
            }
            .ignoresSafeArea()

            MissedDosePage(
                content: shown.content,
                arrival: growth.arrival,
                heroSpot: heroSpot
            ) { request = nil }

            GeometryReader { proxy in
                traveller(shown.content.hero, growth: growth, screen: proxy.frame(in: .global))
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)
        }
        // Shrinking back, Home takes taps again at once.
        .allowsHitTesting(growth.grown)
    }

    /// The one thing that travels: the pill, from its slot to the page's drawing and back.
    @ViewBuilder
    private func traveller(_ hero: MissedDosePageLabel.Hero, growth: Growth, screen: CGRect) -> some View {
        if growth.arrival.heroCarried, let pill = growth.origin.pill, let target = growth.hero, target.height > 0 {
            let spot = (growth.grown ? target : pill).offsetBy(dx: -screen.minX, dy: -screen.minY)
            MissedDoseHero(hero: hero)
                .scaleEffect(spot.height / target.height)
                .position(x: spot.midX, y: spot.midY)
                .opacity(growth.surfaceShown ? 1 : 0)
        }
    }

    private func open(_ new: MissedDosePageRequest) {
        let next = Shown(id: new.id, entrance: new.entrance, content: new.content())
        guard !reduceMotion, PerformanceTier.current != .constrained,
              case .grow(let reader?) = new.entrance,
              let origin = reader.read(), origin.card.width > 0, origin.card.height > 0
        else {
            growth = nil
            withAnimation(animation(opening: true)) { shown = next }
            return
        }
        // The first frame draws the page's words unseen, so its drawing has a place to land;
        // the move starts on the next.
        withoutAnimation {
            growth = Growth(
                reader: reader,
                origin: origin,
                arrival: .init(phase: .waiting, heroCarried: origin.pill != nil)
            )
            shown = next
        }
        DispatchQueue.main.async { grow(next.id) }
    }

    private func grow(_ id: UUID) {
        guard shown?.id == id, growth != nil else { return }
        growth?.hero = heroSpot.frame
        // The card's own words fade where they stand as its colour covers them.
        withAnimation(.linear(duration: 0.12)) { growth?.surfaceShown = true }
        growth?.arrival.phase = .entered
        withAnimation(PillieMotion.animation(for: .surfaceOpen)) {
            growth?.grown = true
        } completion: {
            guard shown?.id == id, growth?.grown == true else { return }
            withoutAnimation { growth?.arrival.heroCarried = false }
        }
    }

    private func close() {
        guard let id = shown?.id, growth != nil else {
            withAnimation(animation(opening: false)) { shown = nil }
            return
        }
        withoutAnimation {
            if let fresh = growth?.reader.read() { growth?.origin = fresh }
            growth?.hero = heroSpot.frame ?? growth?.hero
            growth?.arrival.heroCarried = growth?.origin.pill != nil
        }
        // The words go first, in place; then the page shrinks back into the card.
        growth?.arrival.phase = .leaving
        withAnimation(PillieMotion.animation(for: .surfaceClose)) {
            growth?.grown = false
        } completion: {
            guard shown?.id == id, growth?.grown == false else { return }
            withAnimation(.linear(duration: 0.12)) {
                growth?.surfaceShown = false
            } completion: {
                guard shown?.id == id, growth?.grown == false else { return }
                shown = nil
                growth = nil
            }
        }
    }

    /// Past the card's radius the surface rounds like the screen's corners, so it never shows
    /// a square edge on the way.
    private static let screenRadius: CGFloat = 56

    private func withoutAnimation(_ body: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, body)
    }

    // MARK: Without a card

    /// Both entrances ride the Surface open and Surface close springs (`docs/design/MOTION.md`).
    private func transition(for entrance: MissedDosePageRequest.Entrance) -> AnyTransition {
        guard !reduceMotion else { return .opacity }
        switch entrance {
        case .grow:
            return .asymmetric(
                insertion: .scale(scale: 0.92).combined(with: .opacity),
                removal: .scale(scale: 0.94).combined(with: .opacity)
            )
        case .sheet:
            return .move(edge: .bottom)
        }
    }

    private func animation(opening: Bool) -> Animation {
        if reduceMotion { return .easeInOut(duration: 0.25) }
        return PillieMotion.animation(for: opening ? .surfaceOpen : .surfaceClose)
    }
}

/// A rounded rectangle anywhere in a full-screen rect, with its frame and corners animating
/// together: the card turning into the page.
private struct MissedDoseSurfaceShape: Shape {
    var frame: CGRect
    var radius: CGFloat

    var animatableData: AnimatablePair<CGRect.AnimatableData, CGFloat> {
        get { AnimatablePair(frame.animatableData, radius) }
        set {
            frame.animatableData = newValue.first
            radius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        Path(roundedRect: frame, cornerRadius: radius, style: .continuous)
    }
}
