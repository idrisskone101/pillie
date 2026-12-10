//
//  TabSwitchFrameProbe.swift
//  Pillie
//

#if DEBUG || PILLIE_FRAME_PROBE
import Foundation
import QuartzCore
import UIKit
import os

extension Notification.Name {
    static let pillieMeasureNavigateMonth = Notification.Name("pillieMeasureNavigateMonth")
    /// Drives the History fold: `progress` pins it, `action` is toggle, drag-fold or drag-unfold.
    static let pillieHistoryFold = Notification.Name("pillieHistoryFold")
    /// Drives the shake screen for the frame probe: "open", "cancel", "confirm", "undo".
    static let pillieShakeProbe = Notification.Name("pillieShakeProbe")
}

@MainActor
final class TabSwitchFrameProbe: NSObject {
    static let shared = TabSwitchFrameProbe()

    static var isLoopRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieTabSwitchLoop")
    }

    static var isCalendarLoopRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieCalendarSwipeLoop")
    }

    static var isFoldLoopRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieFoldLoop")
    }

    /// With `PillieFoldLoop`: folds the History month once, then pages the week strip (feedback F4).
    static var isWeekLoopRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieWeekSwipeLoop")
    }

    static var isIdleProbeRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieIdleFrameProbe")
    }

    /// Scrolls Home down and up while measuring, for the card's riding Take button (ENG-263).
    static var isHomeScrollLoopRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieHomeScrollLoop")
    }

    /// Scrolls the full garden wall up and down while measuring (ENG-287).
    static var isGardenScrollLoopRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieGardenScrollLoop")
    }

    static var isShakeLoopRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieShakeLoop")
    }

    static var isMonitorRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieFrameMonitor")
    }

    /// Counts every frame from launch on, a line a second, so a flow can drive any screen and read
    /// what dropped in its `app.log` (`Pillie/scripts/frame-watch.py`).
    static var isWatchRequested: Bool {
        UserDefaults.standard.bool(forKey: "PillieFrameWatch")
    }

    private struct Result {
        let label: String
        let frames: Int
        let dropped: Int
        let worstGapMs: Double
    }

    private let logger = Logger(subsystem: "com.idrisskone.pillie", category: "frames")
    private var displayLink: CADisplayLink?
    private var windowEnd: CFTimeInterval = 0
    private var lastTimestamp: CFTimeInterval = 0
    private var frames = 0
    private var dropped = 0
    private var worstGapMs = 0.0
    private var windowStart: CFTimeInterval = 0
    private var label = ""
    private var results: [Result] = []
    private var layoutSamples: [String: [Double]] = [:]
    private var monitorGeneration = 0
    private var watchLink: CADisplayLink?
    private var watch = Watch()
    private static let settleTail: TimeInterval = 0.1

    func beginTransition(label: String, duration: TimeInterval) {
        if windowEnd > 0 {
            finishWindow()
        }
        if displayLink == nil {
            let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            // A default display link is paced at 60Hz on ProMotion and would hide
            // the rate the transition itself is actually running at.
            link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
            link.add(to: .main, forMode: .common)
            displayLink = link
        }
        self.label = label
        frames = 0
        dropped = 0
        worstGapMs = 0
        lastTimestamp = 0
        windowStart = CACurrentMediaTime()
        windowEnd = windowStart + duration + Self.settleTail
    }

    /// Measures a live interaction, then the settled screen after it, when `PillieFrameMonitor` is set.
    func monitor(_ label: String, duration: TimeInterval = 0.6, settle: TimeInterval = 1.5) {
        guard Self.isMonitorRequested else { return }
        monitorGeneration += 1
        let generation = monitorGeneration
        beginTransition(label: "go:\(label)", duration: duration)
        guard settle > 0 else { return }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(duration + Self.settleTail + 0.05))
            guard generation == monitorGeneration else { return }
            beginTransition(label: "idle:\(label)", duration: settle)
        }
    }

    private struct Watch {
        var start: CFTimeInterval = 0
        var last: CFTimeInterval = 0
        var frames = 0
        var dropped = 0
        var worstGapMs = 0.0
    }

    func startWatch() {
        guard Self.isWatchRequested, watchLink == nil else { return }
        let link = CADisplayLink(target: self, selector: #selector(watchTick(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 80, maximum: 120, preferred: 120)
        link.add(to: .main, forMode: .common)
        watchLink = link
    }

    @objc private func watchTick(_ link: CADisplayLink) {
        defer { watch.last = link.timestamp }
        guard watch.last > 0 else {
            watch.start = link.timestamp
            return
        }
        let gap = link.timestamp - watch.last
        let expected = max(link.targetTimestamp - link.timestamp, 1.0 / 120.0)
        watch.frames += 1
        if gap > expected * 1.5 {
            watch.dropped += max(Int((gap / expected).rounded()) - 1, 1)
            emit("PILLIE_WATCH_GAP gap=\(String(format: "%.1f", gap * 1000))ms hz=\(Int((1 / expected).rounded()))")
        }
        watch.worstGapMs = max(watch.worstGapMs, gap * 1000)
        guard link.timestamp - watch.start >= 1 else { return }
        emit("PILLIE_WATCH frames=\(watch.frames) dropped=\(watch.dropped) worst=\(String(format: "%.1f", watch.worstGapMs))ms hz=\(Int((1 / expected).rounded()))")
        watch = Watch(start: link.timestamp)
    }

    func recordLayout(name: String, key: String, value: Double) {
        layoutSamples[name, default: []].append(value)
        emit("PILLIE_LAYOUT \(name) key=\(key) value=\(String(format: "%.1f", value))")
    }

    @objc private func tick(_ link: CADisplayLink) {
        guard windowEnd > 0 else { return }
        if lastTimestamp > 0 {
            let gap = link.timestamp - lastTimestamp
            let expected = max(link.targetTimestamp - link.timestamp, 1.0 / 120.0)
            frames += 1
            if gap > expected * 1.5 {
                dropped += max(Int((gap / expected).rounded()) - 1, 1)
                // Where in the window the frame was lost, for telling a movement's hitch from its teardown.
                let into = (link.timestamp - windowStart) * 1000
                emit("PILLIE_GAP \(label) at=\(String(format: "%.0f", into))ms gap=\(String(format: "%.1f", gap * 1000))ms")
            }
            worstGapMs = max(worstGapMs, gap * 1000)
        }
        lastTimestamp = link.timestamp
        if link.timestamp >= windowEnd {
            finishWindow()
        }
    }

    private func finishWindow() {
        let result = Result(label: label, frames: frames, dropped: dropped, worstGapMs: worstGapMs)
        results.append(result)
        windowEnd = 0
        emit("PILLIE_FRAMES \(result.label) frames=\(result.frames) dropped=\(result.dropped) worst=\(String(format: "%.1f", result.worstGapMs))ms")
    }

    private func emitSummary() {
        let clean = results.filter { $0.dropped == 0 }.count
        let dropped = results.reduce(0) { $0 + $1.dropped }
        let worst = results.map(\.worstGapMs).max() ?? 0
        emit("PILLIE_FRAMES SUMMARY transitions=\(results.count) clean=\(clean) dropped=\(dropped) worst=\(String(format: "%.1f", worst))ms")
        emitJSON(clean: clean, dropped: dropped, worst: worst)
    }

    private func emitJSON(clean: Int, dropped: Int, worst: Double) {
        let heights = layoutSamples["calendar"] ?? []
        let shift = (heights.max() ?? 0) - (heights.min() ?? 0)
        let payload: [String: Any] = [
            "transitions": results.count,
            "clean": clean,
            "dropped": dropped,
            "worst_ms": worst,
            "calendar_height_shift_pt": shift,
            "calendar_height_samples": heights,
            "windows": results.map { result in
                [
                    "label": result.label,
                    "frames": result.frames,
                    "dropped": result.dropped,
                    "worst_ms": result.worstGapMs,
                ] as [String: Any]
            },
        ]
        guard JSONSerialization.isValidJSONObject(payload),
              let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
              let json = String(data: data, encoding: .utf8) else {
            return
        }
        emit("PILLIE_FRAMES_JSON \(json)")
    }

    private func emit(_ line: String) {
        print(line)
        logger.notice("\(line, privacy: .public)")
    }

    private static let loopSequence: [PillieTab] = [
        .history, .settings, .history, .home, .settings, .home,
    ]

    func runLoop(rounds: Int = 3, switchTo: @escaping (PillieTab) -> Void) async {
        results.removeAll()
        layoutSamples.removeAll()
        try? await Task.sleep(for: .seconds(3))
        for _ in 0..<rounds {
            for tab in Self.loopSequence {
                switchTo(tab)
                try? await Task.sleep(for: .milliseconds(900))
            }
        }
        try? await Task.sleep(for: .milliseconds(500))
        if windowEnd > 0 {
            finishWindow()
        }
        emitSummary()
    }

    func runCalendarLoop(rounds: Int = 3, swipe: @escaping (Int) -> Void) async {
        results.removeAll()
        layoutSamples.removeAll()
        try? await Task.sleep(for: .seconds(1))
        let sequence = [1, 1, -1, -1, 1, -1]
        for _ in 0..<rounds {
            for delta in sequence {
                beginTransition(label: delta > 0 ? "month+1" : "month-1", duration: 0.55)
                swipe(delta)
                try? await Task.sleep(for: .milliseconds(800))
            }
        }
        try? await Task.sleep(for: .milliseconds(400))
        if windowEnd > 0 {
            finishWindow()
        }
        emitSummary()
    }

    /// Folds and opens the History month by tap, then by a scripted finger.
    func runFoldLoop(rounds: Int = 3, perform: @escaping (String) -> Void) async {
        results.removeAll()
        layoutSamples.removeAll()
        try? await Task.sleep(for: .seconds(1))
        if Self.isWeekLoopRequested {
            await runWeekLoop(rounds: rounds, perform: perform)
            return
        }
        let sequence = [("fold-tap", "toggle"), ("unfold-tap", "toggle"), ("fold-drag", "drag-fold"), ("unfold-drag", "drag-unfold")]
        for _ in 0..<rounds {
            for (label, action) in sequence {
                beginTransition(label: label, duration: 0.7)
                perform(action)
                try? await Task.sleep(for: .milliseconds(1000))
            }
        }
        try? await Task.sleep(for: .milliseconds(400))
        if windowEnd > 0 {
            finishWindow()
        }
        emitSummary()
    }

    /// The folded strip paged a week at a time, the calendar loop's sequence.
    private func runWeekLoop(rounds: Int, perform: @escaping (String) -> Void) async {
        perform("toggle")
        try? await Task.sleep(for: .seconds(1))
        let sequence = [1, 1, -1, -1, 1, -1]
        for _ in 0..<rounds {
            for delta in sequence {
                beginTransition(label: delta > 0 ? "week+1" : "week-1", duration: 0.55)
                perform(delta > 0 ? "page-next" : "page-previous")
                try? await Task.sleep(for: .milliseconds(800))
            }
        }
        try? await Task.sleep(for: .milliseconds(400))
        if windowEnd > 0 {
            finishWindow()
        }
        emitSummary()
    }

    /// The card grows into the shake screen and back (ENG-266): open, cancel, open, check in,
    /// then undo for the next round. The shake screen opens each window itself.
    func runShakeLoop(rounds: Int = 3) async {
        results.removeAll()
        layoutSamples.removeAll()
        try? await Task.sleep(for: .seconds(3))
        let steps: [(String, Duration)] = [
            ("open", .milliseconds(1400)), ("cancel", .milliseconds(1200)),
            ("open", .milliseconds(1400)), ("confirm", .milliseconds(1600)), ("undo", .milliseconds(900)),
        ]
        for _ in 0..<rounds {
            for (step, wait) in steps {
                NotificationCenter.default.post(name: .pillieShakeProbe, object: step)
                try? await Task.sleep(for: wait)
            }
        }
        if windowEnd > 0 {
            finishWindow()
        }
        emitSummary()
    }

    /// Scrolls the selected tab's page to its end and back, `name` being the tab. `settle` is how
    /// long the page gets to come to rest first. With `point`, a place in the window, it scrolls
    /// the scroll view under that point instead: a page can hold a smaller one, as the garden's wall.
    func runScrollLoop(_ name: String, settle: Duration = .seconds(3), under point: CGPoint? = nil, rounds: Int = 3) async {
        results.removeAll()
        layoutSamples.removeAll()
        try? await Task.sleep(for: settle)
        guard let scrollView = point.map(Self.scrollView(under:)) ?? Self.visibleScrollView() else {
            emit("PILLIE_FRAMES \(name) scroll view not found")
            emitSummary()
            return
        }
        let top = -scrollView.adjustedContentInset.top
        let bottom = max(top, scrollView.contentSize.height + scrollView.adjustedContentInset.bottom - scrollView.bounds.height)
        recordLayout(name: name, key: "scroll_range", value: bottom - top)
        emit("PILLIE_FRAMES \(name) scroll view \(type(of: scrollView)) frame=\(scrollView.frame) content=\(scrollView.contentSize)")
        // A page that opens at its end, as the wall does, goes up first, so every window moves.
        var stops = [("\(name)-down", bottom), ("\(name)-up", top)]
        if abs(scrollView.contentOffset.y - bottom) < 1 { stops.reverse() }
        for _ in 0..<rounds {
            for (label, y) in stops {
                beginTransition(label: label, duration: 0.5)
                scrollView.setContentOffset(CGPoint(x: 0, y: y), animated: true)
                try? await Task.sleep(for: .milliseconds(900))
            }
        }
        try? await Task.sleep(for: .milliseconds(400))
        if windowEnd > 0 {
            finishWindow()
        }
        emitSummary()
    }

    private static func scrollView(under point: CGPoint) -> UIScrollView? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        var view = window?.hitTest(point, with: nil)
        while let candidate = view {
            if let scrollView = candidate as? UIScrollView, scrollView.contentSize.height > scrollView.bounds.height + 1 {
                return scrollView
            }
            view = candidate.superview
        }
        return nil
    }

    /// The on-screen vertical scroll view with the most to scroll: the selected tab's page.
    private static func visibleScrollView() -> UIScrollView? {
        let window = UIApplication.shared.connectedScenes
            .compactMap { ($0 as? UIWindowScene)?.keyWindow }
            .first
        guard let window else { return nil }
        func range(_ scrollView: UIScrollView) -> CGFloat {
            scrollView.contentSize.height + scrollView.adjustedContentInset.bottom
                + scrollView.adjustedContentInset.top - scrollView.bounds.height
        }
        var best: UIScrollView?
        var stack: [UIView] = [window]
        while let view = stack.popLast() {
            if let scrollView = view as? UIScrollView,
               !scrollView.isHidden, scrollView.window != nil,
               scrollView.contentSize.width <= scrollView.bounds.width + 1,
               window.bounds.insetBy(dx: -1, dy: -1).contains(scrollView.convert(scrollView.bounds, to: window)),
               range(scrollView) > (best.map(range) ?? 0) {
                best = scrollView
            }
            stack.append(contentsOf: view.subviews)
        }
        return best
    }

    func runIdleWindow(seconds: TimeInterval = 2) async {
        results.removeAll()
        layoutSamples.removeAll()
        try? await Task.sleep(for: .seconds(2))
        beginTransition(label: "idle", duration: seconds)
        try? await Task.sleep(for: .seconds(seconds + 0.3))
        if windowEnd > 0 {
            finishWindow()
        }
        emitSummary()
    }
}
#endif
