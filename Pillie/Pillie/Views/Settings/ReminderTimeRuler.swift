//
//  ReminderTimeRuler.swift
//  Pillie
//

import SwiftUI
import UIKit

/// The geometry of the reminder ruler: one tick every 10 minutes, a tall tick
/// on the hour, 11.25 pt between ticks (Paper, A2 · Touch, refined). The ruler
/// has no thumb; the finger drags the ruler itself under a fixed pointer.
struct ReminderRulerScale: Equatable {
    static let minutesPerDay = 1440
    static let minutesPerTick = 10
    static let ticksPerHour = 6
    static let pointsPerTick: CGFloat = 11.25
    static var pointsPerMinute: CGFloat { pointsPerTick / CGFloat(minutesPerTick) }
    static var pointsPerHour: CGFloat { pointsPerTick * CGFloat(ticksPerHour) }

    /// A flick faster than this (MOTION.md) carries the ruler past the finger.
    static let flickSpeed: CGFloat = 500
    /// How far a flick carries, in seconds of its release speed.
    static let flickCarry: CGFloat = 0.18
    static let flickLimitMinutes: Double = 120
    static let voiceOverStep = 5

    static func wrapped(_ minutes: Int) -> Int {
        ((minutes % minutesPerDay) + minutesPerDay) % minutesPerDay
    }

    /// The continuous ruler position after the finger moved `translation`
    /// points. Dragging toward later times pulls the ruler the other way.
    /// `direction` is -1 when the ruler runs right to left.
    static func position(from start: Double, translation: CGFloat, direction: CGFloat) -> Double {
        start - Double(direction * translation / pointsPerMinute)
    }

    /// Where the ruler comes to rest on release: the nearest whole minute, or
    /// further along for a flick.
    static func restingPosition(
        from position: Double,
        velocity: CGFloat,
        direction: CGFloat,
        allowsFlick: Bool
    ) -> Double {
        guard allowsFlick, abs(velocity) > flickSpeed else { return position.rounded() }
        let carry = Double(-direction * velocity * flickCarry / pointsPerMinute)
        return (position + min(max(carry, -flickLimitMinutes), flickLimitMinutes)).rounded()
    }

    /// The tick under the pointer, used to fire one haptic per tick crossed.
    static func tickIndex(at position: Double) -> Int {
        Int((position / Double(minutesPerTick)).rounded(.down))
    }

    /// One VoiceOver adjustment: the next multiple of five minutes that way.
    static func adjusted(_ minutes: Int, increment: Bool) -> Int {
        let step = voiceOverStep
        let next = increment
            ? (minutes / step + 1) * step
            : ((minutes + step - 1) / step - 1) * step
        return wrapped(next)
    }
}

/// The time split for the card: the digits large, the day period small beside
/// them in the locale's own order ("8:00 AM", "오전 8:00", "08:00").
struct ReminderTimeText: Equatable {
    let time: String
    let period: String?
    let periodLeads: Bool

    static func make(minutes: Int, locale: Locale) -> ReminderTimeText {
        let formatter = Formatters.shared.formatter(for: locale)
        let full = string(minutes: minutes, locale: locale)
        let period = minutes < 720 ? formatter.amSymbol : formatter.pmSymbol
        guard let period, !period.isEmpty, let range = full.range(of: period) else {
            return ReminderTimeText(time: full, period: nil, periodLeads: false)
        }
        let leads = range.lowerBound == full.startIndex
        var time = full
        time.removeSubrange(range)
        let trimmed = time.trimmingCharacters(in: .whitespaces.union(CharacterSet(charactersIn: "\u{202F}\u{00A0}")))
        return ReminderTimeText(time: trimmed, period: period, periodLeads: leads)
    }

    /// The whole time, as `SettingsPresentation.time` writes it, from a cached
    /// formatter: the ruler asks for it on every frame of a drag.
    static func string(minutes: Int, locale: Locale) -> String {
        let wrapped = ReminderRulerScale.wrapped(minutes)
        return Formatters.shared.formatter(for: locale).string(from: Date(timeIntervalSinceReferenceDate: Double(wrapped * 60)))
    }

    private final class Formatters: @unchecked Sendable {
        static let shared = Formatters()
        private let lock = NSLock()
        private var byLocale: [String: DateFormatter] = [:]

        func formatter(for locale: Locale) -> DateFormatter {
            lock.lock()
            defer { lock.unlock() }
            if let cached = byLocale[locale.identifier] { return cached }
            var calendar = Calendar(identifier: .gregorian)
            calendar.locale = locale
            calendar.timeZone = .gmt
            let formatter = DateFormatter()
            formatter.locale = locale
            formatter.calendar = calendar
            formatter.timeZone = .gmt
            formatter.dateStyle = .none
            formatter.timeStyle = .short
            byLocale[locale.identifier] = formatter
            return formatter
        }
    }
}

/// The coral card at the top of Settings: the reminder time and the ruler
/// that changes it. Saves once, on release, through the same path the old
/// time editor's Save used.
struct ReminderTimeCard: View {
    /// Minutes after midnight, as stored.
    let minutes: Int
    let onCommit: (_ minutes: Int) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    /// The ruler's continuous position in minutes, not wrapped, so a spring
    /// across midnight runs the short way.
    @State private var position: Double = 0
    /// The hour the drawn strip is centred on. Moves only while nothing animates.
    @State private var anchorHour: Int = 0
    @State private var dragStart: Double?
    @State private var lastTick = 0
    @State private var haptics = RulerHaptics()
    @State private var seeded = false

    private var direction: CGFloat { layoutDirection == .rightToLeft ? -1 : 1 }
    private var shownMinutes: Int { ReminderRulerScale.wrapped(Int(position.rounded())) }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 2) {
                Text(PillieLocalization.string("settings.reminder_time.every_day", locale: locale))
                    .font(.pillie(14, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary.opacity(0.7))
                ReminderTimeLabel(text: ReminderTimeText.make(minutes: shownMinutes, locale: locale))
            }
            ruler
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
        .shadow(color: Color(hex: "F08C86").opacity(0.28), radius: 12, y: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.string("settings.reminder_time.title", locale: locale))
        .accessibilityValue(ReminderTimeText.string(minutes: shownMinutes, locale: locale))
        .accessibilityAdjustableAction { adjustment in
            let next: Int
            switch adjustment {
            case .increment: next = ReminderRulerScale.adjusted(shownMinutes, increment: true)
            case .decrement: next = ReminderRulerScale.adjusted(shownMinutes, increment: false)
            @unknown default: return
            }
            jump(to: next)
            onCommit(next)
        }
        .accessibilityIdentifier("settingsReminderRuler")
        .onAppear {
            guard !seeded else { return }
            seeded = true
            jump(to: minutes)
        }
        .onChange(of: minutes) { _, stored in
            guard dragStart == nil, stored != shownMinutes else { return }
            jump(to: stored)
        }
    }

    private var ruler: some View {
        let shift = -direction * CGFloat(position - Double(anchorHour * 60)) * ReminderRulerScale.pointsPerMinute
        return ZStack(alignment: .top) {
            // The strips are wider than the card, so they sit in overlays:
            // they never size the card, and the clip and fade stay put.
            VStack(spacing: 6) {
                Color.clear
                    .frame(height: 40)
                    .overlay {
                        RulerTicks()
                            .frame(width: RulerHourLabels.stripWidth, height: 40)
                            .offset(x: shift)
                    }
                    .clipped()
                    .mask(RulerFade(edgeOpacity: 0.45))
                    .padding(.horizontal, 19)
                Color.clear
                    .frame(height: 16)
                    .overlay {
                        RulerHourLabels(
                            anchorHour: anchorHour,
                            emphasizedHour: Int((position / 60).rounded()),
                            direction: direction,
                            locale: locale
                        )
                        .equatable()
                        .offset(x: shift)
                    }
                    .clipped()
                    .mask(RulerFade(edgeOpacity: 0))
            }

            RoundedRectangle(cornerRadius: 2, style: .continuous)
                .fill(PillieTheme.textPrimary)
                .frame(width: 4, height: 40)
            RulerPointerCap()
                .fill(PillieTheme.textPrimary)
                .frame(width: 14, height: 9)
                .offset(y: -12)
        }
        .frame(height: 62, alignment: .top)
        .overlay {
            RulerTouchSurface(
                onTouchDown: { haptics.prepare() },
                onChanged: dragChanged(translation:),
                onEnded: dragEnded(velocity:)
            )
        }
        .environment(\.layoutDirection, .leftToRight)
    }

    // MARK: - Drag

    private func dragChanged(translation: CGFloat) {
        let start = dragStart ?? position
        if dragStart == nil {
            dragStart = start
            lastTick = ReminderRulerScale.tickIndex(at: start)
        }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            position = ReminderRulerScale.position(from: start, translation: translation, direction: direction)
            recenterIfNeeded()
        }
        let tick = ReminderRulerScale.tickIndex(at: position)
        if tick != lastTick {
            lastTick = tick
            haptics.tick()
        }
    }

    private func dragEnded(velocity: CGFloat) {
        guard dragStart != nil else { return }
        dragStart = nil
        let rest = ReminderRulerScale.restingPosition(
            from: position,
            velocity: velocity,
            direction: direction,
            allowsFlick: !accessibilityReduceMotion
        )
        if accessibilityReduceMotion {
            position = rest
        } else {
            withAnimation(PillieMotion.animation(for: .surfaceClose)) { position = rest }
        }
        onCommit(ReminderRulerScale.wrapped(Int(rest)))
    }

    /// Re-centres the strip by whole hours. Labels and offset change together
    /// in one transaction, so nothing on screen moves.
    private func recenterIfNeeded() {
        let hour = Int((position / 60).rounded())
        if abs(hour - anchorHour) >= 2 { anchorHour = hour }
    }

    /// Moves to a stored time the short way round, without animating.
    private func jump(to minutes: Int) {
        let current = Int(position.rounded())
        var delta = ReminderRulerScale.wrapped(minutes - current)
        if delta > ReminderRulerScale.minutesPerDay / 2 { delta -= ReminderRulerScale.minutesPerDay }
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            position = Double(current + delta)
            anchorHour = Int((position / 60).rounded())
        }
    }
}

/// The big time. Isolated so a minute change re-lays out only this line.
private struct ReminderTimeLabel: View, Equatable {
    let text: ReminderTimeText

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            if text.periodLeads { period }
            Text(text.time)
                .font(.pillieExtraBold(54))
                .tracking(-1.08)
                .monospacedDigit()
                .foregroundStyle(PillieTheme.textPrimary)
            if !text.periodLeads { period }
        }
        .frame(height: 58)
        .lineLimit(1)
        .minimumScaleFactor(0.6)
    }

    @ViewBuilder
    private var period: some View {
        if let value = text.period {
            Text(value)
                .font(.pillie(20, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
        }
    }
}

/// The hour labels, laid out once per anchor hour and moved as one piece
/// with an offset. The strip covers six hours either side of the anchor:
/// two hours of drift before the anchor moves, two more for a flick, and the
/// two hours the card shows.
private struct RulerHourLabels: View, Equatable {
    let anchorHour: Int
    let emphasizedHour: Int
    let direction: CGFloat
    let locale: Locale

    static let hoursEachSide = 6
    static var stripWidth: CGFloat { ReminderRulerScale.pointsPerHour * CGFloat(hoursEachSide * 2) + 4 }

    var body: some View {
        ZStack {
            ForEach(-Self.hoursEachSide...Self.hoursEachSide, id: \.self) { step in
                let hour = anchorHour + step
                Text(Self.label(hour: hour, locale: locale))
                    .font(.pillie(12, weight: hour == emphasizedHour ? .bold : .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .fixedSize()
                    .frame(width: 56)
                    .offset(x: direction * CGFloat(step) * ReminderRulerScale.pointsPerHour)
            }
        }
        .frame(width: Self.stripWidth, height: 16)
        .accessibilityHidden(true)
    }

    private static func label(hour: Int, locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let wrappedHour = ReminderRulerScale.wrapped(hour * 60) / 60
        let date = calendar.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: wrappedHour)) ?? .now
        let style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar, timeZone: .gmt).hour()
        return date.formatted(style)
    }
}

/// Strongest under the pointer, fading toward the card's edges (Paper: 1.0,
/// 0.6 and 0.3 for the hour labels). Fixed to the window, not the strip.
private struct RulerFade: View {
    let edgeOpacity: Double

    var body: some View {
        LinearGradient(
            stops: [
                .init(color: .black.opacity(edgeOpacity), location: 0),
                .init(color: .black.opacity(0.3), location: 0.07),
                .init(color: .black.opacity(0.6), location: 0.25),
                .init(color: .black, location: 0.5),
                .init(color: .black.opacity(0.6), location: 0.75),
                .init(color: .black.opacity(0.3), location: 0.93),
                .init(color: .black.opacity(edgeOpacity), location: 1)
            ],
            startPoint: .leading,
            endPoint: .trailing
        )
    }
}

/// Every tick for the strip in one Canvas. Each hour looks the same, so this
/// draws once and never again.
private struct RulerTicks: View {
    var body: some View {
        Canvas(rendersAsynchronously: false) { context, size in
            let ticks = Int((size.width / ReminderRulerScale.pointsPerTick).rounded(.down))
            let mid = size.width / 2
            let half = ticks / 2
            for index in -half...half {
                let isHour = index % ReminderRulerScale.ticksPerHour == 0
                let height: CGFloat = isHour ? 22 : 12
                let x = mid + CGFloat(index) * ReminderRulerScale.pointsPerTick - 1
                let rect = CGRect(x: x, y: size.height - height, width: 2, height: height)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: 1),
                    with: .color(PillieTheme.textPrimary.opacity(isHour ? 0.6 : 0.28))
                )
            }
        }
        .accessibilityHidden(true)
    }
}

private struct RulerPointerCap: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX + 0.6, y: rect.minY + 1.6))
        path.addQuadCurve(to: CGPoint(x: rect.minX + 1.4, y: rect.minY), control: CGPoint(x: rect.minX, y: rect.minY + 0.6))
        path.addLine(to: CGPoint(x: rect.maxX - 1.4, y: rect.minY))
        path.addQuadCurve(to: CGPoint(x: rect.maxX - 0.6, y: rect.minY + 1.6), control: CGPoint(x: rect.maxX, y: rect.minY + 0.6))
        path.closeSubpath()
        return path
    }
}

/// One selection tick per ruler tick. Prepared on touch down so the first
/// tick does not pay the Taptic Engine's wake-up on a moving frame.
@MainActor
private final class RulerHaptics {
    private let generator = UISelectionFeedbackGenerator()

    func prepare() { generator.prepare() }

    func tick() {
        generator.selectionChanged()
        generator.prepare()
    }
}

/// A horizontal pan over the ruler. A vertical pan fails at once, so the
/// Settings scroll view keeps the page scroll.
private struct RulerTouchSurface: UIViewRepresentable {
    let onTouchDown: () -> Void
    let onChanged: (CGFloat) -> Void
    let onEnded: (CGFloat) -> Void

    func makeUIView(context: Context) -> TouchView {
        let view = TouchView()
        view.backgroundColor = .clear
        let pan = UIPanGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.pan(_:)))
        pan.delegate = context.coordinator
        pan.maximumNumberOfTouches = 1
        view.addGestureRecognizer(pan)
        view.onTouchDown = { x in
            context.coordinator.touchDownX = x
            context.coordinator.parent.onTouchDown()
        }
        return view
    }

    func updateUIView(_ view: TouchView, context: Context) {
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator { Coordinator(parent: self) }

    final class TouchView: UIView {
        var onTouchDown: ((CGFloat) -> Void)?

        override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent?) {
            if let touch = touches.first { onTouchDown?(touch.location(in: self).x) }
            super.touchesBegan(touches, with: event)
        }
    }

    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var parent: RulerTouchSurface
        /// Measured from touch down, not from where the pan was recognised,
        /// so the ruler stays under the finger once it starts moving.
        var touchDownX: CGFloat?

        init(parent: RulerTouchSurface) { self.parent = parent }

        @objc func pan(_ recognizer: UIPanGestureRecognizer) {
            let view = recognizer.view
            switch recognizer.state {
            case .began, .changed:
                let x = recognizer.location(in: view).x
                parent.onChanged(touchDownX.map { x - $0 } ?? recognizer.translation(in: view).x)
            case .ended, .cancelled, .failed:
                parent.onEnded(recognizer.state == .ended ? recognizer.velocity(in: view).x : 0)
            default:
                break
            }
        }

        func gestureRecognizerShouldBegin(_ recognizer: UIGestureRecognizer) -> Bool {
            guard let pan = recognizer as? UIPanGestureRecognizer else { return true }
            let velocity = pan.velocity(in: pan.view)
            return abs(velocity.x) > abs(velocity.y)
        }
    }
}
