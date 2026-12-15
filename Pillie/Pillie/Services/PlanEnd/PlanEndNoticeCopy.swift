import Foundation

/// Copy for the two plan-end pushes. Plain and calm: the plan stops, her
/// reminders stop with it, and a tap brings them back. Every key lives in
/// `Notifications`. A line without a placeholder ignores its argument.
enum PlanEndNoticeCopy {
    /// The warning names the end day's weekday.
    static func title(
        for notice: ReminderSchedulePlanner.PlanEndNoticeIntent,
        calendar: Calendar = .current,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        let weekday = notice.endsAt.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone, capitalizationContext: .middleOfSentence)
                .weekday(.wide)
        )
        return PillieLocalization.formatted("\(prefix).\(notice.kind.rawValue).title", table: table, locale: locale, arguments: weekday)
    }

    /// The ended note names the reminder that stops.
    static func body(
        for notice: ReminderSchedulePlanner.PlanEndNoticeIntent,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        let time = SettingsPresentation.time(hour: notice.reminder.hour, minute: notice.reminder.minute, locale: locale)
        return PillieLocalization.formatted(bodyKey(notice.kind, cohort: notice.cohort), table: table, locale: locale, arguments: time)
    }

    /// Only the ended note names the lock, once she has chosen apps to block.
    static func bodyKey(_ kind: ReminderSchedulePlanner.PlanEndNoticeIntent.Kind, cohort: TrialEndPaywallCohort) -> String {
        guard kind == .ended, cohort == .blockerConfigured else { return "\(prefix).\(kind.rawValue).body" }
        return "\(prefix).ended.blocker.body"
    }

    private static let prefix = "notification.plan_end"
    private static let table = "Notifications"
}
