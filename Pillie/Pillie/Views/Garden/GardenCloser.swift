import Observation
import os
import SwiftUI

/// Stepping closer to a shelf and back (board section 7, timings from `docs/design/MOTION.md`).
/// The shelf is the one thing that travels: it grows about the pot she tapped on Surface open
/// and shrinks home on Surface close. On the way in the wall fades where it stands, and what is
/// new up close fades in after it. On the way back the wall comes in with the shelf's travel, so
/// it is whole as the shelf lands. With calm motion nothing travels and the two views cross-fade.
@MainActor
@Observable
final class GardenCloser {
    enum Phase: Equatable {
        case wall
        /// A finger is down on a shelf, which dips under it.
        case pressed(GardenCloseUp)
        case near(GardenCloseUp)
        /// On the way back to the wall, from up close or from a press that became a scroll.
        case leaving(GardenCloseUp)
    }

    private(set) var phase = Phase.wall
    /// The pot the shelf grows about, and the one in the middle up close.
    private(set) var column = 0
    private(set) var travel: CGFloat = 0
    private(set) var press: CGFloat = 0
    private(set) var slide: CGFloat = 0
    /// Stored, not derived from `travel`, and changed in the same animation as `travel`: the
    /// screen only animates what it had already read, and it reads this one.
    private(set) var wallOpacity: CGFloat = 1
    /// The wall has faded out under the shelf up close, so it need not be drawn.
    private(set) var coversWall = false
    private(set) var showsChrome = false
    /// The travelling shelf. With calm motion it fades in up close while the wall keeps its own.
    private(set) var shelfOpacity: CGFloat = 1
    private(set) var isPinching = false

    /// Reduce Motion is on. Watched, so the scene hears when `calmMotion` changes.
    var reducesMotion = false
    #if DEBUG
    /// `pillie://debug/garden?rm=1` steps closer as with Reduce Motion, so a flow can show the fade.
    static var debugCalmMotion = false
    var calmMotion: Bool { reducesMotion || Self.debugCalmMotion }
    #else
    var calmMotion: Bool { reducesMotion }
    #endif
    /// Fades the tab capsule out from under the close view, and back.
    @ObservationIgnored var onCover: (Bool) -> Void = { _ in }
    @ObservationIgnored private var drag: Drag?
    @ObservationIgnored private var landing: Landing?
    /// Where the shelf is drawn this frame, which trails `slide` while it settles (`GardenSlideOffset`).
    @ObservationIgnored var drawnSlide: CGFloat = 0

    /// A finger down on a shelf that has not yet held still long enough to press it.
    private struct Landing {
        let closeUp: GardenCloseUp
        let column: Int
        let wait: Task<Void, Never>
    }

    /// How long a finger rests on a shelf before it dips, as long as a scroll view waits before
    /// it highlights what is under a finger. One that moves first is scrolling and never dips it.
    private static let pressDelay = Duration.milliseconds(150)

    private struct Drag {
        let slides: Bool
        let startX: CGFloat
        let startSlide: CGFloat
    }

    var closeUp: GardenCloseUp? {
        switch phase {
        case .wall: nil
        case .pressed(let closeUp), .near(let closeUp), .leaving(let closeUp): closeUp
        }
    }

    var isNear: Bool {
        if case .near = phase { true } else { false }
    }

    /// The shelf the wall leaves out because it is drawn on its way.
    var shelfAway: Int? { calmMotion ? nil : closeUp?.shelf }

    /// Where scene points are on screen now. `wallOrigin` is the scene's corner on the wall.
    func camera(wallOrigin: CGPoint) -> GardenCamera {
        guard let closeUp else { return GardenCamera(offset: wallOrigin) }
        return closeUp.camera(travel: travel, press: press, slide: slide, column: column, wallOrigin: wallOrigin)
    }

    // MARK: - In

    /// A finger lands on the wall at a scene point. The shelf under it dips once the finger has
    /// held still for `pressDelay`.
    func pressDown(at point: CGPoint, on scene: GardenScene, screen: CGSize) {
        _ = dropLanding()
        let layout = scene.layout
        guard phase == .wall, screen.width > 0, !scene.isScrolling,
              let shelf = scene.shelvesInView.first(where: { (layout.rowTop($0)..<layout.rowTop($0) + layout.rowHeight).contains(point.y) })
        else { return }
        let closeUp = GardenCloseUp(layout: layout, shelf: shelf, screen: screen)
        let wait = Task { [weak self] in
            try? await Task.sleep(for: Self.pressDelay)
            guard !Task.isCancelled, let self, let landing, phase == .wall else { return }
            self.landing = nil
            begin(landing.closeUp, column: landing.column, on: scene)
            dip(landing.closeUp)
        }
        landing = Landing(closeUp: closeUp, column: closeUp.column(atSceneX: point.x), wait: wait)
    }

    /// Forgets a finger that has not pressed its shelf yet, and hands it back.
    private func dropLanding() -> Landing? {
        defer { landing = nil }
        landing?.wait.cancel()
        return landing
    }

    /// VoiceOver's Step closer: up close to the pot's shelf with the pot in the middle, the way a
    /// tap on it goes.
    func stepCloser(to pot: Int, on scene: GardenScene, screen: CGSize) {
        guard phase == .wall, screen.width > 0, scene.layout.potCount > pot else { return }
        let closeUp = GardenCloseUp(layout: scene.layout, shelf: pot / Garden.potsPerShelf, screen: screen)
        begin(closeUp, column: pot % Garden.potsPerShelf, on: scene)
        release(on: scene)
    }

    private func begin(_ closeUp: GardenCloseUp, column: Int, on scene: GardenScene) {
        phase = .pressed(closeUp)
        self.column = column
        slide = closeUp.stop(column: column)
        travel = 0
        shelfOpacity = calmMotion ? 0 : 1
        scene.feedback.prepare()
    }

    private func dip(_ closeUp: GardenCloseUp) {
        Self.log.debug("shelf \(closeUp.shelf) pressed")
        guard !calmMotion else { return }
        withAnimation(PillieMotion.animation(for: .commitSpring)) { press = 1 }
    }

    /// The finger moved off: it is a scroll or a brush through the leaves, not a tap.
    func cancelPress(on scene: GardenScene) {
        _ = dropLanding()
        guard case .pressed(let closeUp) = phase else { return }
        Self.log.debug("shelf \(closeUp.shelf) press cancelled")
        phase = .leaving(closeUp)
        withAnimation(PillieMotion.animation(for: .commitSpring, accessibilityReduceMotion: calmMotion)) {
            press = 0
        } completion: { [weak self] in
            self?.land(closeUp, on: scene)
        }
    }

    /// The finger lifted where it landed: step closer. A quick tap steps closer without the dip.
    func release(on scene: GardenScene) {
        if let landing = dropLanding() {
            begin(landing.closeUp, column: landing.column, on: scene)
        }
        guard case .pressed(let closeUp) = phase else { return }
        phase = .near(closeUp)
        onCover(true)
        scene.look(at: (closeUp.shelf, closeUp.scale))
        scene.feedback.lift()
        if calmMotion {
            withoutAnimation {
                travel = 1
                press = 0
            }
            withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: true)) {
                shelfOpacity = 1
                wallOpacity = 0
            } completion: { [weak self] in
                self?.coverWall()
            }
        } else {
            withAnimation(.easeOut(duration: 0.12)) { wallOpacity = 0 } completion: { [weak self] in self?.coverWall() }
            withAnimation(PillieMotion.animation(for: .surfaceOpen)) {
                travel = 1
                press = 0
            }
        }
        showsChrome = true
    }

    private func coverWall() {
        guard isNear, !isPinching else { return }
        coversWall = true
    }

    // MARK: - Out

    /// What was new fades quickly as the shelf starts home, and the wall comes in as it shrinks.
    /// A soft tap as it sets off, and a firmer one as the shelf settles in its place on the wall.
    func stepBack(on scene: GardenScene) {
        guard case .near(let closeUp) = phase else { return }
        phase = .leaving(closeUp)
        coversWall = false
        drag = nil
        isPinching = false
        scene.liftFinger()
        scene.dropCan()
        scene.dropShears()
        onCover(false)
        showsChrome = false
        scene.feedback.stepsBack()
        if calmMotion {
            withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: true)) {
                shelfOpacity = 0
                wallOpacity = 1
            } completion: { [weak self] in
                self?.land(closeUp, on: scene)
            }
        } else if travel == 0 {
            // A pinch already brought it all the way home.
            scene.feedback.seated()
            land(closeUp, on: scene)
        } else {
            withAnimation(PillieMotion.animation(for: .surfaceClose)) {
                travel = 0
                wallOpacity = 1
            } completion: { [weak self] in
                guard let self, phase == .leaving(closeUp) else { return }
                scene.feedback.seated()
                land(closeUp, on: scene)
            }
        }
    }

    /// The shelf is home: the wall draws it again.
    private func land(_ closeUp: GardenCloseUp, on scene: GardenScene) {
        guard phase == .leaving(closeUp) else { return }
        withoutAnimation {
            phase = .wall
            coversWall = false
            travel = 0
            press = 0
            shelfOpacity = 1
            wallOpacity = 1
        }
        scene.look(at: nil)
    }

    /// The garden or the screen changed under the close view: back to the wall at once.
    func reset(on scene: GardenScene) {
        _ = dropLanding()
        guard let closeUp else { return }
        if isNear { onCover(false) }
        showsChrome = false
        drag = nil
        isPinching = false
        phase = .leaving(closeUp)
        land(closeUp, on: scene)
    }

    // MARK: - Along the shelf

    /// A finger up close. One that lands on a plant takes hold of it and pulls it. Anywhere else,
    /// in the air, on the pots or on the board, it carries the shelf along point for point.
    func touch(at point: CGPoint, velocity: CGVector, on scene: GardenScene) {
        guard case .near(let closeUp) = phase, !isPinching else { return }
        if drag == nil, drawnSlide != slide {
            // Caught while it settles: carry on from where it is drawn.
            withoutAnimation { slide = drawnSlide }
        }
        let drag = drag ?? Drag(slides: !scene.takesHold(at: closeUp.camera(slide: slide).scene(point)), startX: point.x, startSlide: slide)
        self.drag = drag
        guard drag.slides else {
            let scale = closeUp.scale
            scene.touch(at: closeUp.camera(slide: slide).scene(point), velocity: CGVector(dx: velocity.dx / scale, dy: velocity.dy / scale))
            return
        }
        slide = closeUp.slide(dragged: drag.startSlide - (point.x - drag.startX))
        scene.slid()
        let nearest = closeUp.column(atSlide: slide)
        if nearest != column {
            column = nearest
            scene.feedback.brush()
        }
    }

    /// The finger lifts at `velocity`. A slid shelf settles on the nearest pot, and a flick goes on at least one pot.
    func lift(velocity: CGVector, on scene: GardenScene) {
        scene.liftFinger()
        if isPinching { restoreFromPinch() }
        guard case .near(let closeUp) = phase, let drag else { return }
        self.drag = nil
        let target = drag.slides ? closeUp.landing(fromSlide: slide, velocity: velocity.dx) : closeUp.column(atSlide: slide)
        settle(on: target, of: closeUp, fingerVelocity: drag.slides ? velocity.dx : 0)
        if target != column { scene.feedback.brush() }
        column = target
    }

    /// VoiceOver's swipe up or down on the dots: the next pot along comes to the middle.
    func show(column target: Int) {
        guard case .near(let closeUp) = phase, (0..<Garden.potsPerShelf).contains(target) else { return }
        settle(on: target, of: closeUp, fingerVelocity: 0)
        column = target
    }

    /// Surface close, starting from the finger's speed.
    private func settle(on target: Int, of closeUp: GardenCloseUp, fingerVelocity: CGFloat) {
        let stop = closeUp.stop(column: target)
        let distance = stop - slide
        guard abs(distance) > 0.5 else { return }
        guard !calmMotion else {
            withAnimation(PillieMotion.animation(for: .surfaceClose, accessibilityReduceMotion: true)) { slide = stop }
            return
        }
        let spring = GardenCloseUp.settle(fingerVelocity: fingerVelocity, distance: distance)
        withAnimation(.interpolatingSpring(stiffness: spring.stiffness, damping: spring.damping, initialVelocity: spring.initialVelocity)) {
            slide = stop
        }
    }

    // MARK: - Pinch

    /// Two fingers closing shrink the shelf toward the wall under them.
    func pinch(_ magnification: CGFloat) {
        guard case .near(let closeUp) = phase, !calmMotion else { return }
        if !isPinching {
            isPinching = true
            coversWall = false
            drag = nil
            showsChrome = false
        }
        let scale = closeUp.scale
        guard scale > 1 else { return }
        travel = min(max((magnification * scale - 1) / (scale - 1), 0), 1)
        wallOpacity = 1 - travel
    }

    func endPinch(_ magnification: CGFloat, on scene: GardenScene) {
        guard isNear else { return }
        if magnification < 0.8 {
            stepBack(on: scene)
        } else {
            restoreFromPinch()
        }
    }

    /// A pinch that let go, or was taken away, before it went far: back up close, on a pot.
    private func restoreFromPinch() {
        guard case .near(let closeUp) = phase else { return }
        showsChrome = true
        withAnimation(PillieMotion.animation(for: .surfaceClose, accessibilityReduceMotion: calmMotion)) {
            travel = 1
            wallOpacity = 0
        } completion: { [weak self] in
            self?.coverWall()
        }
        isPinching = false
        column = closeUp.column(atSlide: slide)
        settle(on: column, of: closeUp, fingerVelocity: 0)
    }

    private static let log = Logger(subsystem: "com.idrisskone.pillie", category: "garden")
}

private func withoutAnimation(_ change: () -> Void) {
    var transaction = Transaction()
    transaction.disablesAnimations = true
    withTransaction(transaction, change)
}
