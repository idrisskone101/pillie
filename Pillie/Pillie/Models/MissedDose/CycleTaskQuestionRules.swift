import Foundation

/// When the cycle card asks about a patch or ring task she never checked in, which task it
/// asks about, and how the day it was due is said. Pure: the Home ticket supplies the input,
/// applies the answer and writes the copy. Nothing here reads the store, the clock or
/// defaults, and nothing is reported anywhere.
enum CycleTaskQuestionRules {
    /// Tasks go quiet once this many in a row have gone unanswered. Older gaps stay dashed
    /// steps on the cycle strip and are never asked about.
    static let unansweredLimit = 2

    /// The cycle day the next patch or ring is due: the day after this cycle's last. Its
    /// question waits with no limit, so a cycle nobody started keeps asking.
    static let newCycleDay = RoutineDialDay.cycleLength + 1

    /// How far back a weekday name still means one day. A seventh day back repeats the live
    /// day's own weekday, so from there the question says the date.
    static let weekdayReach = 6

    struct Input {
        let method: RoutineDialMethod
        /// The live dose day (`ReminderClock.liveDay`), not civil midnight.
        let liveDay: Date
        /// `liveDay`'s cycle day: 1 on the cycle's first day, past `RoutineDialDay.cycleLength`
        /// once the cycle is over.
        let liveCycleDay: Int
        /// The first day Pillie knows this cycle, `PillPack.startedAt`'s day. A task due
        /// before it never asks and never counts toward `unansweredLimit`: she set the cycle
        /// up partway through, or restarted it from Settings, so Pillie never saw that task.
        let knownFrom: Date
        /// What she logged or answered on each task day, keyed by cycle day. A cycle day left
        /// out is unlogged and unanswered.
        let records: [Int: CycleTaskRecord]
        var calendar = Calendar.current
    }

    /// The question to show today, or nil when the card shows no question.
    static func question(_ input: Input) -> CycleTaskQuestion? {
        guard let cycleDay = askingCycleDay(input),
              openRun(endingOn: cycleDay, input: input) <= unansweredLimit else { return nil }
        return question(onCycleDay: cycleDay, input)
    }

    /// One task day's question, with no rule about whether today asks it. A tap on a dashed step
    /// (ENG-321) asks a task the card stopped asking about.
    static func question(onCycleDay cycleDay: Int, _ input: Input) -> CycleTaskQuestion? {
        guard let task = task(onCycleDay: cycleDay, method: input.method),
              let dueDay = input.dueDay(onCycleDay: cycleDay),
              let daysBack = input.daysBack(to: dueDay),
              // The task asks the day after it was due, never on the day itself.
              daysBack >= 1,
              input.isKnown(dueDay),
              input.record(onCycleDay: cycleDay).isOpen else { return nil }
        return CycleTaskQuestion(
            task: task,
            dueDay: dueDay,
            dayWording: daysBack <= weekdayReach ? .weekday : .date,
            followUp: cycleDay == newCycleDay ? .startNew : .lateLog
        )
    }

    /// The one task day whose question is live today: the newest, since the task before it
    /// stopped asking the moment this one came due. Inside the cycle that is the day the late
    /// log still covers (`CatchUpWindow`); past the end it is the new patch or ring, which
    /// waits with no limit.
    private static func askingCycleDay(_ input: Input) -> Int? {
        if input.liveCycleDay > newCycleDay { return newCycleDay }
        return CatchUpWindow.taskDay(on: input.liveCycleDay, method: input.method)
    }

    /// How many task days in a row up to and including `cycleDay` say nothing about what
    /// happened. A logged or answered task, and a task from before Pillie knew this cycle,
    /// both end the run.
    private static func openRun(endingOn cycleDay: Int, input: Input) -> Int {
        let days = taskCycleDays(method: input.method)
        guard let last = days.firstIndex(of: cycleDay) else { return 0 }
        var run = 0
        for day in days[...last].reversed() {
            guard let dueDay = input.dueDay(onCycleDay: day),
                  input.isKnown(dueDay),
                  input.record(onCycleDay: day).isOpen else { break }
            run += 1
        }
        return run
    }

    /// Every cycle day that carries a task, oldest first: 1, 8, 15, 22, 29 for the patch and
    /// 1, 22, 29 for the ring.
    static func taskCycleDays(method: RoutineDialMethod) -> [Int] {
        RoutineDialDay.taskDays(method: method) + [newCycleDay]
    }

    /// The task a cycle day carries, whatever its record says. The rows name a task for a day
    /// whose record is closed, so this is not private.
    static func task(onCycleDay cycleDay: Int, method: RoutineDialMethod) -> CycleTask? {
        guard cycleDay != newCycleDay else { return method == .patch ? .newPatch : .newRing }
        guard (1...RoutineDialDay.cycleLength).contains(cycleDay) else { return nil }
        let day = RoutineDialDay.day(cycleDay, method: method)
        switch (method, day.task) {
        case (.patch, .putOn): return day.patchNumber.map(CycleTask.patchChange(number:))
        case (.patch, .takeOff): return .patchOff
        case (.ring, .putOn): return .ringIn
        case (.ring, .takeOff): return .ringOut
        default: return nil
        }
    }
}

extension CycleTaskQuestionRules.Input {
    func dueDay(onCycleDay cycleDay: Int) -> Date? {
        calendar.date(byAdding: .day, value: cycleDay - liveCycleDay, to: calendar.startOfDay(for: liveDay))
    }

    /// Whole calendar days from `dueDay` to the live day, so a clock that moved an hour for
    /// daylight saving or a flight never counts as a day.
    func daysBack(to dueDay: Date) -> Int? {
        calendar.dateComponents([.day], from: dueDay, to: calendar.startOfDay(for: liveDay)).day
    }

    func isKnown(_ dueDay: Date) -> Bool {
        dueDay >= calendar.startOfDay(for: knownFrom)
    }

    func record(onCycleDay cycleDay: Int) -> CycleTaskRecord {
        records[cycleDay] ?? CycleTaskRecord()
    }
}

/// A patch or ring task the cycle card can ask about: the arguments the Home ticket needs to
/// write the question and the page label (`Patch 3 · due Monday`). No finished copy here.
enum CycleTask: Equatable, Sendable {
    /// A patch goes on, cycle days 1, 8 and 15. `number` is which patch of the cycle, 1...3.
    case patchChange(number: Int)
    /// The patch comes off, cycle day 22.
    case patchOff
    /// The next cycle's first patch, due the day after this cycle's last.
    case newPatch
    /// The ring goes in, cycle day 1.
    case ringIn
    /// The ring comes out, cycle day 22.
    case ringOut
    /// The next cycle's ring, due the day after this cycle's last.
    case newRing
}

/// How the question says the day a task was due.
enum CycleTaskDayWording: Equatable, Sendable {
    /// The weekday's name: the due day is 1 to 6 days back, so the name means one day only.
    case weekday
    /// The date, from the seventh day back, where a weekday name would be ambiguous.
    case date
}

/// What Home offers once she answers "Not".
enum CycleTaskFollowUp: Equatable, Sendable {
    /// The late log button, which the catch-up window still covers (`CatchUpWindow`).
    case lateLog
    /// Start new: the next cycle has not begun, so there is no day to log late. The ring's
    /// day 29 has no window of its own, so this is all it ever offers.
    case startNew
}

/// The question the cycle card asks about one patch or ring task with no check-in.
struct CycleTaskQuestion: Equatable, Sendable {
    let task: CycleTask
    /// The day the task was due.
    let dueDay: Date
    let dayWording: CycleTaskDayWording
    let followUp: CycleTaskFollowUp
}

/// What Pillie knows about one task day.
struct CycleTaskRecord: Equatable, Sendable {
    /// She logged it, on the day or late.
    var isDone = false
    var answer = MissedDoseAnswer.none

    /// Nothing says what happened on this task day, so it can still be asked about.
    var isOpen: Bool { !isDone && answer == .none }
}
