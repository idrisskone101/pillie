import Foundation

enum HistoryPresentation {
    enum DayStatus {
        case completed
        case unlogged
        case breakDay
        /// The live day, its dose still open.
        case today
    }

    static func dayAccessibilityLabel(
        date: Date,
        status: DayStatus?,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        let dateText = date.formatted(
            Date.FormatStyle()
                .day()
                .month(.wide)
                .year()
                .locale(locale)
        )
        guard let status else { return dateText }
        let statusKey = switch status {
        case .completed: "history.legend.completed"
        case .unlogged: "history.legend.unlogged"
        case .breakDay: "history.legend.break"
        case .today: "pack_card.tile.state.today"
        }
        return PillieLocalization.formatted(
            "history.accessibility.day",
            locale: locale,
            arguments: dateText,
            PillieLocalization.string(statusKey, locale: locale)
        )
    }

    static func doseSubtitle(
        reminderHour: Int,
        reminderMinute: Int,
        method: ContraceptiveMethod,
        locale: Locale = PillieLocalization.appLocale
    ) -> String {
        let timeKey: String
        switch reminderHour {
        case 5..<12:
            timeKey = "history.dayCorrection.subtitle.morning"
        case 12..<17:
            timeKey = "history.dayCorrection.subtitle.afternoon"
        default:
            timeKey = "history.dayCorrection.subtitle.evening"
        }

        let methodNoun = PillieLocalization.string(
            "history.dayCorrection.method.\(method.rawValue)",
            locale: locale
        )
        let timeText = SettingsPresentation.time(hour: reminderHour, minute: reminderMinute, locale: locale)
        return PillieLocalization.formatted(timeKey, locale: locale, arguments: methodNoun, timeText)
    }
}
