import Foundation

/// What happened on one History day, read from the store once. The day card writes
/// its title from it; the folded week's day list (ENG-269) can write its row from
/// the same facts.
struct HistoryDayFacts: Equatable {
    enum Outcome: Equatable {
        /// `at` is the check-in time, stored only for doses checked in on their own day.
        case taken(at: Date?)
        /// Backfilled as taken before Pillie tracked the pack (ENG-256 pale green).
        case takenBefore
        /// `daysLate` is set when a missed patch or ring task was logged late from Home.
        case missed(daysLate: Int?)
        case sugarPill
        /// `scheduled` is a break in the routine; otherwise she marked a due day as a break.
        case breakDay(scheduled: Bool)
        case due
        /// A patch or ring day with nothing to do.
        case rest
    }

    let method: ContraceptiveMethod
    /// The day's number in the pack: pill 8, or day 8 of a patch or ring cycle.
    let number: Int
    let isToday: Bool
    let outcome: Outcome

    /// The bold line of the day card. Nil when there is nothing to say beyond the date.
    func title(reminderTime: String, locale: Locale) -> String? {
        let number = Int64(number)
        func string(_ key: String) -> String { PillieLocalization.string(key, locale: locale) }

        switch (method, outcome) {
        case (.pill, .taken(let at)):
            guard let at else { return PillieLocalization.formatted("history.day.pill_taken", locale: locale, arguments: number) }
            return PillieLocalization.formatted("history.day.pill_taken_at", locale: locale, arguments: number, Self.time(at, locale: locale))
        case (.pill, .takenBefore):
            return PillieLocalization.formatted("history.day.pill_counts_done", locale: locale, arguments: number)
        case (.pill, .missed):
            return PillieLocalization.formatted("history.day.pill_in_pack", locale: locale, arguments: number)
        case (.pill, .sugarPill):
            return PillieLocalization.formatted("pack_card.tile.sugar_pill", locale: locale, arguments: number)
        case (.pill, .breakDay), (_, .breakDay(scheduled: false)):
            return string("history.legend.break")
        case (.pill, .due):
            return PillieLocalization.formatted("history.day.pill_due", locale: locale, arguments: number, reminderTime)
        case (.pill, .rest):
            return nil
        case (_, .taken), (_, .takenBefore):
            return string("history.legend.completed")
        case (_, .missed):
            return string("history.legend.unlogged")
        case (_, .sugarPill), (_, .breakDay(scheduled: true)):
            return string(method == .patch ? "home.countdown.title.patch_free" : "home.countdown.title.ring_free")
        case (_, .due):
            return PillieLocalization.formatted("home.countdown.chip.due", locale: locale, arguments: reminderTime)
        case (_, .rest):
            guard isToday else { return nil }
            return string(method == .patch ? "home.countdown.subtitle.on_today" : "home.countdown.subtitle.in_today")
        }
    }

    /// The amber line under a missed patch or ring task that was logged late.
    func lateLine(locale: Locale) -> String? {
        guard case .missed(let daysLate?) = outcome else { return nil }
        return PillieLocalization.formatted("history.catch_up.logged_late", locale: locale, arguments: Int64(daysLate))
    }

    /// The short line at the end of a day list row, or nil for a day with nothing to report.
    func rowStatus(locale: Locale) -> HistoryDayListRow.Status? {
        func string(_ key: String) -> String { PillieLocalization.string(key, locale: locale) }

        switch (method, outcome) {
        case (.pill, .taken(let at?)):
            let text = PillieLocalization.formatted("history.list.taken_at", locale: locale, arguments: Self.time(at, locale: locale))
            return .init(text: text, tone: .done)
        case (.pill, .taken(nil)):
            return .init(text: string("history.dayCorrection.taken.title"), tone: .done)
        case (.pill, .takenBefore):
            return .init(text: string("history.dayCorrection.taken.title"), tone: .doneBefore)
        case (_, .taken):
            return .init(text: string("history.legend.completed"), tone: .done)
        case (_, .takenBefore):
            return .init(text: string("history.legend.completed"), tone: .doneBefore)
        case (_, .missed):
            return .init(text: string("history.legend.unlogged"), tone: .missed)
        case (_, .sugarPill), (_, .breakDay):
            return .init(text: string("history.legend.break"), tone: .breakDay)
        case (_, .due), (_, .rest):
            return nil
        }
    }

    private static func time(_ date: Date, locale: Locale) -> String {
        let parts = Calendar.current.dateComponents([.hour, .minute], from: date)
        return SettingsPresentation.time(hour: parts.hour ?? 0, minute: parts.minute ?? 0, locale: locale)
    }
}

/// One past day in the list under the folded week (ENG-269).
struct HistoryDayListRow: Equatable, Identifiable {
    enum Tone: Equatable {
        case done
        /// Taken before Pillie tracked the pack.
        case doneBefore
        case missed
        case breakDay
    }

    struct Status: Equatable {
        let text: String
        let tone: Tone
    }

    let date: Date
    let monthID: String
    let day: Int
    /// "Monday 16"; a day outside this month carries its month too.
    let label: String
    let status: Status

    var id: Date { date }
}

/// A run of day list rows, newest first, and where the next run starts.
struct HistoryDayListPage: Equatable {
    var rows: [HistoryDayListRow]
    /// The newest day not read yet. Nil once the list has reached the first pack.
    var next: Date?
}
