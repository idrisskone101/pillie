//
//  ReminderTimeWheel.swift
//  Pillie
//

import SwiftUI
import UIKit

/// The turning part of the reminder card (feedback F6). A scroll view does
/// the touch tracking and the glide, so the wheel follows the finger one to
/// one and coasts like every other scroll on the phone. It has no ends: the
/// strip is three weeks long and returns to its middle day whenever it rests.
struct ReminderTimeWheel: UIViewRepresentable {
    /// Where the wheel rests while nobody turns it, in minutes after midnight.
    let minutes: Int
    let locale: Locale
    let isRightToLeft: Bool
    /// Off with Reduce Motion: the wheel stops where the finger leaves it.
    let allowsCoast: Bool
    /// The pointer moved onto another minute.
    let onMinute: (Int) -> Void
    /// The wheel came to rest on a new minute after a turn.
    let onSettle: (Int) -> Void

    func makeUIView(context: Context) -> ReminderWheelView {
        ReminderWheelView(wheel: self)
    }

    func updateUIView(_ view: ReminderWheelView, context: Context) {
        view.apply(self)
    }
}

final class ReminderWheelView: UIView, UIScrollViewDelegate, UIGestureRecognizerDelegate {
    static let height: CGFloat = 62
    private static let tickHeight: CGFloat = 40
    private static let labelTop: CGFloat = 46
    private static let labelSize = CGSize(width: 56, height: 16)
    /// Ten days of travel either side of the middle day before the strip
    /// could end. It recentres at every rest, long before that.
    private static let days = 21
    private static var stripMinutes: Int { days * ReminderWheel.minutesPerDay }
    private static var stripWidth: CGFloat { CGFloat(stripMinutes) * ReminderWheel.pointsPerMinute }
    private static var middleDay: Int { (days / 2) * ReminderWheel.minutesPerDay }
    private static let ink = UIColor(PillieTheme.textPrimary)

    private var wheel: ReminderTimeWheel
    private let scrollView = UIScrollView()
    private let tickFade = CAGradientLayer()
    private let labelFade = CAGradientLayer()
    private var tiles: [Int: UIImageView] = [:]
    private var spareTiles: [UIImageView] = []
    private var labels: [Int: UILabel] = [:]
    private var spareLabels: [UILabel] = []
    private var emphasizedMark: Int?
    private var labelText: [Int: String] = [:]
    private var fonts = ReminderWheelView.labelFonts()

    private var ticks = ReminderWheelTicks(position: 0)
    private let haptics = ReminderWheelHaptics()
    private var isTurning = false
    private var restingMinute: Int
    private var shownMinute: Int
    private var laidOutWidth: CGFloat = 0

    init(wheel: ReminderTimeWheel) {
        self.wheel = wheel
        restingMinute = wheel.minutes
        shownMinute = wheel.minutes
        super.init(frame: .zero)

        scrollView.delegate = self
        scrollView.showsHorizontalScrollIndicator = false
        scrollView.showsVerticalScrollIndicator = false
        scrollView.scrollsToTop = false
        scrollView.contentInsetAdjustmentBehavior = .never
        scrollView.isDirectionalLockEnabled = true
        scrollView.semanticContentAttribute = .forceLeftToRight
        scrollView.backgroundColor = .clear
        scrollView.contentSize = CGSize(width: Self.stripWidth, height: Self.height)
        addSubview(scrollView)

        let touchDown = UILongPressGestureRecognizer(target: self, action: #selector(touched(_:)))
        touchDown.minimumPressDuration = 0
        touchDown.cancelsTouchesInView = false
        touchDown.delegate = self
        scrollView.addGestureRecognizer(touchDown)

        // Strongest under the pointer, fading toward the card's edges (Paper:
        // 1.0, 0.6 and 0.3 for the labels). Fixed to the card, not the strip.
        let fade = CALayer()
        for (layer, edge) in [(tickFade, 0.45), (labelFade, 0.0)] {
            layer.startPoint = CGPoint(x: 0, y: 0.5)
            layer.endPoint = CGPoint(x: 1, y: 0.5)
            layer.locations = [0, 0.07, 0.25, 0.5, 0.75, 0.93, 1]
            layer.colors = [edge, 0.3, 0.6, 1, 0.6, 0.3, edge].map { UIColor.black.withAlphaComponent($0).cgColor }
            fade.addSublayer(layer)
        }
        layer.mask = fade

        registerForTraitChanges([UITraitPreferredContentSizeCategory.self]) { (view: ReminderWheelView, _) in
            view.fonts = Self.labelFonts()
            view.redrawStrip()
        }

        // The card is the accessibility element; the strip is its picture.
        isAccessibilityElement = false
        accessibilityElementsHidden = true
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override var intrinsicContentSize: CGSize {
        CGSize(width: UIView.noIntrinsicMetric, height: Self.height)
    }

    func apply(_ wheel: ReminderTimeWheel) {
        let relabel = wheel.locale != self.wheel.locale || wheel.isRightToLeft != self.wheel.isRightToLeft
        self.wheel = wheel
        if relabel { redrawStrip() }
        guard !isTurning, wheel.minutes != restingMinute else { return }
        restingMinute = wheel.minutes
        shownMinute = wheel.minutes
        rest(on: wheel.minutes)
    }

    /// Drops what is drawn and lays the strip out again: the locale, the
    /// direction or the text size changed.
    private func redrawStrip() {
        labelText.removeAll()
        labels.values.forEach { $0.removeFromSuperview() }
        labels.removeAll()
        spareLabels.forEach { $0.removeFromSuperview() }
        spareLabels.removeAll()
        tiles.values.forEach { $0.isHidden = true }
        spareTiles.append(contentsOf: tiles.values)
        tiles.removeAll()
        emphasizedMark = nil
        rest(on: restingMinute)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        scrollView.frame = bounds
        layer.mask?.frame = bounds
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        tickFade.frame = CGRect(x: 19, y: 0, width: max(0, bounds.width - 38), height: Self.tickHeight)
        labelFade.frame = CGRect(x: 0, y: Self.labelTop, width: bounds.width, height: Self.labelSize.height)
        CATransaction.commit()
        guard bounds.width != laidOutWidth else { return }
        laidOutWidth = bounds.width
        rest(on: restingMinute)
    }

    // MARK: - Geometry

    /// The wheel's continuous position in minutes along the strip, not wrapped.
    private var position: Double {
        position(atOffset: scrollView.contentOffset.x)
    }

    private func position(atOffset offset: CGFloat) -> Double {
        let pointer = offset + bounds.width / 2
        let along = wheel.isRightToLeft ? Self.stripWidth - pointer : pointer
        return Double(along / ReminderWheel.pointsPerMinute)
    }

    private func x(atPosition position: Double) -> CGFloat {
        let along = CGFloat(position) * ReminderWheel.pointsPerMinute
        return wheel.isRightToLeft ? Self.stripWidth - along : along
    }

    private func offset(atPosition position: Double) -> CGFloat {
        x(atPosition: position) - bounds.width / 2
    }

    /// Puts a time of day under the pointer, in the strip's middle day, with no animation.
    private func rest(on minute: Int) {
        guard bounds.width > 0 else { return }
        scrollView.contentOffset.x = offset(atPosition: Double(Self.middleDay + minute))
        layoutStrip()
    }

    // MARK: - Strip

    private func layoutStrip() {
        let centre = position
        let reach = Double(bounds.width / 2 / ReminderWheel.pointsPerMinute)
        layoutTiles(from: centre - reach, to: centre + reach)
        layoutLabels(centre: centre, reach: reach)
    }

    /// One image of an hour of ticks, drawn once and shown wherever an hour is on screen.
    private func layoutTiles(from: Double, to: Double) {
        let hour = Double(ReminderWheel.minutesPerHour)
        let visible = Int((from / hour).rounded(.down))...Int((to / hour).rounded(.down))
        for (index, tile) in tiles where !visible.contains(index) {
            tile.isHidden = true
            spareTiles.append(tile)
            tiles[index] = nil
        }
        for index in visible where tiles[index] == nil {
            let tile = spareTiles.popLast() ?? {
                let view = UIImageView(image: Self.hourOfTicks)
                scrollView.addSubview(view)
                return view
            }()
            let start = Double(index) * hour
            let left = min(x(atPosition: start), x(atPosition: start + hour))
            tile.frame = CGRect(x: left, y: 0, width: ReminderWheel.pointsPerHour, height: Self.tickHeight)
            tile.isHidden = false
            tiles[index] = tile
        }
    }

    private func layoutLabels(centre: Double, reach: Double) {
        let step = Double(ReminderWheel.minutesPerLabel)
        let margin = Double(Self.labelSize.width / 2 / ReminderWheel.pointsPerMinute)
        let visible = Int(((centre - reach - margin) / step).rounded(.up))...Int(((centre + reach + margin) / step).rounded(.down))
        for (mark, label) in labels where !visible.contains(mark) {
            label.isHidden = true
            spareLabels.append(label)
            labels[mark] = nil
        }
        let nearest = Int((centre / step).rounded())
        for mark in visible where labels[mark] == nil {
            let label = spareLabels.popLast() ?? {
                let view = UILabel()
                view.textAlignment = .center
                view.textColor = Self.ink
                view.adjustsFontSizeToFitWidth = true
                view.minimumScaleFactor = 0.7
                scrollView.addSubview(view)
                return view
            }()
            label.text = text(forMark: mark)
            label.font = mark == nearest ? fonts.bold : fonts.regular
            label.frame = CGRect(
                x: x(atPosition: Double(mark) * step) - Self.labelSize.width / 2,
                y: Self.labelTop,
                width: Self.labelSize.width,
                height: Self.labelSize.height
            )
            label.isHidden = false
            labels[mark] = label
        }
        if nearest != emphasizedMark {
            if let emphasizedMark { labels[emphasizedMark]?.font = fonts.regular }
            labels[nearest]?.font = fonts.bold
            emphasizedMark = nearest
        }
    }

    /// "8 AM" on the hour, the digits between ("8:05"), in the locale's own form.
    private func text(forMark mark: Int) -> String {
        let minute = ReminderWheel.wrapped(mark * ReminderWheel.minutesPerLabel)
        if let cached = labelText[minute] { return cached }
        let text = minute % ReminderWheel.minutesPerHour == 0
            ? ReminderTimeText.hourLabel(hour: minute / ReminderWheel.minutesPerHour, locale: wheel.locale)
            : ReminderTimeText.make(minutes: minute, locale: wheel.locale).time
        labelText[minute] = text
        return text
    }

    /// 12 pt at the default text size, growing with it as far as the 16 pt strip allows.
    private static func labelFonts() -> (regular: UIFont, bold: UIFont) {
        let size = min(UIFontMetrics(forTextStyle: .body).scaledValue(for: 12), 14)
        func font(_ weight: PillieFontWeight) -> UIFont {
            ScriptFontCascade.font(weight: weight, size: 12)?.withSize(size)
                ?? UIFont(name: weight.fontName, size: size)
                ?? .systemFont(ofSize: size, weight: weight == .bold ? .bold : .semibold)
        }
        return (font(.semibold), font(.bold))
    }

    /// Minute ticks 12 high, five-minute ticks 17, the hour 22 (Paper's short
    /// and tall tick, with one step between them).
    private static let hourOfTicks: UIImage = {
        let size = CGSize(width: ReminderWheel.pointsPerHour, height: tickHeight)
        return UIGraphicsImageRenderer(size: size).image { _ in
            for minute in 0...ReminderWheel.minutesPerHour {
                let isHour = minute % ReminderWheel.minutesPerHour == 0
                let isLabelled = minute % ReminderWheel.minutesPerLabel == 0
                let height: CGFloat = isHour ? 22 : isLabelled ? 17 : 12
                let alpha: CGFloat = isHour ? 0.6 : isLabelled ? 0.42 : 0.28
                let rect = CGRect(
                    x: CGFloat(minute) * ReminderWheel.pointsPerMinute - 1,
                    y: size.height - height,
                    width: 2,
                    height: height
                )
                ink.withAlphaComponent(alpha).setFill()
                UIBezierPath(roundedRect: rect, cornerRadius: 1).fill()
            }
        }
    }()

    // MARK: - Turning

    @objc private func touched(_ recognizer: UILongPressGestureRecognizer) {
        switch recognizer.state {
        case .began:
            // Before the first tick, so it does not pay the Taptic Engine's wake-up on a moving frame.
            haptics.prepare()
        case .ended, .cancelled, .failed:
            // A touch that stops a coasting wheel without dragging it ends no drag.
            Task { @MainActor [weak self] in
                guard let self, isTurning, !scrollView.isDragging, !scrollView.isDecelerating else { return }
                comeToRest()
            }
        default:
            break
        }
    }

    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer
    ) -> Bool {
        true
    }

    func scrollViewWillBeginDragging(_ scrollView: UIScrollView) {
        if !isTurning {
            isTurning = true
            ticks = ReminderWheelTicks(position: position)
        }
        #if DEBUG || PILLIE_FRAME_PROBE
        TabSwitchFrameProbe.shared.monitor("wheel", duration: 3, settle: 0)
        #endif
    }

    func scrollViewDidScroll(_ scrollView: UIScrollView) {
        layoutStrip()
        guard isTurning else { return }
        let position = position
        if let tick = ticks.move(to: position, at: CACurrentMediaTime()) {
            haptics.play(tick)
        }
        let minute = ReminderWheel.minute(at: position)
        if minute != shownMinute {
            shownMinute = minute
            wheel.onMinute(minute)
        }
    }

    func scrollViewWillEndDragging(
        _ scrollView: UIScrollView,
        withVelocity velocity: CGPoint,
        targetContentOffset: UnsafeMutablePointer<CGPoint>
    ) {
        let rest = ReminderWheel.restingPosition(
            from: position,
            glide: position(atOffset: targetContentOffset.pointee.x),
            speed: abs(velocity.x) * 1000,
            allowsCoast: wheel.allowsCoast
        )
        targetContentOffset.pointee.x = offset(atPosition: rest)
    }

    func scrollViewDidEndDragging(_ scrollView: UIScrollView, willDecelerate decelerate: Bool) {
        if !decelerate { comeToRest() }
    }

    func scrollViewDidEndDecelerating(_ scrollView: UIScrollView) {
        comeToRest()
    }

    func scrollViewDidEndScrollingAnimation(_ scrollView: UIScrollView) {
        comeToRest()
    }

    /// Lands on the whole minute under the pointer, then saves.
    private func comeToRest() {
        guard isTurning else { return }
        let target = offset(atPosition: position.rounded())
        if abs(target - scrollView.contentOffset.x) > 0.5 {
            if wheel.allowsCoast {
                scrollView.setContentOffset(CGPoint(x: target, y: 0), animated: true)
                return
            }
            scrollView.contentOffset.x = target
        }
        isTurning = false
        let minute = ReminderWheel.minute(at: position)
        rest(on: minute)
        shownMinute = minute
        let changed = minute != restingMinute
        #if DEBUG
        HapticTrace.note(
            "wheel settled=\(minute) crossed=\(ticks.crossed) ticks=\(ticks.played) hourTicks=\(ticks.playedHours) commit=\(changed)"
        )
        #endif
        guard changed else { return }
        restingMinute = minute
        haptics.commit()
        #if DEBUG || PILLIE_FRAME_PROBE
        // Ends the turn's window here, so the save is measured apart from the movement.
        TabSwitchFrameProbe.shared.monitor("wheel-save", duration: 0.4, settle: 0)
        #endif
        wheel.onSettle(minute)
    }
}

/// A selection tick per minute, a firmer one on the hour, and the app's
/// commit impact when the wheel lands on a new time. The generators are kept
/// and prepared again after every tick, so ticks stay crisp while it turns.
@MainActor
private final class ReminderWheelHaptics {
    private let minute = UISelectionFeedbackGenerator()
    private let hour = UIImpactFeedbackGenerator(style: .rigid)

    func prepare() {
        minute.prepare()
        hour.prepare()
    }

    func play(_ tick: ReminderWheelTicks.Tick) {
        switch tick {
        case .minute:
            minute.selectionChanged()
            minute.prepare()
        case .hour:
            hour.impactOccurred(intensity: 0.9)
            hour.prepare()
        }
    }

    func commit() {
        InteractionFeedback.live.perform(.meaningfulCommit)
    }
}
