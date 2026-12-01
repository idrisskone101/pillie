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
            )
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
        guard tone.fuses, !(relation == .today && tone == .done) else { return nil }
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
        return snapshot.status == .breakDay || (snapshot.isBreak && !snapshot.isDue)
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

        return .today(todayContent(calendar: calendar))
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

    private func todayContent(calendar: Calendar) -> HistoryDaySlotContent.Today {
        let today = calendar.startOfDay(for: store.today)
        let snapshot = store.scheduleSnapshot(for: today)
        let streak = store.currentStreak
        let method = snapshot?.pack.method ?? store.pack.method

        return HistoryDaySlotContent.Today(
            date: PillieLocalization.formatted("history.day.today", locale: locale, arguments: dayAndMonth(today)),
            title: todayTitle(snapshot: snapshot, method: method),
            streak: streak > 0
                ? PillieLocalization.formatted("history.day.streak", locale: locale, arguments: Int64(streak))
                : nil,
            mark: todayMark(snapshot: snapshot, method: method)
        )
    }

    private func todayMark(snapshot: PillScheduleSnapshot?, method: ContraceptiveMethod) -> HistoryDaySlotContent.Today.Mark {
        switch method {
        case .patch: return .icon(.patch)
        case .ring: return .icon(.ring)
        case .pill:
            if snapshot?.status == .taken { return .pillTile("PackTilePopped") }
            if snapshot?.isBreak == true { return .pillTile("PackTilePlacebo") }
            return .pillTile("PackTileActive")
        }
    }

    private func todayTitle(snapshot: PillScheduleSnapshot?, method: ContraceptiveMethod) -> String? {
        guard let snapshot else { return nil }
        let time = SettingsPresentation.time(hour: store.reminderHour, minute: store.reminderMinute, locale: locale)

        if method == .pill {
            let number = Int64(snapshot.pack.regimen.day(atIndex: snapshot.cycleDayIndex).number)
            if snapshot.status == .taken {
                return PillieLocalization.formatted("history.day.pill_taken", locale: locale, arguments: number)
            }
            if snapshot.isBreak {
                return snapshot.isDue
                    ? PillieLocalization.formatted("pack_card.tile.sugar_pill", locale: locale, arguments: number)
                    : PillieLocalization.string("history.legend.break", locale: locale)
            }
            return PillieLocalization.formatted("history.day.pill_due", locale: locale, arguments: number, time)
        }

        if snapshot.status == .taken {
            return PillieLocalization.string("history.legend.completed", locale: locale)
        }
        if snapshot.isBreak || snapshot.status == .breakDay {
            return PillieLocalization.string(
                method == .patch ? "home.countdown.title.patch_free" : "home.countdown.title.ring_free",
                locale: locale
            )
        }
        if snapshot.isDue {
            return PillieLocalization.formatted("home.countdown.chip.due", locale: locale, arguments: time)
        }
        return PillieLocalization.string(
            method == .patch ? "home.countdown.subtitle.on_today" : "home.countdown.subtitle.in_today",
            locale: locale
        )
    }
}
