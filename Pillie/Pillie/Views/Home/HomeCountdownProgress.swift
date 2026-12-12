//
//  HomeCountdownProgress.swift
//  Pillie
//

import Foundation

/// Where a patch or ring cycle stands today: what Home's patch and ring card draws and says
/// (A2 · Patch and ring · Home card, ENG-249).
/// The day table is `RoutineDialDay`; late comes from `DoseStanding`; missed from the store's day status.
struct HomeCountdownProgress: Hashable, Sendable {
    enum Task: Hashable, Sendable {
        case putOnPatch
        case changePatch(Int)
        case takeOffPatch
        case ringIn
        case ringOut
        case newRingIn
    }

    enum State: Hashable, Sendable {
        case due(Task)
        case logged(Task)
        case wearing
        case late(Task, endsTomorrow: Bool)
        case missed(Task)
        case offWeek
        /// The cycle is over and nothing can be logged until a new one starts (`PillStore.isRefillDue`).
        case newCycleDue(Task)
    }

    /// What sits on the white dish.
    enum Photo: Hashable, Sendable {
        case patch
        case patchPouch
        case ring
        case ringPouch
    }

    /// The ring around the dish.
    enum Dial: Hashable, Sendable {
        /// A day with nothing to do: one bead per day from the last task to the next,
        /// `passed` of them filled and the next one ringed as today.
        case beads(count: Int, passed: Int)
        /// Today's task, not yet logged: the dark ring with the tap badge.
        case due
        /// Past the reminder: the amber ring.
        case late
        /// The window closed without a log: the amber ring in dashes.
        case overdue
        /// Today's task logged: the green ring with the check.
        case logged
    }

    /// A step on the cycle strip.
    enum Mark: Hashable, Sendable {
        case done
        /// Where the cycle stands: the ink ring.
        case current
        case late
        case overdue
        /// The week off: the lavender pause, ahead or under way.
        case rest
        case upcoming
    }

    struct Milestone: Hashable, Sendable, Identifiable {
        enum Label: Hashable, Sendable {
            case patch(Int)
            case off
            case newPack
            case ringIn
            case ringOut
            case backIn
        }

        let cycleDay: Int
        let label: Label
        let mark: Mark
        /// The milestone that owns today; its label is bold.
        let isFocus: Bool

        var id: Int { cycleDay }
    }

    /// The white tag under the title.
    enum Tag: Hashable, Sendable {
        /// Nothing to do: the calendar and when the next task is, "Nov 21 · 8:00 AM".
        case next(String)
        /// A task due today. Home words it from its `HomeDueTag`.
        case due
        /// Late: the amber clock and "Until tomorrow 8:00 AM", with the i beside it.
        case late(String)
        /// Overdue: the amber calendar and "Was due yesterday".
        case overdue(String)
        /// Logged: "On today" in green, with Undo beside it.
        case logged(String)
    }

    /// A past task the store reads as missed: still waiting for a late log, or logged late.
    enum Miss: Hashable, Sendable {
        case pending
        case caughtUp(onLiveDay: Bool)
    }

    static let cycleLength = RoutineDialDay.cycleLength
    private static let freeWeekStart = RoutineDialDay.wearingDays + 1

    let method: RoutineDialMethod
    /// Days since the cycle's day 1, plus one. 29 or more once the cycle is over.
    let cycleDay: Int
    let state: State
    /// Days until the next task; 0 while a task is today's.
    let daysLeft: Int
    let nextTaskDate: Date?
    let dial: Dial
    let milestones: [Milestone]

    private let today: Date
    private let calendar: Calendar

    init(
        method: RoutineDialMethod,
        cycleDay: Int,
        isTodayTaken: Bool,
        standing: DoseStanding?,
        misses: [Int: Miss] = [:],
        reminderTime: ReminderTimeChange.Time,
        moment: LiveMoment
    ) {
        let calendar = moment.calendar
        self.method = method
        self.cycleDay = cycleDay
        self.today = calendar.startOfDay(for: moment.today)
        self.calendar = calendar

        let state = Self.state(
            method: method,
            cycleDay: cycleDay,
            isTodayTaken: isTodayTaken,
            standing: standing,
            misses: misses,
            now: moment.now,
            calendar: calendar
        )
        self.state = state

        let taskDays = Self.taskDays(for: method)
        let next = taskDays.first { $0 > cycleDay } ?? taskDays[taskDays.count - 1]
        let previous = taskDays.last { $0 <= cycleDay } ?? 1
        switch state {
        case .due, .newCycleDue: dial = .due
        case .late: dial = .late
        case .missed: dial = .overdue
        case .logged: dial = .logged
        case .wearing, .offWeek: dial = .beads(count: max(1, next - previous), passed: cycleDay - previous)
        }
        if state.hasOpenTask {
            daysLeft = 0
            nextTaskDate = nil
        } else {
            daysLeft = next - cycleDay
            nextTaskDate = calendar.date(byAdding: .day, value: daysLeft, to: self.today).flatMap {
                DoseWindow.reminder(for: $0, hour: reminderTime.hour, minute: reminderTime.minute, calendar: calendar)
            }
        }

        milestones = Self.milestones(
            method: method,
            cycleDay: cycleDay,
            state: state,
            misses: misses
        )
    }

    // MARK: Drawing

    /// The card's colour (A2 · Patch and ring): coral due, amber late or overdue, sage logged and on
    /// quiet days, lavender for the week off.
    var tone: HomeCardTone {
        switch state {
        case .due, .newCycleDue: .due
        case .late, .missed: .late
        case .logged, .wearing: .done
        case .offWeek: .rest
        }
    }

    /// The one being worn, or the next one waiting in its pouch: before a new one goes on, and
    /// from the moment the old one comes off through the week off.
    var showsPouch: Bool {
        switch state {
        case .wearing: false
        case .offWeek: true
        case .due(let task), .late(let task, _), .missed(let task), .newCycleDue(let task): task.putsOnANewOne
        case .logged(let task): !task.putsOnANewOne
        }
    }

    var photo: Photo {
        switch method {
        case .patch: showsPouch ? .patchPouch : .patch
        case .ring: showsPouch ? .ringPouch : .ring
        }
    }

    var isLogged: Bool {
        if case .logged = state { true } else { false }
    }

    // MARK: Copy

    func title(locale: Locale) -> String {
        let key: String
        var patchNumber: Int?
        switch titleKind {
        case .patch(let number):
            key = "home.countdown.title.patch"
            patchNumber = number
        case .patchFree: key = "home.countdown.title.patch_free"
        case .newPack: key = "home.countdown.title.new_pack"
        case .ringIn: key = "home.countdown.title.ring_in"
        case .ringFree: key = "home.countdown.title.ring_free"
        case .newRing: key = "home.countdown.title.new_ring"
        }
        guard let patchNumber else { return PillieLocalization.string(key, locale: locale) }
        return PillieLocalization.formatted(key, locale: locale, arguments: patchNumber, RoutineDialDay.patchCount)
    }

    /// "Today", "Late" or "Overdue" while a task is open; nil when the card counts days.
    func headline(locale: Locale) -> String? {
        let key: String? = switch state {
        case .due, .newCycleDue: "home.countdown.today"
        case .late: "home.countdown.late"
        case .missed: "home.countdown.missed"
        case .logged, .wearing, .offWeek: nil
        }
        return key.map { PillieLocalization.string($0, locale: locale) }
    }

    /// The day count with its unit, "5 days".
    func dayCount(locale: Locale) -> String {
        PillieLocalization.formatted("home.countdown.days", locale: locale, arguments: daysLeft)
    }

    /// The line under the day count, "until you change it".
    func countdownLine(locale: Locale) -> String {
        PillieLocalization.string(untilKey, locale: locale)
    }

    func tag(reminderTime: String, locale: Locale) -> Tag {
        switch state {
        case .due, .newCycleDue:
            return .due
        case .late(_, let endsTomorrow):
            let key = endsTomorrow ? "home.countdown.chip.until_tomorrow" : "home.countdown.chip.until_today"
            return .late(PillieLocalization.formatted(key, locale: locale, arguments: reminderTime))
        case .missed:
            let taskDay = CatchUpWindow.taskDay(on: cycleDay, method: method) ?? cycleDay - 1
            guard cycleDay - taskDay > 1,
                  let dueDay = calendar.date(byAdding: .day, value: taskDay - cycleDay, to: today) else {
                return .overdue(PillieLocalization.string("home.countdown.chip.missed_yesterday", locale: locale))
            }
            return .overdue(PillieLocalization.formatted(
                "home.countdown.chip.missed_on", locale: locale, arguments: shortDate(dueDay, locale: locale)
            ))
        case .logged(let task):
            let key = switch task {
            case .putOnPatch, .changePatch: "home.countdown.subtitle.on_today"
            case .takeOffPatch: "home.countdown.subtitle.off_today"
            case .ringIn, .newRingIn: "home.countdown.subtitle.in_today"
            case .ringOut: "home.countdown.subtitle.out_today"
            }
            return .logged(PillieLocalization.string(key, locale: locale))
        case .wearing, .offWeek:
            guard let nextTaskDate else { return .next(reminderTime) }
            return .next(PillieLocalization.formatted(
                "home.countdown.chip.when", locale: locale, arguments: shortDate(nextTaskDate, locale: locale), reminderTime
            ))
        }
    }

    /// The card's button while a task is open: "Change to patch 3", "Remove ring", "Insert a new ring".
    func actionLabel(locale: Locale) -> String? {
        let task: Task
        switch state {
        case .due(let open), .late(let open, _), .missed(let open), .newCycleDue(let open): task = open
        case .logged, .wearing, .offWeek: return nil
        }
        return switch task {
        case .putOnPatch:
            PillieLocalization.formatted("home.countdown.task.put_on_patch", locale: locale, arguments: 1)
        case .changePatch(let number):
            PillieLocalization.formatted("home.countdown.task.change_patch", locale: locale, arguments: number)
        case .takeOffPatch:
            PillieLocalization.formatted("home.countdown.task.take_off_patch", locale: locale, arguments: RoutineDialDay.patchCount)
        case .ringIn, .newRingIn:
            PillieLocalization.string("home.countdown.task.new_ring", locale: locale)
        case .ringOut:
            PillieLocalization.string("today.action.remove_ring", locale: locale)
        }
    }

    private func shortDate(_ date: Date, locale: Locale) -> String {
        date.formatted(
            Date.FormatStyle(locale: locale, calendar: calendar, timeZone: calendar.timeZone)
                .month(.abbreviated)
                .day()
        )
    }

    func label(_ label: Milestone.Label, locale: Locale) -> String {
        switch label {
        case .patch(let number):
            PillieLocalization.formatted("home.countdown.milestone.patch", locale: locale, arguments: number)
        case .off: PillieLocalization.string("home.countdown.milestone.off", locale: locale)
        case .newPack: PillieLocalization.string("home.countdown.milestone.new_pack", locale: locale)
        case .ringIn: PillieLocalization.string("home.countdown.milestone.in", locale: locale)
        case .ringOut: PillieLocalization.string("home.countdown.milestone.out", locale: locale)
        case .backIn: PillieLocalization.string("home.countdown.milestone.back_in", locale: locale)
        }
    }

    private var untilKey: String {
        let next = cycleDay + daysLeft
        switch method {
        case .patch:
            if next > Self.cycleLength { return "home.countdown.until.new_patch" }
            return next > RoutineDialDay.wearingDays ? "home.countdown.until.take_off" : "home.countdown.until.change"
        case .ring:
            return next > Self.cycleLength ? "home.countdown.until.ring_in" : "home.countdown.until.ring_out"
        }
    }

    // MARK: Header

    private enum TitleKind {
        case patch(Int)
        case patchFree
        case newPack
        case ringIn
        case ringFree
        case newRing
    }

    private var titleKind: TitleKind {
        switch state {
        case .due(let task), .late(let task, _), .missed(let task), .newCycleDue(let task):
            return openTaskTitle(task)
        case .logged(let task):
            switch task {
            case .putOnPatch: return .patch(1)
            case .changePatch(let number): return .patch(number)
            case .takeOffPatch: return .patchFree
            case .ringIn, .newRingIn: return .ringIn
            case .ringOut: return .ringFree
            }
        case .wearing:
            let day = RoutineDialDay.day(min(cycleDay, Self.cycleLength), method: method)
            return method == .patch ? .patch(day.patchNumber ?? 1) : .ringIn
        case .offWeek:
            return method == .patch ? .patchFree : .ringFree
        }
    }

    /// What the card is called before the task is logged: the patch or ring it is about.
    private func openTaskTitle(_ task: Task) -> TitleKind {
        switch task {
        case .putOnPatch: cycleDay > Self.cycleLength ? .newPack : .patch(1)
        case .changePatch(let number): .patch(number)
        case .takeOffPatch: .patch(RoutineDialDay.patchCount)
        case .ringIn, .newRingIn: .newRing
        case .ringOut: .ringIn
        }
    }

    // MARK: Rules

    static func taskDays(for method: RoutineDialMethod) -> [Int] {
        RoutineDialDay.taskDays(method: method) + [cycleLength + 1]
    }

    static func task(onCycleDay day: Int, method: RoutineDialMethod) -> Task? {
        guard day <= cycleLength else { return method == .patch ? .putOnPatch : .newRingIn }
        let dialDay = RoutineDialDay.day(day, method: method)
        switch (method, dialDay.task) {
        case (_, nil): return nil
        case (.patch, .putOn): return day == 1 ? .putOnPatch : .changePatch(dialDay.patchNumber ?? 1)
        case (.patch, .takeOff): return .takeOffPatch
        case (.ring, .putOn): return .ringIn
        case (.ring, .takeOff): return .ringOut
        }
    }

    private static func state(
        method: RoutineDialMethod,
        cycleDay: Int,
        isTodayTaken: Bool,
        standing: DoseStanding?,
        misses: [Int: Miss],
        now: Date,
        calendar: Calendar
    ) -> State {
        // DoseScheduleEngine keeps the ring's day 29 reinsert loggable; every other day past 28 waits for a new cycle.
        let reinsertDay = cycleLength + 1
        if cycleDay > cycleLength, method == .patch || cycleDay > reinsertDay {
            return .newCycleDue(method == .patch ? .putOnPatch : .newRingIn)
        }
        let todayTask = task(onCycleDay: cycleDay, method: method)
        if let todayTask, isTodayTaken { return .logged(todayTask) }
        // A missed task stays open until the next task day; it wins over anything else that day.
        if let taskDay = CatchUpWindow.taskDay(on: cycleDay, method: method),
           let missed = task(onCycleDay: taskDay, method: method) {
            switch misses[taskDay] {
            case .pending?: return .missed(missed)
            case .caughtUp(onLiveDay: true)?: return .logged(missed)
            case .caughtUp(onLiveDay: false)?, nil: break
            }
        }
        if let todayTask {
            if case .late(let until)? = standing {
                return .late(todayTask, endsTomorrow: !calendar.isDate(until, inSameDayAs: now))
            }
            return .due(todayTask)
        }
        return cycleDay > RoutineDialDay.wearingDays ? .offWeek : .wearing
    }

    private static func milestones(
        method: RoutineDialMethod,
        cycleDay: Int,
        state: State,
        misses: [Int: Miss]
    ) -> [Milestone] {
        let days = taskDays(for: method)
        let focusDay = days.last { $0 <= cycleDay } ?? 1
        return days.map { day in
            let mark: Mark
            if day == focusDay {
                mark = switch state {
                case .due, .newCycleDue, .wearing, .logged: .current
                case .late: .late
                case .missed: .overdue
                case .offWeek: .rest
                }
            } else if day < focusDay {
                mark = misses[day] == .pending ? .overdue : .done
            } else {
                mark = day == freeWeekStart ? .rest : .upcoming
            }
            return Milestone(
                cycleDay: day,
                label: label(forTaskDay: day, method: method),
                mark: mark,
                isFocus: day == focusDay
            )
        }
    }

    private static func label(forTaskDay day: Int, method: RoutineDialMethod) -> Milestone.Label {
        switch (method, task(onCycleDay: day, method: method)) {
        case (.patch, .changePatch(let number)?): .patch(number)
        case (.patch, .takeOffPatch?): .off
        case (.patch, _): day == 1 ? .patch(1) : .newPack
        case (.ring, .ringOut?): .ringOut
        case (.ring, _): day == 1 ? .ringIn : .backIn
        }
    }
}

private extension HomeCountdownProgress.Task {
    var putsOnANewOne: Bool {
        switch self {
        case .putOnPatch, .changePatch, .ringIn, .newRingIn: true
        case .takeOffPatch, .ringOut: false
        }
    }
}

private extension HomeCountdownProgress.State {
    var hasOpenTask: Bool {
        switch self {
        case .due, .late, .missed, .newCycleDue: true
        case .logged, .wearing, .offWeek: false
        }
    }
}
