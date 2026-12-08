import Foundation

/// Copy for the three legacy sunset pushes (ADR 0008). Warm, never a hint
/// that reminders stay free. Every key lives in `Notifications`.
enum LegacySunsetNoticeCopy {
    static func title(
        for notice: ReminderSchedulePlanner.LegacySunsetNoticeIntent,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        PillieLocalization.string("\(prefix).\(notice.kind.rawValue).title", table: table, locale: locale)
    }

    static func body(
        for notice: ReminderSchedulePlanner.LegacySunsetNoticeIntent,
        calendar: Calendar = .current,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        let key = bodyKey(kind: notice.kind, method: notice.method, mentionsEarlyPrice: notice.mentionsEarlyPrice)
        guard notice.kind == .threeDaysLeft else {
            return PillieLocalization.string(key, table: table, locale: locale)
        }
        let weekday = LegacySunsetDates.string(notice.lastFreeDay, .weekday, calendar: calendar, locale: locale)
        return PillieLocalization.formatted(key, table: table, locale: locale, arguments: weekday)
    }

    static func bodyKey(
        kind: ReminderSchedulePlanner.LegacySunsetNoticeIntent.Kind,
        method: ContraceptiveMethod,
        mentionsEarlyPrice: Bool
    ) -> String {
        let price = mentionsEarlyPrice ? "" : ".no_early_price"
        switch kind {
        case .threeDaysLeft: return "\(prefix).three_days\(price).body"
        case .lastDay: return "\(prefix).last_day.body"
        case .ended: return "\(prefix).ended.\(method.rawValue)\(price).body"
        }
    }

    private static let prefix = "notification.legacy_sunset"
    private static let table = "Notifications"
}
