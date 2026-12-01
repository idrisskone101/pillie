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
}
