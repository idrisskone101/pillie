//
//  ReminderTimeRuler.swift
//  Pillie
//

import SwiftUI

/// The coral card at the top of Settings: the reminder time and the wheel
/// that changes it. Saves once, when the wheel comes to rest, through the
/// same path the old time editor's Save used.
struct ReminderTimeCard: View {
    /// Minutes after midnight, as stored.
    let minutes: Int
    let onCommit: (_ minutes: Int) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.layoutDirection) private var layoutDirection
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    /// The minute under the pointer since the last turn, until the store holds it.
    @State private var turned: Int?

    private var shown: Int { turned ?? minutes }

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 2) {
                Text(PillieLocalization.string("settings.reminder_time.every_day", locale: locale))
                    .font(.pillie(14, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary.opacity(0.7))
                ReminderTimeLabel(text: ReminderTimeText.make(minutes: shown, locale: locale))
            }
            wheel
        }
        .padding(20)
        .frame(maxWidth: .infinity)
        .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
        .shadow(color: Color(hex: "F08C86").opacity(0.28), radius: 12, y: 12)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(title)
        .accessibilityValue(ReminderTimeText.string(minutes: shown, locale: locale))
        .accessibilityAdjustableAction { adjustment in
            switch adjustment {
            case .increment: set(shown + 1)
            case .decrement: set(shown - 1)
            @unknown default: break
            }
        }
        // A swipe moves one minute. These reach the hour and the ten minutes
        // without sixty swipes; each is named by the time it sets.
        .accessibilityAction(named: actionName(60)) { set(shown + 60) }
        .accessibilityAction(named: actionName(-60)) { set(shown - 60) }
        .accessibilityAction(named: actionName(10)) { set(shown + 10) }
        .accessibilityAction(named: actionName(-10)) { set(shown - 10) }
        .accessibilityIdentifier("settingsReminderRuler")
        .onChange(of: minutes) { turned = nil }
    }

    private var wheel: some View {
        ZStack(alignment: .top) {
            ReminderTimeWheel(
                minutes: shown,
                locale: locale,
                isRightToLeft: layoutDirection == .rightToLeft,
                allowsCoast: !accessibilityReduceMotion,
                onMinute: { turned = $0 },
                onSettle: { set($0) }
            )
            .frame(height: ReminderWheelView.height)
            Group {
                RoundedRectangle(cornerRadius: 2, style: .continuous)
                    .fill(PillieTheme.textPrimary)
                    .frame(width: 4, height: 40)
                RulerPointerCap()
                    .fill(PillieTheme.textPrimary)
                    .frame(width: 14, height: 9)
                    .offset(y: -12)
            }
            .allowsHitTesting(false)
        }
        .frame(height: ReminderWheelView.height, alignment: .top)
        .environment(\.layoutDirection, .leftToRight)
    }

    private var title: String {
        PillieLocalization.string("settings.reminder_time.title", locale: locale)
    }

    private func actionName(_ delta: Int) -> Text {
        Text(verbatim: "\(title), \(ReminderTimeText.string(minutes: shown + delta, locale: locale))")
    }

    private func set(_ next: Int) {
        let wrapped = ReminderWheel.wrapped(next)
        turned = wrapped
        onCommit(wrapped)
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
    /// formatter: the wheel asks for it on every minute it crosses.
    static func string(minutes: Int, locale: Locale) -> String {
        let wrapped = ReminderWheel.wrapped(minutes)
        return Formatters.shared.formatter(for: locale).string(from: Date(timeIntervalSinceReferenceDate: Double(wrapped * 60)))
    }

    /// The wheel's label on the hour: "8 AM", "08 Uhr".
    static func hourLabel(hour: Int, locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let date = calendar.date(from: DateComponents(year: 2001, month: 1, day: 1, hour: hour)) ?? .now
        let style = Date.FormatStyle(date: .omitted, time: .omitted, locale: locale, calendar: calendar, timeZone: .gmt).hour()
        return date.formatted(style)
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
