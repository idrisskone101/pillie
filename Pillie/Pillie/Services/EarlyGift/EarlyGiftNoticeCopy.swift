import Foundation

/// Copy for the early gift's two pushes (ADR 0008). Warm, never a hint that
/// reminders stay free. Every key lives in `Notifications`.
enum EarlyGiftNoticeCopy {
    static func title(
        for kind: ReminderSchedulePlanner.EarlyGiftNoticeIntent.Kind,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        PillieLocalization.string("notification.early_gift.\(kind.rawValue).title", table: "Notifications", locale: locale)
    }

    static func body(
        for kind: ReminderSchedulePlanner.EarlyGiftNoticeIntent.Kind,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        PillieLocalization.string("notification.early_gift.\(kind.rawValue).body", table: "Notifications", locale: locale)
    }
}
