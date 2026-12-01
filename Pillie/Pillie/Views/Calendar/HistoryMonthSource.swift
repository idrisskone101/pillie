//
//  HistoryMonthSource.swift
//  Pillie
//

import Foundation

/// Reads the store once per month and turns it into the value types History draws.
/// Everything here runs when a month is warmed, never while a page slides.
@MainActor
struct HistoryMonthSource {
    let store: PillStore
    let locale: Locale

    var calendar: Calendar {
        var value = Calendar.current
        value.locale = locale
        return value
    }

    // MARK: - Month

    func model(for month: Date, snapshots: [Int: PillScheduleSnapshot]) -> HistoryMonthModel {
        let calendar = calendar
        let monthStart = MonthCursor.monthStart(for: month, calendar: calendar)
        guard let dayRange = calendar.range(of: .day, in: .month, for: monthStart) else { return .empty }
        let today = calendar.startOfDay(for: store.today)

        var days: [HistoryMonthModel.DayInput] = []
        days.reserveCapacity(dayRange.count)
        for day in dayRange {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart) else { continue }
            days.append(dayInput(date: date, snapshot: snapshots[day], today: today, calendar: calendar))
        }

        return HistoryMonthModel.layout(
            id: MonthCursor.identity(for: monthStart, calendar: calendar),
            days: days,
            firstColumn: firstColumn(of: monthStart, calendar: calendar),
            toneBefore: fusedTone(at: calendar.date(byAdding: .day, value: -1, to: monthStart), today: today, calendar: calendar),
            toneAfter: fusedTone(
                at: calendar.date(byAdding: .day, value: dayRange.count, to: monthStart),
                today: today,
                calendar: calendar
            ),
            isAhead: monthStart > today
        )
    }

    /// Initials in the locale's week order, starting on its first weekday.
    var weekdaySymbols: [String] {
        let calendar = calendar
        let symbols = calendar.veryShortStandaloneWeekdaySymbols
        let start = calendar.firstWeekday - 1
        return Array(symbols[start...] + symbols[..<start])
    }

    func firstColumn(of monthStart: Date, calendar: Calendar) -> Int {
        let weekday = calendar.component(.weekday, from: monthStart)
        return (weekday - calendar.firstWeekday + 7) % 7
    }

    private func relation(of date: Date, today: Date) -> CalendarDayRelation {
        if Calendar.current.isDate(date, inSameDayAs: today) { return .today }
        return date < today ? .past : .future
    }

    private func dayInput(
        date: Date,
        snapshot: PillScheduleSnapshot?,
        today: Date,
        calendar: Calendar
    ) -> HistoryMonthModel.DayInput {
        let relation = relation(of: date, today: today)
        let tone = HistoryDayTone.resolve(snapshot: snapshot, relation: relation)
        let presentation = CalendarDayPresentation.resolve(
            snapshot: snapshot,
            fallbackMethod: store.pack.method,
            relation: relation
        )
        let decided = relation != .future && snapshot?.countsTowardAdherence == true
        return HistoryMonthModel.DayInput(
            tone: tone,
            isToday: relation == .today,
            marker: marker(for: snapshot),
            isEditable: snapshot.flatMap { HistoryEditableDay(snapshot: $0, relation: relation) } != nil,
            accessibilityLabel: HistoryPresentation.dayAccessibilityLabel(
                date: date,
                status: presentation.historyStatus,
                locale: locale
            ),
            countsAsDone: decided && snapshot?.status == .taken,
            countsAsMissed: decided && snapshot?.status == .missed
        )
    }

    private func marker(for snapshot: PillScheduleSnapshot?) -> HistoryDayCell.Marker? {
        switch snapshot?.actionType ?? snapshot?.dueAction?.type {
        case .patchChange, .patchRemove: .patchChange
        case .ringInsert, .ringRemove, .ringReinsert: .ringChange
        default: nil
        }
    }

    private func fusedTone(at date: Date?, today: Date, calendar: Calendar) -> HistoryDayTone? {
        guard let date else { return nil }
        let day = calendar.startOfDay(for: date)
        let relation = relation(of: day, today: today)
        let tone = HistoryDayTone.resolve(snapshot: store.scheduleSnapshot(for: day), relation: relation)
        guard tone.fuses, relation != .today else { return nil }
        return tone
    }

    // MARK: - Chips

    /// Days from today to the first day of the next break, or nil when the routine has none ahead.
    func daysUntilNextBreak() -> Int? {
        let calendar = calendar
        let today = calendar.startOfDay(for: store.today)
        var previousIsBreak = isBreak(store.scheduleSnapshot(for: today))
        for offset in 1...120 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: today) else { return nil }
            let snapshot = store.scheduleSnapshot(for: date)
            let isBreak = isBreak(snapshot)
            if isBreak && !previousIsBreak { return offset }
            previousIsBreak = isBreak
        }
        return nil
    }

    private func isBreak(_ snapshot: PillScheduleSnapshot?) -> Bool {
        guard let snapshot else { return false }
        return snapshot.status == .breakDay || snapshot.isBreak
    }

    // MARK: - Day slot

    func slotContent(for month: Date) -> HistoryDaySlotContent {
        let calendar = calendar
        let monthStart = MonthCursor.monthStart(for: month, calendar: calendar)
        let monthTitle = monthStart.formatted(Date.FormatStyle().month(.wide).year().locale(locale))

        if let firstDay = firstTrackedDay(calendar: calendar),
           let nextMonth = calendar.date(byAdding: .month, value: 1, to: monthStart),
           nextMonth <= firstDay {
            return .beforeStart(
                month: monthTitle,
                started: PillieLocalization.formatted(
                    "history.month.before_start.body",
                    locale: locale,
                    arguments: dayAndMonth(firstDay)
                )
            )
        }

        if monthStart > MonthCursor.monthStart(for: store.today, calendar: calendar),
           let ahead = aheadContent(from: monthStart, monthTitle: monthTitle, calendar: calendar) {
            return ahead
        }

        return .today(dayContent(for: store.today) ?? emptyToday(calendar: calendar))
    }

    private func firstTrackedDay(calendar: Calendar) -> Date? {
        store.packs
            .map { calendar.startOfDay(for: $0.firstLiveDay ?? $0.startDate) }
            .min()
    }

    private func dayAndMonth(_ date: Date) -> String {
        date.formatted(Date.FormatStyle().month(.wide).day().locale(locale))
    }

    private func aheadContent(from monthStart: Date, monthTitle: String, calendar: Calendar) -> HistoryDaySlotContent? {
        var previousIsBreak = isBreak(
            calendar.date(byAdding: .day, value: -1, to: monthStart).flatMap { store.scheduleSnapshot(for: $0) }
        )
        var breakStart: Date?
        for offset in 0..<62 {
            guard let date = calendar.date(byAdding: .day, value: offset, to: monthStart) else { return nil }
            let snapshot = store.scheduleSnapshot(for: date)
            let isBreak = isBreak(snapshot)
            if let start = breakStart, !isBreak {
                return .ahead(
                    month: monthTitle,
                    title: breakTitle(start: start),
                    body: PillieLocalization.formatted(
                        store.pack.method == .pill ? "history.month.ahead.body.pill" : "history.month.ahead.body.cycle",
                        locale: locale,
                        arguments: dayAndMonth(date)
                    )
                )
            }
            if breakStart == nil, isBreak, !previousIsBreak {
                breakStart = date
            }
            previousIsBreak = isBreak
        }
        return breakStart.map { .ahead(month: monthTitle, title: breakTitle(start: $0), body: nil) }
    }

    private func breakTitle(start: Date) -> String {
        let key = switch store.pack.method {
        case .pill: "history.month.ahead.title"
        case .patch: "history.month.ahead.title.patch"
        case .ring: "history.month.ahead.title.ring"
        }
        return PillieLocalization.formatted(key, locale: locale, arguments: dayAndMonth(start))
    }

    // MARK: - Day card

    /// The day card for one day, or nil for a day before pill 1, which stays inert (ENG-256).
    func dayContent(for date: Date) -> HistoryDaySlotContent.Day? {
        let calendar = calendar
        let day = calendar.startOfDay(for: date)
        let relation = relation(of: day, today: calendar.startOfDay(for: store.today))
        guard let snapshot = store.scheduleSnapshot(for: day),
              let facts = facts(for: snapshot, relation: relation) else { return nil }
        let isToday = relation == .today
        let streak = store.currentStreak

        let detail: HistoryDaySlotContent.Day.Detail?
        if isToday {
            detail = streak > 0
                ? .streak(PillieLocalization.formatted("history.day.streak", locale: locale, arguments: Int64(streak)))
                : nil
        } else {
            detail = facts.lateLine(locale: locale).map { .late($0) }
        }

        return HistoryDaySlotContent.Day(
            date: dateLine(day, isToday: isToday),
            title: facts.title(
                reminderTime: SettingsPresentation.time(hour: store.reminderHour, minute: store.reminderMinute, locale: locale),
                locale: locale
            ),
            detail: detail,
            mark: mark(for: facts, snapshot: snapshot),
            ring: ring(for: facts),
            correction: HistoryEditableDay(snapshot: snapshot, relation: relation)
        )
    }

    /// What happened on a day, or nil for a day no schedule owns.
    func facts(for snapshot: PillScheduleSnapshot, relation: CalendarDayRelation) -> HistoryDayFacts? {
        let method = snapshot.pack.method
        // A sugar pill she marked as a break reads as a break.
        let isSugarPill = method == .pill && snapshot.isBreak && snapshot.isDue && snapshot.status != .breakDay
        let outcome: HistoryDayFacts.Outcome
        switch HistoryDayTone.resolve(snapshot: snapshot, relation: relation) {
        case .faint:
            return nil
        case .done:
            outcome = .taken(at: store.takenAt(on: snapshot.date))
        case .doneBefore:
            outcome = .takenBefore
        case .missed:
            outcome = .missed(daysLate: daysLate(snapshot))
        case .breakPast, .breakAhead:
            outcome = isSugarPill ? .sugarPill : .breakDay(scheduled: snapshot.isBreak)
        case .plain:
            outcome = isSugarPill ? .sugarPill : (snapshot.isDue ? .due : .rest)
        }
        return HistoryDayFacts(
            method: method,
            number: method == .pill
                ? snapshot.pack.regimen.day(atIndex: snapshot.cycleDayIndex).number
                : snapshot.cycleDayIndex + 1,
            isToday: relation == .today,
            outcome: outcome
        )
    }

    // MARK: - Day list

    /// Past days with something to report, newest first, from `start` back toward the
    /// first pack. It stops after `limit` rows; patch and ring days with no task are skipped.
    func dayList(from start: Date, limit: Int) -> HistoryDayListPage {
        let calendar = calendar
        let today = calendar.startOfDay(for: store.today)
        // The list goes back to the first pack's first pill: pills from before Pillie count as taken.
        guard let firstDay = store.packs.map({ calendar.startOfDay(for: $0.startDate) }).min() else {
            return HistoryDayListPage(rows: [], next: nil)
        }
        let thisMonth = MonthCursor.monthStart(for: today, calendar: calendar)
        var rows: [HistoryDayListRow] = []
        var day = calendar.startOfDay(for: start)
        while day >= firstDay {
            if rows.count == limit { return HistoryDayListPage(rows: rows, next: day) }
            if let snapshot = store.scheduleSnapshot(for: day),
               let status = facts(for: snapshot, relation: .past)?.rowStatus(locale: locale) {
                let monthStart = MonthCursor.monthStart(for: day, calendar: calendar)
                let format = Date.FormatStyle().weekday(.wide).day().locale(locale)
                rows.append(HistoryDayListRow(
                    date: day,
                    monthID: MonthCursor.identity(for: monthStart, calendar: calendar),
                    day: calendar.component(.day, from: day),
                    label: day.formatted(monthStart == thisMonth ? format : format.month(.abbreviated)),
                    status: status
                ))
            }
            guard let previous = calendar.date(byAdding: .day, value: -1, to: day) else { break }
            day = previous
        }
        return HistoryDayListPage(rows: rows, next: nil)
    }

    /// The first day list run starts yesterday; today is in the day card.
    var dayListStart: Date? {
        calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: store.today))
    }

    /// Whole days between a missed patch or ring task and its late log from Home, as the day sheet counts them.
    private func daysLate(_ snapshot: PillScheduleSnapshot) -> Int? {
        guard let caughtUpAt = store.caughtUpAt(on: snapshot.date) else { return nil }
        let loggedOn = LiveDoseDay.on(caughtUpAt, reminderHour: store.reminderHour, reminderMinute: store.reminderMinute)
        let days = Calendar.current.dateComponents([.day], from: snapshot.date, to: loggedOn).day ?? 0
        return max(1, days)
    }

    private func dateLine(_ day: Date, isToday: Bool) -> String {
        if isToday {
            return PillieLocalization.formatted("history.day.today", locale: locale, arguments: dayAndMonth(day))
        }
        return day.formatted(Date.FormatStyle().weekday(.wide).month(.wide).day().locale(locale))
    }

    private func emptyToday(calendar: Calendar) -> HistoryDaySlotContent.Day {
        let streak = store.currentStreak
        return HistoryDaySlotContent.Day(
            date: dateLine(calendar.startOfDay(for: store.today), isToday: true),
            title: nil,
            detail: streak > 0
                ? .streak(PillieLocalization.formatted("history.day.streak", locale: locale, arguments: Int64(streak)))
                : nil,
            mark: store.pack.method == .pill ? .pillTile("PackTileActive") : .icon(store.pack.method == .patch ? .patch : .ring, .coral),
            ring: .today,
            correction: nil
        )
    }

    private func mark(for facts: HistoryDayFacts, snapshot: PillScheduleSnapshot) -> HistoryDaySlotContent.Day.Mark {
        switch facts.method {
        case .patch: return .icon(.patch, .coral)
        case .ring: return .icon(.ring, .coral)
        case .pill:
            switch facts.outcome {
            case .taken, .takenBefore: return .pillTile("PackTilePopped")
            case .sugarPill: return .pillTile("PackTilePlacebo")
            case .breakDay(let scheduled): return .pillTile(scheduled ? "PackTilePlacebo" : "PackTileActive")
            case .missed, .due, .rest: return .pillTile(snapshot.isBreak ? "PackTilePlacebo" : "PackTileActive")
            }
        }
    }

    private func ring(for facts: HistoryDayFacts) -> HistoryDaySlotContent.Day.Ring {
        switch facts.outcome {
        case .taken, .takenBefore: return .done
        case .missed: return facts.isToday ? .today : .missed
        case .sugarPill, .breakDay: return facts.isToday ? .today : .breakDay
        case .due, .rest: return facts.isToday ? .today : .plain
        }
    }
}
