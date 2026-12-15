//
//  HomePackProgress.swift
//  Pillie
//

import Foundation

/// Where the live day sits in a pill pack: what Home's pack card rings and what its header says.
struct HomePackProgress: Hashable, Sendable {
    enum Status: Hashable, Sendable {
        case finished
        case taken
        case missedYesterday(pillNumber: Int)
        case late(endsTomorrow: Bool)
        case breakDay
        case sugarPill(PackDay)
        case firstPill
        case lastHormonePill(PackRegimen.BreakKind)
        case pill
    }

    let regimen: PackRegimen
    /// Days since the pack's day 1: `totalDays` or more once the pack is finished.
    let elapsedDays: Int
    let isTodayTaken: Bool
    let missedDays: Set<Int>
    /// On day 1, the pill the pack before missed yesterday.
    let previousPackMissedPill: Int?
    let lateEndsTomorrow: Bool?
    /// The first moment of the calendar day at `now`. After midnight and before the
    /// reminder the live day is still yesterday's, so "today" and "tomorrow" in the
    /// card's lines are counted from here, not from the live day.
    let calendarToday: Date
    /// The day after the live one is already here on the calendar.
    let nextDayIsToday: Bool
    /// Calendar weekday (1 = Sunday) of the pack's day 1.
    let dayOneWeekday: Int
    /// Something in the card already covers the pills with no check-in: the white note while
    /// it asks (ENG-318), or the line left after "Missed it" (ENG-322). Either way the header
    /// leaves out its own "not checked in yesterday" line.
    var coversMissedPills = false

    init(
        regimen: PackRegimen,
        elapsedDays: Int,
        isTodayTaken: Bool,
        missedDays: Set<Int> = [],
        previousPackMissedPill: Int? = nil,
        lateUntil: Date? = nil,
        moment: LiveMoment
    ) {
        let calendar = moment.calendar
        self.regimen = regimen
        self.elapsedDays = elapsedDays
        self.isTodayTaken = isTodayTaken
        self.missedDays = missedDays
        self.previousPackMissedPill = previousPackMissedPill
        lateEndsTomorrow = lateUntil.map { !calendar.isDate($0, inSameDayAs: moment.now) }
        calendarToday = calendar.startOfDay(for: moment.now)
        nextDayIsToday = calendar.startOfDay(for: moment.today) < calendarToday
        let dayOne = calendar.date(byAdding: .day, value: -elapsedDays, to: calendar.startOfDay(for: moment.today)) ?? moment.today
        dayOneWeekday = calendar.component(.weekday, from: dayOne)
    }

    /// This progress with the header's line given over to whatever covers the missed pills.
    func covering(missedPills: Bool) -> HomePackProgress {
        var covering = self
        covering.coversMissedPills = missedPills
        return covering
    }

    var isFinished: Bool { elapsedDays >= regimen.totalDays }

    /// `totalDays` once the pack is finished, so every tile is out.
    var todayIndex: Int {
        min(elapsedDays, regimen.totalDays)
    }

    var marks: [Int: PackTileMark] {
        var marks = Dictionary(uniqueKeysWithValues: missedDays.map { ($0, PackTileMark.missed) })
        guard !isFinished else { return marks }
        if isTodayTaken {
            marks[todayIndex] = .taken
        } else if lateEndsTomorrow != nil {
            marks[todayIndex] = .late
        }
        return marks
    }

    /// What the pack card draws.
    var layout: PackCardLayout {
        PackCardLayout(regimen: regimen, todayIndex: todayIndex, marks: marks)
    }

    var status: Status {
        if !isTodayTaken, !coversMissedPills, let missedYesterday { return .missedYesterday(pillNumber: missedYesterday) }
        if isFinished { return .finished }
        let day = regimen.day(atIndex: elapsedDays)
        if isTodayTaken { return .taken }
        if let lateEndsTomorrow { return .late(endsTomorrow: lateEndsTomorrow) }
        switch day.kind {
        case .noPill: return .breakDay
        case .sugarPill: return .sugarPill(day)
        case .active:
            if day.number == 1 { return .firstPill }
            if day.number == regimen.activeDays, regimen.breakDays > 0 {
                return .lastHormonePill(regimen.breakKind)
            }
            return .pill
        }
    }

    /// Yesterday's pill when it went unlogged: this pack's, or the pack before's on day 1.
    private var missedYesterday: Int? {
        guard elapsedDays > 0 else { return previousPackMissedPill }
        return missedDays.contains(elapsedDays - 1) ? regimen.day(atIndex: elapsedDays - 1).number : nil
    }

    func title(locale: Locale) -> String {
        if isFinished {
            return PillieLocalization.string("home.pack.title.finished", locale: locale)
        }
        return Self.title(for: regimen.day(atIndex: elapsedDays), in: regimen, locale: locale)
    }

    static func title(for day: PackDay, in regimen: PackRegimen, locale: Locale) -> String {
        switch day.kind {
        case .active:
            // Counts the pills in the pack: a week off is no pills (ENG-253, "Pill 17 of 21").
            PillieLocalization.formatted(
                "home.pack.title.pill", locale: locale, arguments: day.number, regimen.pillCount
            )
        case .sugarPill:
            PillieLocalization.formatted(
                "home.pack.title.sugar_pill", locale: locale,
                arguments: day.number - regimen.activeDays, regimen.breakDays
            )
        case .noPill:
            PillieLocalization.formatted(
                "home.pack.title.break_day", locale: locale,
                arguments: day.number - regimen.activeDays, regimen.breakDays
            )
        }
    }

    /// What sits under the title (A2 · States and modules): the white time tag on a
    /// pill to take, the Late line on amber, or a plain line.
    func line(
        dueTag: HomeDueTag, reminderTime: String, takenTime: String?, takenYesterday: Bool, locale: Locale
    ) -> HomePackHeader.Line {
        switch status {
        case .pill, .firstPill, .lastHormonePill:
            .tag(dueTag, time: reminderTime)
        case .late:
            .late(subtitle(reminderTime: reminderTime, locale: locale))
        case .taken:
            .subtitle(
                subtitle(reminderTime: reminderTime, takenTime: takenTime, takenYesterday: takenYesterday, locale: locale),
                emphasized: true
            )
        case .finished, .missedYesterday, .breakDay, .sugarPill:
            .subtitle(subtitle(reminderTime: reminderTime, locale: locale), emphasized: false)
        }
    }

    /// A check-in made before the calendar day at `now` began.
    func wasYesterday(_ takenAt: Date) -> Bool {
        takenAt < calendarToday
    }

    /// The taken card's line beside Undo: the next pill, or a week with no pills starting.
    func nextNote(reminderTime: String, locale: Locale) -> String {
        let next = elapsedDays + 1
        if next < regimen.totalDays, regimen.day(atIndex: next).kind == .noPill {
            let key = nextDayIsToday ? "home.pack.next.break_today" : "home.pack.next.break_tomorrow"
            return PillieLocalization.string(key, locale: locale)
        }
        let key = nextDayIsToday ? "home.pack.next.today" : "home.pack.next.tomorrow"
        return PillieLocalization.formatted(key, locale: locale, arguments: reminderTime)
    }

    /// `takenTime` is the live day's check-in time; days logged before ENG-268 have none.
    /// `takenYesterday` says the check-in was before the calendar day at `now` began.
    func subtitle(
        reminderTime: String, takenTime: String? = nil, takenYesterday: Bool = false, locale: Locale
    ) -> String {
        switch status {
        case .finished:
            return PillieLocalization.string("home.pack.subtitle.finished", locale: locale)
        case .taken:
            guard let takenTime else { return PillieLocalization.string("home.pack.subtitle.taken", locale: locale) }
            let key = takenYesterday ? "home.pack.subtitle.taken_yesterday_at" : "home.pack.subtitle.taken_at"
            return PillieLocalization.formatted(key, locale: locale, arguments: takenTime)
        case .missedYesterday(let pillNumber):
            return PillieLocalization.formatted(
                "home.pack.subtitle.missed_yesterday", locale: locale, arguments: pillNumber
            )
        case .late(let endsTomorrow):
            let key = endsTomorrow ? "home.pack.late.until_tomorrow" : "home.pack.late.until_today"
            return PillieLocalization.formatted(key, locale: locale, arguments: reminderTime)
        case .breakDay:
            return PillieLocalization.formatted(
                "home.pack.subtitle.break_day", locale: locale, arguments: nextPackWeekdayName(locale: locale)
            )
        case .sugarPill(let day):
            return PillieLocalization.formatted(
                "home.pack.subtitle.sugar_pill", locale: locale,
                arguments: day.number, regimen.totalDays, nextPackWeekdayName(locale: locale)
            )
        case .firstPill:
            return PillieLocalization.formatted(
                "home.pack.subtitle.first_pill", locale: locale, arguments: regimenName(locale: locale)
            )
        case .lastHormonePill(let breakKind):
            let key = breakKind == .sugarPills
                ? "home.pack.subtitle.last_pill_sugar"
                : "home.pack.subtitle.last_pill_break"
            return PillieLocalization.string(key, locale: locale)
        case .pill:
            return PillieLocalization.formatted(
                "home.pack.subtitle.due", locale: locale, arguments: regimenName(locale: locale), reminderTime
            )
        }
    }

    private func regimenName(locale: Locale) -> String {
        PackChoice(regimen).displayName(locale: locale)
    }

    private func nextPackWeekdayName(locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        let weekday = (dayOneWeekday - 1 + regimen.totalDays) % 7
        return calendar.weekdaySymbols[weekday]
    }
}

extension HomePackProgress {
    /// Home's pill pack as the store reads it on the live day.
    static func live(store: PillStore, isTodayTaken: Bool, now: Date, calendar: Calendar = .current) -> HomePackProgress {
        let pack = store.pack
        let today = store.today
        let elapsedDays = pack.elapsedCycleDays(on: today)
        let lateUntil: Date? = if case .late(let until)? = store.doseStanding(on: today) { until } else { nil }
        return HomePackProgress(
            regimen: pack.regimen,
            elapsedDays: elapsedDays,
            isTodayTaken: isTodayTaken,
            missedDays: missedDays(in: store, elapsedDays: elapsedDays, totalDays: pack.regimen.totalDays, today: today, calendar: calendar),
            previousPackMissedPill: elapsedDays == 0
                ? calendar.date(byAdding: .day, value: -1, to: today).flatMap { missedPill(on: $0, in: store) }
                : nil,
            lateUntil: lateUntil,
            moment: LiveMoment(today: today, now: now, calendar: calendar)
        )
    }

    /// The number of a missed pill, read from the pack that held it.
    private static func missedPill(on day: Date, in store: PillStore) -> Int? {
        guard let snapshot = store.scheduleSnapshot(for: day), snapshot.status == .missed else { return nil }
        return snapshot.pack.regimen.day(atIndex: snapshot.cycleDayIndex).number
    }

    private static func missedDays(
        in store: PillStore,
        elapsedDays: Int,
        totalDays: Int,
        today: Date,
        calendar: Calendar
    ) -> Set<Int> {
        let pastDays = min(elapsedDays, totalDays)
        guard pastDays > 0, var day = calendar.date(byAdding: .day, value: -elapsedDays, to: today) else { return [] }
        var missed: Set<Int> = []
        for index in 0..<pastDays {
            if store.statusForDate(day) == .missed { missed.insert(index) }
            day = calendar.date(byAdding: .day, value: 1, to: day) ?? day
        }
        return missed
    }
}
