import SwiftUI

/// What opens the missed dose page. The country is read fresh on each open, so a move or a
/// region change shows up the next time.
struct MissedDosePageRequest: Identifiable, Equatable {
    let label: MissedDosePageLabel
    /// `live` reads the storefront, then the region. A debug link pins it.
    var country: CountryChoice = .live
    /// What the page grows out of. Nil: it fades in where it stands.
    var origin: MissedDosePageOrigin?
    /// The ink chip that was tapped. It travels on the surface's spring and becomes the label.
    var chip: MissedDoseChipTraveler?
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

/// The chip that opened the page (Paper "The ink chip · how it moves", row 4). Its spot is
/// read on the way in and again on the way back, like the card's.
struct MissedDoseChipTraveler {
    let spot: ScreenSpot
    let chip: MissedDoseChip
    let text: String
}

/// Opens the missed dose page over the whole app. `\.openMissedDosePage` holds one.
/// `growsMissedDosePage` gives everything inside a card the frame to grow from; a row that
/// reads the environment itself passes its own `from`.
struct OpenMissedDosePage: Equatable {
    fileprivate var opener: MissedDosePageOpener?
    fileprivate var origin: MissedDosePageOrigin?

    func callAsFunction(
        _ label: MissedDosePageLabel,
        from origin: MissedDosePageOrigin? = nil,
        chip: MissedDoseChipTraveler? = nil,
        onCovered: (() -> Void)? = nil
    ) {
        opener?.request?.wrappedValue = MissedDosePageRequest(
            label: label, origin: origin ?? self.origin, chip: chip, onCovered: onCovered
        )
    }

    /// Equal while it opens the same presenter from the same card, so a presenter redrawing
    /// on every frame of its own motion does not redraw every view that can open it.
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.opener === rhs.opener
            && lhs.origin?.spot === rhs.origin?.spot
            && lhs.origin?.cornerRadius == rhs.origin?.cornerRadius
            && lhs.origin?.fill == rhs.origin?.fill
    }
}

/// The presenter's own way to set its request, one instance for its lifetime.
private final class MissedDosePageOpener {
    var request: Binding<MissedDosePageRequest?>?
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
    @State private var labelSpot = ScreenSpot()
    @State private var opener = MissedDosePageOpener()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Shown {
        let id: UUID
        let content: MissedDosePageContent
        let origin: MissedDosePageOrigin?
        let chip: MissedDoseChipTraveler?
        var onCovered: (() -> Void)?
    }

    private struct Motion {
        var grown = false
        var visible = false
        var contentShown = false
        var closing = false
        /// The chip is on its way, so the page's own label waits for it.
        var chipTravelling = false
        /// The content has faded out on the way back; the surface shrinks as a plain shape.
        var contentGone = false
    }

    func body(content: Content) -> some View {
        let _ = (opener.request = $request)
        content
            .environment(\.openMissedDosePage, OpenMissedDosePage(opener: opener))
            .overlay {
                if let shown {
                    GeometryReader { proxy in
                        GrowingSurface(
                            origin: originFrame(of: shown, in: proxy),
                            originRadius: shown.origin?.cornerRadius ?? 0,
                            progress: motion.grown ? 1 : 0,
                            fill: motion.grown ? pageFill(of: shown) : shown.origin?.fill ?? pageFill(of: shown),
                            topBleed: GrowingSurfaceShape.bleed,
                            contentPresent: !motion.contentGone
                        ) {
                            MissedDosePage(
                                content: shown.content,
                                shown: motion.contentShown,
                                labelHandedOff: motion.chipTravelling,
                                labelSpot: labelSpot,
                                close: close
                            )
                        }
                        .overlay(alignment: .topLeading) {
                            // Always there while the page is up, so its progress follows the
                            // surface from the first frame; it shows only while it travels.
                            if let chip = shown.chip, chipTravels(shown),
                               let from = frame(of: chip.spot, in: proxy), let to = frame(of: labelSpot, in: proxy) {
                                MissedDoseChipTravel(
                                    progress: motion.grown ? 1 : 0,
                                    from: from.origin,
                                    to: to.origin,
                                    chip: chip.chip,
                                    label: shown.content.label
                                )
                                .opacity(motion.chipTravelling ? 1 : 0)
                                .allowsHitTesting(false)
                            }
                        }
                        .opacity(motion.visible ? 1 : 0)
                    }
                    .id(shown.id)
                    .zIndex(1)
                }
            }
            .onChange(of: request, initial: true) { _, new in
                guard let new else {
                    if shown != nil { close() }
                    return
                }
                guard new.id != shown?.id else { return }
                shown?.onCovered?()
                shown = Shown(id: new.id, content: new.content(), origin: new.origin, chip: new.chip, onCovered: new.onCovered)
                motion = Motion()
                // The next turn of the run loop: the page is built by then, so the first
                // frame of the movement only draws. Not onAppear, which a page replacing
                // another under a new id does not always get.
                DispatchQueue.main.async { grow() }
            }
    }

    /// The page's own pink, or the amber card's colour when a late chip opened it.
    private func pageFill(of shown: Shown) -> Color {
        guard shown.chip?.chip.pageKeepsCardFill == true, let fill = shown.origin?.fill else {
            return MissedDosePageStyle.background
        }
        return fill
    }

    private var isCalm: Bool { reduceMotion || PerformanceTier.current == .constrained }

    /// The origin's frame in the overlay's space. Nil while calm, so the page stays full size.
    private func originFrame(of shown: Shown, in proxy: GeometryProxy) -> CGRect? {
        guard !isCalm, let spot = shown.origin?.spot else { return nil }
        return frame(of: spot, in: proxy)
    }

    private func frame(of spot: ScreenSpot, in proxy: GeometryProxy) -> CGRect? {
        guard let frame = spot.frame, frame.width > 0, frame.height > 0 else { return nil }
        let overlay = proxy.frame(in: .global).origin
        return frame.offsetBy(dx: -overlay.x, dy: -overlay.y)
    }

    /// The chip travels only with a surface to travel with, and only when both ends are known.
    private func chipTravels(_ shown: Shown) -> Bool {
        !isCalm && shown.origin?.spot.frame != nil && shown.chip?.spot.frame != nil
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
        guard chipTravels(shown), !motion.chipTravelling else { return surface(shown) }
        // The chip goes on first, where it stands, so it rides the spring from its own frame.
        motion.chipTravelling = true
        DispatchQueue.main.async { surface(shown) }
    }

    private func surface(_ shown: Shown) {
        guard self.shown?.id == shown.id, !motion.closing else { return }
        withAnimation(GrowingSurfaceMotion.contentOut) { motion.visible = true }
        withAnimation(PillieMotion.animation(for: .surfaceOpen)) { motion.grown = true } completion: {
            // The chip has become the label: the page's own takes its place, pixel for pixel.
            guard self.shown?.id == shown.id, !motion.closing else { return }
            motion.chipTravelling = false
        }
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
        // The label leaves as the chip again, on the surface's way back.
        motion.chipTravelling = chipTravels(shown)
        // Once the content is out, the page leaves the tree, so the shrink redraws one shape.
        DispatchQueue.main.asyncAfter(deadline: .now() + GrowingSurfaceMotion.contentOutDuration) {
            guard self.shown?.id == id else { return }
            var quiet = Transaction()
            quiet.disablesAnimations = true
            withTransaction(quiet) { motion.contentGone = true }
            // The shape goes in at full size and shrinks from the next turn of the run loop.
            // Started any earlier, it would go in already at the card's size and never be seen to move.
            DispatchQueue.main.async {
                guard self.shown?.id == id else { return }
                withAnimation(PillieMotion.animation(for: .surfaceClose)) {
                    motion.grown = false
                } completion: {
                    guard self.shown?.id == id else { return }
                    withAnimation(GrowingSurfaceMotion.contentOut) { motion.visible = false } completion: { finish() }
                }
            }
        }
    }
}


/// The chip on its way between the card and the page (MOTION.md, "A card grows into a
/// screen"): it rides the surface's own progress and cross-fades into the label while it is
/// still small, so it lands as the label and leaves as the chip.
private struct MissedDoseChipTravel: View, Animatable {
    var progress: CGFloat
    let from: CGPoint
    let to: CGPoint
    let chip: MissedDoseChip
    let label: String

    @Environment(\.locale) private var locale

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    var body: some View {
        // The label is in by 70% of the way; the chip is gone by then.
        let label = min(1, max(0, (progress - 0.3) / 0.4))
        ZStack(alignment: .topLeading) {
            HomeHeaderPillFace(face: .chip(chip), locale: locale)
                .fixedSize()
                .opacity(1 - label)
            MissedDosePageLabelText(text: self.label)
                .fixedSize()
                .opacity(label)
        }
        .offset(
            x: from.x + (to.x - from.x) * progress,
            y: from.y + (to.y - from.y) * progress
        )
    }
}
