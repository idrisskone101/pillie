//
//  HistoryFold.swift
//  Pillie
//

import SwiftUI
import UIKit

/// The History month folding to one week (ENG-269). One progress value, 0 open
/// and 1 folded, drives every offset and opacity; a finger sets it directly and
/// a spring takes over on release. Layout only changes when a settle lands
/// (`isFolded`), so a frame of the fold moves layers and lays nothing out.
@MainActor
@Observable
final class HistoryFold {
    private(set) var progress: CGFloat = 0
    /// The layout the month card is in. It flips when a settle lands.
    private(set) var isFolded = false
    /// The fold is at rest on one week, so the week strip stands in for the month
    /// (feedback F4). It goes false the moment an unfold starts, where `isFolded`
    /// waits for the landing.
    private(set) var showsWeek = false
    /// Reduce Motion's fade-through.
    private(set) var veil: Double = 1

    /// Scrolls the page to its top, set by the pan surface once it finds the scroll view.
    @ObservationIgnored var scrollToTop: (() -> Void)?

    @ObservationIgnored private var dragStart: CGFloat = 0
    @ObservationIgnored private var motion: Motion?
    @ObservationIgnored private var ticker: Ticker?
    @ObservationIgnored private var fadeGeneration = 0

    private static let spring: Spring = {
        let profile = PillieMotion.profile(for: .surfaceClose)
        return Spring(response: profile.response ?? 0.42, dampingRatio: profile.dampingFraction ?? 0.9)
    }()

    var isSettling: Bool { motion != nil }

    /// Builds the display link ahead of the first movement, so that frame only moves layers.
    func prepare() {
        guard ticker == nil else { return }
        ticker = Ticker { [weak self] timestamp in self?.tick(at: timestamp) }
    }

    // MARK: - Finger

    /// A grab stops a settle where it is, so the month never jumps under the finger.
    func beginDrag() {
        stopMotion()
        dragStart = progress
        hideWeek()
    }

    /// `translation` is the finger's travel since the grab, positive downward.
    func drag(translation: CGFloat, travel: CGFloat) {
        guard travel > 0 else { return }
        progress = HistoryFoldGeometry.clamped(dragStart - translation / travel)
    }

    /// `upwardVelocity` is the finger's speed in points a second, positive for a pull up.
    func endDrag(upwardVelocity: CGFloat, travel: CGFloat) {
        guard travel > 0 else { return }
        settle(
            folded: HistoryFoldRelease.settlesFolded(progress: progress, upwardVelocity: upwardVelocity),
            velocity: upwardVelocity / travel
        )
    }

    // MARK: - Taps

    func toggle(reduceMotion: Bool) {
        let target = motion.map { !$0.folds } ?? !isFolded
        if !target { scrollToTop?() }
        if reduceMotion {
            fadeThrough(folded: target)
        } else {
            settle(folded: target, velocity: 0)
        }
    }

    /// `velocity` is in progress a second, positive toward folded.
    func settle(folded: Bool, velocity: CGFloat) {
        let target: CGFloat = folded ? 1 : 0
        guard progress != target else {
            land(folded: folded)
            return
        }
        prepare()
        hideWeek()
        motion = .spring(from: progress, to: target, velocity: velocity, start: nil)
        ticker?.isPaused = false
    }

    /// Shows a progress with no animation and no layout flip between the two ends.
    func pin(progress value: CGFloat) {
        stopMotion()
        let value = HistoryFoldGeometry.clamped(value)
        if value == 0 || value == 1 {
            land(folded: value == 1)
        } else {
            hideWeek()
            progress = value
        }
    }

    /// Nothing travels with Reduce Motion: month and week cross-fade in 200 ms.
    private func fadeThrough(folded: Bool) {
        stopMotion()
        fadeGeneration += 1
        let generation = fadeGeneration
        withAnimation(.linear(duration: 0.1)) { veil = 0 }
        Task { @MainActor [weak self] in
            try? await Task.sleep(for: .milliseconds(100))
            guard let self, self.fadeGeneration == generation else { return }
            self.land(folded: folded)
            withAnimation(.linear(duration: 0.1)) { self.veil = 1 }
        }
    }

    // MARK: - Settle

    private enum Motion {
        case spring(from: CGFloat, to: CGFloat, velocity: CGFloat, start: CFTimeInterval?)
        #if DEBUG || PILLIE_FRAME_PROBE
        case scriptedDrag(from: CGFloat, to: CGFloat, travel: CGFloat, start: CFTimeInterval?)
        #endif

        var folds: Bool {
            switch self {
            case .spring(_, let to, _, _): to == 1
            #if DEBUG || PILLIE_FRAME_PROBE
            case .scriptedDrag(_, let to, _, _): to > 0.5
            #endif
            }
        }
    }

    private func tick(at timestamp: CFTimeInterval) {
        switch motion {
        case .spring(let from, let to, let velocity, let start):
            guard let start else {
                motion = .spring(from: from, to: to, velocity: velocity, start: timestamp)
                return
            }
            let time = timestamp - start
            let value = Self.spring.value(fromValue: from, toValue: to, initialVelocity: velocity, time: time)
            let duration = Self.spring.settlingDuration(fromValue: from, toValue: to, initialVelocity: velocity, epsilon: 0.001)
            // A flick can carry the spring past its end. The fold stops there, with no bounce.
            let passed = to > from ? value >= to : value <= to
            if passed || time >= duration {
                land(folded: to == 1)
            } else {
                progress = HistoryFoldGeometry.clamped(value)
            }
        #if DEBUG || PILLIE_FRAME_PROBE
        case .scriptedDrag(let from, let to, let travel, let start):
            guard let start else {
                motion = .scriptedDrag(from: from, to: to, travel: travel, start: timestamp)
                return
            }
            let fraction = min((timestamp - start) / Self.scriptedDragDuration, 1)
            progress = from + (to - from) * fraction
            if fraction >= 1 {
                motion = nil
                let speed = abs(to - from) * travel / Self.scriptedDragDuration
                endDrag(upwardVelocity: to > from ? speed : -speed, travel: travel)
            }
        #endif
        case nil:
            ticker?.isPaused = true
        }
    }

    private func land(folded: Bool) {
        motion = nil
        ticker?.isPaused = true
        progress = folded ? 1 : 0
        isFolded = folded
        if showsWeek != folded { showsWeek = folded }
    }

    private func hideWeek() {
        if showsWeek { showsWeek = false }
    }

    private func stopMotion() {
        motion = nil
        ticker?.isPaused = true
        fadeGeneration += 1
        if veil != 1 { veil = 1 }
    }

    #if DEBUG || PILLIE_FRAME_PROBE
    private static let scriptedDragDuration: CFTimeInterval = 0.3

    /// The frame probe's stand-in for a finger: progress moves most of the way at a
    /// steady speed, one step a frame, then releases into the spring.
    func runScriptedDrag(folding: Bool, travel: CGFloat) {
        beginDrag()
        prepare()
        motion = .scriptedDrag(from: progress, to: folding ? 0.7 : 0.3, travel: travel, start: nil)
        ticker?.isPaused = false
    }
    #endif
}

/// A paused display link that runs only while the fold settles.
@MainActor
private final class Ticker: NSObject {
    private var link: CADisplayLink?
    private let onTick: (CFTimeInterval) -> Void

    init(onTick: @escaping (CFTimeInterval) -> Void) {
        self.onTick = onTick
        super.init()
        let link = CADisplayLink(target: self, selector: #selector(step(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        link.isPaused = true
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    var isPaused: Bool {
        get { link?.isPaused ?? true }
        set { link?.isPaused = newValue }
    }

    @objc private func step(_ link: CADisplayLink) {
        onTick(link.targetTimestamp)
    }
}

// MARK: - What the progress moves

/// The week rows' window: it closes from the month's height to one row, and
/// rows that leave slide out under its top edge, the bottom of the weekday letters.
struct HistoryFoldWeeksClip: ViewModifier {
    let fold: HistoryFold
    let weekCount: Int

    func body(content: Content) -> some View {
        let geometry = HistoryFoldGeometry(weekCount: weekCount, stayIndex: 0)
        content
            .frame(
                height: geometry.viewportHeight(at: fold.progress)
                    + HistoryMonthMetrics.clipOutsetTop + HistoryMonthMetrics.selectionOutset,
                alignment: .top
            )
            .clipped()
            .opacity(fold.veil)
    }
}

/// Moves a month's rows up together until the staying week sits under the
/// weekday letters. Weeks above it slide out under the clip. Weeks below fade
/// where they stand: the card's white comes up over them, one layer for the lot.
struct HistoryFoldWeeksLift: ViewModifier {
    let fold: HistoryFold
    let stayIndex: Int

    func body(content: Content) -> some View {
        let outset = HistoryMonthMetrics.selectionOutset
        content
            .overlay {
                PillieTheme.cardWhite
                    .padding(.top, HistoryFoldGeometry.rowPitch * CGFloat(stayIndex + 1) - HistoryFoldGeometry.rowSpacing / 2)
                    .padding(.horizontal, -outset)
                    .padding(.bottom, -outset)
                    .opacity(1 - HistoryFoldGeometry.weeksBelowOpacity(at: fold.progress))
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
            .offset(y: -HistoryFoldGeometry.rowPitch * CGFloat(stayIndex) * fold.progress)
    }
}

/// One of the two strips, the month or the week. At rest on a week, the week
/// strip is drawn, takes the touches and is read by VoiceOver; the month under
/// it is none of those. They swap on the frame a fold lands or an unfold starts,
/// with no fade: the strip's week is drawn exactly where the month's staying
/// row is. This view reads the fold so the host's body does not, and the swap
/// redraws nothing else.
struct HistoryFoldStrip: View {
    enum Kind {
        case month
        case week
    }

    let fold: HistoryFold
    let kind: Kind
    let pager: HistoryMonthPager

    var body: some View {
        let shows = fold.showsWeek == (kind == .week)
        var pager = pager
        // One flag on one UIKit view: hiding each day button cost a fold its frames.
        pager.isHiddenFromAccessibility = !shows
        return pager
            .opacity(shows ? 1 : 0)
            .allowsHitTesting(shows)
    }
}

/// The other month's days in a week that crosses a month edge, drawn over the
/// folding month. They ride with its staying row and fade in as the fold closes,
/// out as it opens. Once the fold is at rest the strip draws them instead.
struct HistoryFoldArrival: ViewModifier {
    let fold: HistoryFold
    let stayIndex: Int
    let isActive: Bool

    func body(content: Content) -> some View {
        if isActive {
            content
                .opacity(fold.showsWeek ? 0 : HistoryFoldGeometry.arrivingDaysOpacity(at: fold.progress))
                .offset(y: HistoryFoldGeometry.rowPitch * CGFloat(stayIndex) * (1 - fold.progress))
        } else {
            content
        }
    }
}

/// The grabber, the day card and the day list ride up with the finger, one point per point.
struct HistoryFoldLowerLift: ViewModifier {
    let fold: HistoryFold
    let travel: CGFloat

    func body(content: Content) -> some View {
        content
            .offset(y: travel * ((fold.isFolded ? 1 : 0) - fold.progress))
            .opacity(fold.veil)
    }
}

/// The day list is uncovered by the card's bottom edge as it fades in.
struct HistoryFoldListReveal: ViewModifier {
    let fold: HistoryFold
    let height: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(height: fold.progress * height, alignment: .top)
            .clipped()
            .opacity(HistoryFoldGeometry.listOpacity(at: fold.progress))
            .allowsHitTesting(fold.isFolded)
            .accessibilityHidden(!fold.isFolded)
    }
}

/// The white month card. Its bottom edge travels in a straight line between the
/// open card and the folded one, whatever layout the content is in.
struct HistoryFoldCardBackground: ViewModifier {
    let fold: HistoryFold
    let travel: CGFloat
    let listHeight: CGFloat

    func body(content: Content) -> some View {
        content.background {
            RoundedRectangle(cornerRadius: 32, style: .continuous)
                .fill(PillieTheme.cardWhite)
                .shadow(color: PillieTheme.textPrimary.opacity(0.06), radius: 10, y: 8)
                .padding(.bottom, -(fold.progress - (fold.isFolded ? 1 : 0)) * (listHeight - travel))
        }
    }
}

// MARK: - The pull

/// A vertical pan on the surrounding scroll view that folds and unfolds the
/// month. It begins only for a pull up on the open month card, a pull down on
/// the folded one while the page is at its top, or a grab while the fold is
/// settling; every other drag fails it at once and scrolls the page as before.
struct HistoryFoldPanSurface: UIViewRepresentable {
    let fold: HistoryFold
    var travel: CGFloat
    var reduceMotion: Bool

    func makeCoordinator() -> Coordinator {
        Coordinator(fold: fold)
    }

    func makeUIView(context: Context) -> FoldSurfaceView {
        let view = FoldSurfaceView()
        view.backgroundColor = .clear
        view.isAccessibilityElement = false
        view.isUserInteractionEnabled = false
        context.coordinator.surfaceView = view
        view.didMoveToWindowHandler = { [weak view, weak coordinator = context.coordinator] in
            guard let view, let coordinator else { return }
            coordinator.attach(toScrollViewFrom: view)
        }
        return view
    }

    func updateUIView(_ uiView: FoldSurfaceView, context: Context) {
        context.coordinator.travel = travel
        context.coordinator.reduceMotion = reduceMotion
        context.coordinator.attach(toScrollViewFrom: uiView)
    }

    static func dismantleUIView(_ uiView: FoldSurfaceView, coordinator: Coordinator) {
        coordinator.tearDown()
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        let fold: HistoryFold
        var travel: CGFloat = 0
        var reduceMotion = false
        let panGesture = UIPanGestureRecognizer()
        weak var surfaceView: UIView?
        private weak var scrollView: UIScrollView?
        private var switchedThisPull = false

        init(fold: HistoryFold) {
            self.fold = fold
            super.init()
            panGesture.addTarget(self, action: #selector(handlePan(_:)))
            panGesture.delegate = self
            panGesture.cancelsTouchesInView = true
        }

        func attach(toScrollViewFrom view: UIView) {
            var ancestor = view.superview
            while let candidate = ancestor {
                if let found = candidate as? UIScrollView {
                    guard scrollView !== found else { return }
                    detach()
                    found.addGestureRecognizer(panGesture)
                    found.panGestureRecognizer.require(toFail: panGesture)
                    scrollView = found
                    fold.scrollToTop = { [weak found] in
                        guard let found, found.contentOffset.y > -found.adjustedContentInset.top else { return }
                        found.setContentOffset(CGPoint(x: 0, y: -found.adjustedContentInset.top), animated: true)
                    }
                    return
                }
                ancestor = candidate.superview
            }
        }

        func detach() {
            scrollView?.removeGestureRecognizer(panGesture)
            scrollView = nil
        }

        func tearDown() {
            detach()
            panGesture.removeTarget(self, action: nil)
        }

        func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
            guard let pan = gestureRecognizer as? UIPanGestureRecognizer,
                  let surfaceView, let scrollView, travel > 0,
                  surfaceView.bounds.contains(pan.location(in: surfaceView)) else {
                return false
            }
            let velocity = pan.velocity(in: scrollView)
            guard abs(velocity.y) > abs(velocity.x) else { return false }
            if fold.isSettling { return true }
            if fold.isFolded {
                let atTop = scrollView.contentOffset.y <= -scrollView.adjustedContentInset.top + 0.5
                return velocity.y > 0 && atTop
            }
            return velocity.y < 0
        }

        func gestureRecognizer(
            _ gestureRecognizer: UIGestureRecognizer,
            shouldRecognizeSimultaneouslyWith otherGestureRecognizer: UIGestureRecognizer
        ) -> Bool {
            false
        }

        @objc func handlePan(_ gesture: UIPanGestureRecognizer) {
            let translation = gesture.translation(in: gesture.view).y
            if reduceMotion {
                handleReducedMotionPull(gesture, translation: translation)
                return
            }
            switch gesture.state {
            case .began:
                fold.beginDrag()
                fold.drag(translation: translation, travel: travel)
            case .changed:
                fold.drag(translation: translation, travel: travel)
            case .ended:
                fold.endDrag(upwardVelocity: -gesture.velocity(in: gesture.view).y, travel: travel)
            case .cancelled, .failed:
                fold.endDrag(upwardVelocity: 0, travel: travel)
            case .possible:
                break
            @unknown default:
                fold.endDrag(upwardVelocity: 0, travel: travel)
            }
        }

        private func handleReducedMotionPull(_ gesture: UIPanGestureRecognizer, translation: CGFloat) {
            // A quick pull can begin and end with no change between, so every state is checked.
            if gesture.state == .began { switchedThisPull = false }
            guard !switchedThisPull, [.began, .changed, .ended].contains(gesture.state) else { return }
            let pull = fold.isFolded ? translation : -translation
            guard pull >= HistoryFoldRelease.reduceMotionPull else { return }
            switchedThisPull = true
            fold.toggle(reduceMotion: true)
        }
    }
}

final class FoldSurfaceView: UIView {
    var didMoveToWindowHandler: (() -> Void)?

    override func didMoveToWindow() {
        super.didMoveToWindow()
        didMoveToWindowHandler?()
    }
}
