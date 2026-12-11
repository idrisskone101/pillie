import SwiftUI

/// What opens the missed dose page. The country is read fresh on each open, so a move or a
/// region change shows up the next time.
struct MissedDosePageRequest: Identifiable, Equatable {
    let label: MissedDosePageLabel
    /// `live` reads the storefront, then the region. A debug link pins it.
    var country: CountryChoice = .live
    /// What the page grows out of. Nil: it fades in where it stands.
    var origin: MissedDosePageOrigin?
    /// Runs once the page covers the screen and its content has landed, or as it starts to
    /// close if that comes first. An answer's store write waits for it, so Home relayouts out
    /// of sight and never on a frame where the page is moving.
    var onCovered: (() -> Void)?
    let id = UUID()

    enum CountryChoice: Equatable {
        case live
        case pinned(String?)
    }

    static func == (lhs: Self, rhs: Self) -> Bool { lhs.id == rhs.id }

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

/// The card or row the page grows out of and shrinks back into (MOTION.md, "A card grows into
/// a screen"). The spot is read when the page opens and again when it closes, so a card that
/// changed height under the page is where the page lands.
struct MissedDosePageOrigin {
    let spot: ScreenSpot
    let cornerRadius: CGFloat
    let fill: Color
}

/// Opens the missed dose page over the whole app. `\.openMissedDosePage` holds one.
/// `growsMissedDosePage` gives everything inside a card the frame to grow from; a row that
/// reads the environment itself passes its own `from`.
struct OpenMissedDosePage {
    fileprivate var present: (MissedDosePageRequest) -> Void = { _ in }
    fileprivate var origin: MissedDosePageOrigin?

    func callAsFunction(
        _ label: MissedDosePageLabel,
        from origin: MissedDosePageOrigin? = nil,
        onCovered: (() -> Void)? = nil
    ) {
        present(MissedDosePageRequest(label: label, origin: origin ?? self.origin, onCovered: onCovered))
    }
}

extension EnvironmentValues {
    @Entry var openMissedDosePage = OpenMissedDosePage()
}

extension View {
    /// Shows the missed dose page over this view while `request` is set, and lets everything
    /// inside open it through `\.openMissedDosePage`.
    func missedDosePage(_ request: Binding<MissedDosePageRequest?>) -> some View {
        modifier(MissedDosePagePresenter(request: request))
    }

    /// The missed dose page grows out of this view when something inside it opens the page.
    func growsMissedDosePage(cornerRadius: CGFloat, fill: Color) -> some View {
        modifier(MissedDosePageOriginReporter(cornerRadius: cornerRadius, fill: fill))
    }
}

private struct MissedDosePageOriginReporter: ViewModifier {
    let cornerRadius: CGFloat
    let fill: Color
    @State private var spot = ScreenSpot()

    func body(content: Content) -> some View {
        content
            .modifier(ReportsSpot(spot: spot))
            .transformEnvironment(\.openMissedDosePage) { open in
                open.origin = MissedDosePageOrigin(spot: spot, cornerRadius: cornerRadius, fill: fill)
            }
    }
}

/// The page grows from the card on Surface open, its content rising after it, and goes back
/// the same way on Surface close: content out first, then the surface, then a 120 ms fade that
/// hands back the card under it. The page is built a frame before anything moves, so the
/// first frame of the movement only draws (MOTION.md rule 7). Reduce Motion, a constrained
/// device or no origin: the page cross-fades where it stands.
private struct MissedDosePagePresenter: ViewModifier {
    @Binding var request: MissedDosePageRequest?
    @State private var shown: Shown?
    @State private var motion = Motion()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Shown {
        let id: UUID
        let content: MissedDosePageContent
        let origin: MissedDosePageOrigin?
        var onCovered: (() -> Void)?
    }

    private struct Motion {
        var grown = false
        var visible = false
        var contentShown = false
        var closing = false
    }

    func body(content: Content) -> some View {
        content
            .environment(\.openMissedDosePage, OpenMissedDosePage(present: { request = $0 }))
            .overlay {
                if let shown {
                    GeometryReader { proxy in
                        GrowingSurface(
                            origin: originFrame(of: shown, in: proxy),
                            originRadius: shown.origin?.cornerRadius ?? 0,
                            progress: motion.grown ? 1 : 0,
                            fill: motion.grown ? MissedDosePageStyle.background : shown.origin?.fill ?? MissedDosePageStyle.background,
                            topBleed: GrowingSurfaceShape.bleed
                        ) {
                            MissedDosePage(content: shown.content, shown: motion.contentShown, close: close)
                        }
                        .opacity(motion.visible ? 1 : 0)
                    }
                    .id(shown.id)
                    .zIndex(1)
                    .onAppear { DispatchQueue.main.async { grow() } }
                }
            }
            .onChange(of: request, initial: true) { _, new in
                guard let new else {
                    if shown != nil { close() }
                    return
                }
                guard new.id != shown?.id else { return }
                shown?.onCovered?()
                shown = Shown(id: new.id, content: new.content(), origin: new.origin, onCovered: new.onCovered)
                motion = Motion()
            }
    }

    private var isCalm: Bool { reduceMotion || PerformanceTier.current == .constrained }

    /// The origin's frame in the overlay's space. Nil while calm, so the page stays full size.
    private func originFrame(of shown: Shown, in proxy: GeometryProxy) -> CGRect? {
        guard !isCalm, let frame = shown.origin?.spot.frame, frame.width > 0, frame.height > 0 else { return nil }
        let overlay = proxy.frame(in: .global).origin
        return frame.offsetBy(dx: -overlay.x, dy: -overlay.y)
    }

    private func grow() {
        guard let shown else { return }
        if isCalm || shown.origin?.spot.frame == nil {
            motion.grown = true
            motion.contentShown = true
            withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: true)) {
                motion.visible = true
            } completion: {
                cover(shown.id)
            }
            return
        }
        withAnimation(GrowingSurfaceMotion.contentOut) { motion.visible = true }
        withAnimation(PillieMotion.animation(for: .surfaceOpen)) { motion.grown = true }
        motion.contentShown = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.landed) { cover(shown.id) }
    }

    /// When the last of the page's content has risen into place (`SurfaceEntrance`, order 3).
    private static let landed = GrowingSurfaceMotion.contentInDelay + 3 * GrowingSurfaceMotion.contentStagger
        + PillieMotion.profile(for: .entrance).duration

    private func cover(_ id: UUID) {
        guard shown?.id == id else { return }
        shown?.onCovered?()
        shown?.onCovered = nil
    }

    private func close() {
        guard let shown, !motion.closing else { return }
        motion.closing = true
        cover(shown.id)
        let id = shown.id
        let finish = {
            guard self.shown?.id == id else { return }
            self.shown = nil
            if request?.id == id { request = nil }
        }
        if isCalm || shown.origin?.spot.frame == nil {
            withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: true)) {
                motion.visible = false
            } completion: { finish() }
            return
        }
        motion.contentShown = false
        withAnimation(PillieMotion.animation(for: .surfaceClose).delay(GrowingSurfaceMotion.contentOutDuration)) {
            motion.grown = false
        } completion: {
            guard self.shown?.id == id else { return }
            withAnimation(GrowingSurfaceMotion.contentOut) { motion.visible = false } completion: { finish() }
        }
    }
}
