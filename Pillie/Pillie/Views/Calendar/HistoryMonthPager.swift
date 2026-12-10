//
//  HistoryMonthPager.swift
//  Pillie
//

import SwiftUI
import UIKit

/// What one page of the strip holds: a month open, a week folded (feedback F4).
/// A page is named by the first day of its month or week.
enum HistoryPagerUnit {
    case month
    case week

    func date(byAdding value: Int, to date: Date, calendar: Calendar = .current) -> Date {
        switch self {
        case .month: MonthCursor.month(byAdding: value, to: date, calendar: calendar)
        case .week: HistoryWeekCursor.week(byAdding: value, to: date, calendar: calendar)
        }
    }
}

/// Drives a History strip, months or weeks, through UIKit transforms so a swipe
/// is interpolated by the render server instead of SwiftUI's `dragOffset`.
@MainActor
final class HistoryMonthPagerControl {
    weak var controller: HistoryMonthPagerViewController?

    func updateDrag(_ translation: CGFloat) {
        controller?.updateDrag(translation)
    }

    func endDrag(translation: CGFloat, velocity: CGFloat) {
        controller?.endDrag(translation: translation, velocity: velocity)
    }

    func cancelDrag() {
        controller?.cancelDrag()
    }

    func navigate(by delta: Int) {
        controller?.navigate(by: delta)
    }

    /// Slides one page toward `date` and lands on it, however far away it is.
    /// False when the strip is busy or already there.
    @discardableResult
    func jump(to date: Date) -> Bool {
        controller?.jump(to: date) ?? false
    }
}

/// Three-page window after a settle. The host sliding off-screen is rebound
/// to the page past the new centre so the next swipe already has that grid.
/// The window is rebuilt around the page that slid in, which after a jump is
/// not the old centre's neighbour.
struct HistoryMonthRecyclePlan: Equatable {
    var months: [Date]
    var boundMonths: [Date?]
    var incomingIndex: Int
    var incomingMonth: Date

    var centerNeedsBind: Bool {
        guard months.indices.contains(1), boundMonths.indices.contains(1) else {
            return true
        }
        return boundMonths[1] != months[1]
    }

    static func outgoingIndex(for delta: Int) -> Int {
        delta > 0 ? 0 : 2
    }

    static func apply(
        delta: Int,
        months: [Date],
        boundMonths: [Date?],
        unit: HistoryPagerUnit = .month,
        calendar: Calendar = .current
    ) -> HistoryMonthRecyclePlan {
        let bounds = boundMonths.count == 3
            ? boundMonths
            : [Date?](repeating: nil, count: 3)
        let center = months[delta > 0 ? 2 : 0]
        let before = unit.date(byAdding: -1, to: center, calendar: calendar)
        let after = unit.date(byAdding: 1, to: center, calendar: calendar)
        if delta > 0 {
            return HistoryMonthRecyclePlan(
                months: [before, center, after],
                boundMonths: [bounds[1], bounds[2], bounds[0]],
                incomingIndex: 2,
                incomingMonth: after
            )
        }
        return HistoryMonthRecyclePlan(
            months: [before, center, after],
            boundMonths: [bounds[2], bounds[0], bounds[1]],
            incomingIndex: 0,
            incomingMonth: before
        )
    }
}

/// A month change in progress (Dec 3, 2026, direction A "Ink"). The page slides
/// as before; the month being left pulls its runs back into their first day by
/// the middle of the swipe, and the month arriving draws them on, left to right,
/// over the second part. Runs read it, so a frame of a swipe redraws only runs.
@MainActor
@Observable
final class HistoryMonthTurn {
    private(set) var leaving: String?
    private(set) var arriving: String?
    /// How far the page has travelled toward the arriving month, 0 to 1.
    private(set) var progress: CGFloat = 0

    /// How much of a month's runs are drawn. Months not taking part are whole.
    func drawn(forMonth id: String) -> CGFloat {
        if id == arriving { return Self.arrivingDrawn(at: progress) }
        if id == leaving { return Self.leavingDrawn(at: progress) }
        return 1
    }

    static func arrivingDrawn(at progress: CGFloat) -> CGFloat {
        ramp(progress, from: 0.3, to: 1)
    }

    static func leavingDrawn(at progress: CGFloat) -> CGFloat {
        1 - ramp(progress, from: 0, to: 0.5)
    }

    func update(leaving: String, arriving: String, progress: CGFloat) {
        if self.leaving != leaving { self.leaving = leaving }
        if self.arriving != arriving { self.arriving = arriving }
        let progress = min(max(progress, 0), 1)
        if self.progress != progress { self.progress = progress }
    }

    func update(progress: CGFloat) {
        let progress = min(max(progress, 0), 1)
        if self.progress != progress { self.progress = progress }
    }

    func end() {
        if leaving != nil { leaving = nil }
        if arriving != nil { arriving = nil }
        if progress != 0 { progress = 0 }
    }

    private static func ramp(_ progress: CGFloat, from start: CGFloat, to end: CGFloat) -> CGFloat {
        min(max((progress - start) / (end - start), 0), 1)
    }
}

struct HistoryMonthPager: UIViewControllerRepresentable {
    var unit: HistoryPagerUnit = .month
    /// The first day of the month or week on the centre page.
    var displayedMonth: Date
    /// Bumped by the host whenever its month models were rebuilt.
    var generation: Int
    var makePage: (Date) -> AnyView
    var control: HistoryMonthPagerControl
    /// Months only: the runs draw on and pull back as the page slides.
    var turn: HistoryMonthTurn?
    var onCommit: (Date) -> Void
    var onSettle: () -> Void
    var constrainedMotion: Bool
    var reduceMotion: Bool
    /// Set by `HistoryFoldStrip` for the strip that is not showing.
    var isHiddenFromAccessibility = false

    func makeUIViewController(context: Context) -> HistoryMonthPagerViewController {
        let controller = HistoryMonthPagerViewController()
        control.controller = controller
        bind(controller, context: context)
        controller.configure(
            current: displayedMonth,
            generation: generation,
            makePage: makePage
        )
        return controller
    }

    func updateUIViewController(_ controller: HistoryMonthPagerViewController, context: Context) {
        control.controller = controller
        bind(controller, context: context)
        controller.configure(
            current: displayedMonth,
            generation: generation,
            makePage: makePage
        )
    }

    private func bind(_ controller: HistoryMonthPagerViewController, context: Context) {
        controller.unit = unit
        controller.turn = turn
        controller.view.accessibilityElementsHidden = isHiddenFromAccessibility
        controller.onCommit = onCommit
        controller.onSettle = onSettle
        controller.constrainedMotion = constrainedMotion
        controller.reduceMotion = reduceMotion
        controller.isRightToLeft = context.environment.layoutDirection == .rightToLeft
    }
}

final class HistoryMonthPagerViewController: UIViewController {
    var onCommit: ((Date) -> Void)?
    var onSettle: (() -> Void)?
    var unit = HistoryPagerUnit.month
    var constrainedMotion = false
    /// Months cross-fade in place instead of sliding, and the finger moves nothing.
    var reduceMotion = false
    /// Right to left, the next month waits on the left and a swipe to the right shows it.
    var isRightToLeft = false {
        didSet {
            guard isRightToLeft != oldValue, animator == nil, !isDragging else { return }
            layoutStrip(preservingOffset: false)
        }
    }

    /// The screen direction the strip moves to show the next month.
    private var forward: CGFloat { isRightToLeft ? -1 : 1 }

    private let strip = UIView()
    private var hosts: [UIHostingController<AnyView>] = []
    private var months: [Date] = []
    private var generation = -1
    private var makePage: (Date) -> AnyView = { _ in AnyView(EmptyView()) }
    private var animator: UIViewPropertyAnimator?
    private var isDragging = false
    private var boundMonths: [Date?] = []
    var turn: HistoryMonthTurn?
    /// Reads the sliding strip each frame of a settle so the runs keep drawing with it.
    private var turnLink: CADisplayLink?

    /// Reduce Motion and constrained devices keep the plain slide, with whole runs.
    private var drawsRuns: Bool {
        turn != nil && !reduceMotion && !constrainedMotion
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .clear
        view.clipsToBounds = true
        strip.backgroundColor = .clear
        view.addSubview(strip)

        hosts = (0..<3).map { _ in
            let host = UIHostingController(rootView: AnyView(EmptyView()))
            host.safeAreaRegions = []
            host.view.backgroundColor = .clear
            host.view.isOpaque = false
            addChild(host)
            strip.addSubview(host.view)
            host.didMove(toParent: self)
            return host
        }
        boundMonths = Array(repeating: nil, count: hosts.count)

        if months.count == 3 {
            refreshHosts()
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        layoutStrip(preservingOffset: true)
    }

    func configure(
        current: Date,
        generation: Int,
        makePage: @escaping (Date) -> AnyView
    ) {
        self.makePage = makePage
        let pages = [
            unit.date(byAdding: -1, to: current),
            current,
            unit.date(byAdding: 1, to: current),
        ]
        let monthsChanged = months != pages
        let dataChanged = self.generation != generation
        self.generation = generation
        if dataChanged {
            // A bound page is only current for the data it was built from.
            boundMonths = [Date?](repeating: nil, count: 3)
        }

        guard animator == nil, !isDragging else { return }
        guard monthsChanged || dataChanged || hosts.contains(where: { $0.view.superview == nil }) else {
            return
        }
        months = pages
        DispatchQueue.main.async { [weak self] in
            guard let self, self.animator == nil, !self.isDragging else { return }
            self.refreshHosts()
            self.layoutStrip(preservingOffset: false)
        }
    }

    func updateDrag(_ translation: CGFloat) {
        guard animator == nil else { return }
        if !isDragging {
            ensureNeighborsBound()
        }
        isDragging = true
        guard !reduceMotion else { return }
        strip.transform = CGAffineTransform(translationX: translation, y: 0)
        if drawsRuns, translation != 0, months.count == 3 {
            let towardsNext = (translation < 0) == !isRightToLeft
            turn?.update(
                leaving: MonthCursor.identity(for: months[1]),
                arriving: MonthCursor.identity(for: months[towardsNext ? 2 : 0]),
                progress: abs(translation) / max(view.bounds.width, 1)
            )
        }
    }

    func endDrag(translation: CGFloat, velocity: CGFloat) {
        guard isDragging else {
            resetStrip()
            return
        }

        let width = max(view.bounds.width, 1)
        let threshold = reduceMotion ? HistoryFoldRelease.reduceMotionPull : width * 0.25
        let matchingVelocity = (translation < 0 && velocity < -200)
            || (translation > 0 && velocity > 200)
        if abs(translation) > threshold || matchingVelocity {
            let towardsNext = (translation < 0) == !isRightToLeft
            move(by: towardsNext ? 1 : -1)
        } else {
            animateStrip(to: 0, commitDelta: 0)
        }
    }

    func cancelDrag() {
        guard isDragging else {
            resetStrip()
            return
        }
        animateStrip(to: 0, commitDelta: 0)
    }

    func navigate(by delta: Int) {
        guard animator == nil, !isDragging, delta != 0 else { return }
        ensureNeighborsBound()
        move(by: delta > 0 ? 1 : -1)
    }

    func jump(to target: Date) -> Bool {
        guard animator == nil, !isDragging, months.count == 3, hosts.count == 3, target != months[1] else {
            return false
        }
        let step = target > months[1] ? 1 : -1
        let index = step > 0 ? 2 : 0
        months[index] = target
        bindHost(at: index, to: target)
        move(by: step)
        return true
    }

    private func move(by step: Int) {
        if reduceMotion {
            fadeThrough(by: step)
        } else {
            animateStrip(to: -CGFloat(step) * forward * max(view.bounds.width, 1), commitDelta: step)
        }
    }

    /// Reduce Motion: the month fades out, the strip jumps a page, the new month fades in.
    private func fadeThrough(by step: Int) {
        animator?.stopAnimation(true)
        let fadeOut = UIViewPropertyAnimator(duration: 0.08, curve: .linear) { [strip] in
            strip.alpha = 0
        }
        fadeOut.addCompletion { [weak self] _ in
            guard let self else { return }
            self.animator = nil
            self.finishTransition(delta: step)
            UIViewPropertyAnimator(duration: 0.08, curve: .linear) { [strip = self.strip] in
                strip.alpha = 1
            }.startAnimation()
        }
        animator = fadeOut
        if months.count == 3 {
            onCommit?(months[step > 0 ? 2 : 0])
        }
        fadeOut.startAnimation()
    }

    private func animateStrip(to target: CGFloat, commitDelta: Int) {
        animator?.stopAnimation(true)
        let duration: TimeInterval = constrainedMotion ? 0.2 : 0.35
        let animator: UIViewPropertyAnimator
        if constrainedMotion {
            animator = UIViewPropertyAnimator(duration: duration, curve: .easeInOut) { [strip] in
                strip.transform = CGAffineTransform(translationX: target, y: 0)
            }
        } else {
            animator = UIViewPropertyAnimator(duration: duration, dampingRatio: 0.86) { [strip] in
                strip.transform = CGAffineTransform(translationX: target, y: 0)
            }
        }
        animator.addCompletion { [weak self] _ in
            self?.animator = nil
            self?.finishTransition(delta: commitDelta)
        }
        self.animator = animator
        // The page past the new centre is bound after the slide settles, so the
        // first frame of the slide only moves layers.
        if commitDelta != 0, months.count == 3 {
            onCommit?(months[commitDelta > 0 ? 2 : 0])
        }
        followSettle(commitDelta: commitDelta)
        animator.startAnimation()
    }

    // MARK: - Drawing the runs

    /// A chevron or the Today button names its months here; a swipe already has.
    /// The display link then follows the strip as the spring carries it.
    private func followSettle(commitDelta: Int) {
        guard drawsRuns, let turn, months.count == 3 else { return }
        if turn.arriving == nil {
            guard commitDelta != 0 else { return }
            turn.update(
                leaving: MonthCursor.identity(for: months[1]),
                arriving: MonthCursor.identity(for: months[commitDelta > 0 ? 2 : 0]),
                progress: 0
            )
        }
        turnLink?.invalidate()
        let link = CADisplayLink(target: self, selector: #selector(followStrip))
        // A default link runs at 60 on ProMotion, so the turn would lag the strip it follows.
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        turnLink = link
    }

    @objc private func followStrip() {
        let tx = strip.layer.presentation()?.affineTransform().tx ?? strip.transform.tx
        turn?.update(progress: abs(tx) / max(view.bounds.width, 1))
    }

    private func endTurn() {
        turnLink?.invalidate()
        turnLink = nil
        turn?.end()
    }

    private func ensureNeighborsBound() {
        guard months.count == 3, hosts.count == 3 else { return }
        bindHost(at: 0, to: months[0])
        bindHost(at: 2, to: months[2])
    }

    private func finishTransition(delta: Int) {
        isDragging = false
        endTurn()
        guard delta != 0, months.count == 3, hosts.count == 3 else {
            resetStrip()
            refreshHosts()
            return
        }

        let plan = HistoryMonthRecyclePlan.apply(
            delta: delta,
            months: months,
            boundMonths: boundMonths,
            unit: unit
        )
        if delta > 0 {
            hosts = [hosts[1], hosts[2], hosts[0]]
        } else {
            hosts = [hosts[2], hosts[0], hosts[1]]
        }
        months = plan.months
        boundMonths = plan.boundMonths
        resetStrip()
        layoutStrip(preservingOffset: false)

        let expected = months[1]
        DispatchQueue.main.async { [weak self] in
            guard let self, self.months.indices.contains(1), self.months[1] == expected else {
                return
            }
            // A page already bound is skipped: one swipe binds the page past the
            // new centre, and a jump its other neighbour too.
            self.refreshHosts()
            self.onSettle?()
        }
    }

    private func refreshHosts() {
        guard hosts.count == 3, months.count == 3 else { return }
        for (index, month) in months.enumerated() {
            bindHost(at: index, to: month)
        }
    }

    private func bindHost(at index: Int, to month: Date) {
        guard hosts.indices.contains(index) else { return }
        if boundMonths.indices.contains(index), boundMonths[index] == month {
            return
        }
        hosts[index].rootView = makePage(month)
        if boundMonths.indices.contains(index) {
            boundMonths[index] = month
        }
    }

    private func layoutStrip(preservingOffset: Bool) {
        let width = view.bounds.width
        let height = view.bounds.height
        guard width > 0, height > 0, hosts.count == 3 else { return }
        let offset = preservingOffset ? strip.transform.tx : 0
        strip.transform = .identity
        strip.frame = CGRect(x: -width, y: 0, width: width * 3, height: height)
        for (index, host) in hosts.enumerated() {
            let slot = isRightToLeft ? 2 - index : index
            host.view.frame = CGRect(x: CGFloat(slot) * width, y: 0, width: width, height: height)
            // The neighbour months wait off screen; VoiceOver reads only the month shown.
            host.view.accessibilityElementsHidden = index != 1
        }
        if preservingOffset {
            strip.transform = CGAffineTransform(translationX: offset, y: 0)
        }
    }

    private func resetStrip() {
        strip.transform = .identity
        isDragging = false
    }
}
