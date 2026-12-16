//
//  CycleTaskQuestionRulesTests.swift
//  PillieTests
//

#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// ENG-317: when the patch and ring questions ask, one test per rule and edge case.
/// Fixed calendars, so nothing here reads the simulator's zone or clock.
struct CycleTaskQuestionRulesTests {
    private static let toronto = calendar("America/Toronto")
    private static let gmt = calendar("GMT")

    private static func calendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    /// Noon on `iso`, floored to the day, in `calendar`.
    private static func day(_ iso: String, in calendar: Calendar) -> Date {
        let parts = iso.split(separator: "-").compactMap { Int($0) }
        precondition(parts.count == 3, "Use YYYY-MM-DD dates in tests.")
        let noon = calendar.date(from: DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: parts[0],
            month: parts[1],
            day: parts[2],
            hour: 12
        ))!
        return calendar.startOfDay(for: noon)
    }

    /// Thursday 1 Oct 2026 is cycle day 1, so cycle day `n` falls on 1 Oct plus `n - 1` days:
    /// day 8 is Thursday 8 Oct, day 15 Thursday 15 Oct, day 22 Thursday 22 Oct, day 29
    /// Thursday 29 Oct.
    private static let cycleStart = "2026-10-01"

    private func input(
        method: RoutineDialMethod,
        liveCycleDay: Int,
        records: [Int: CycleTaskRecord] = [:],
        knownFromCycleDay: Int = 1,
        calendar: Calendar = CycleTaskQuestionRulesTests.toronto
    ) -> CycleTaskQuestionRules.Input {
        let start = Self.day(Self.cycleStart, in: calendar)
        return CycleTaskQuestionRules.Input(
            method: method,
            liveDay: calendar.date(byAdding: .day, value: liveCycleDay - 1, to: start)!,
            liveCycleDay: liveCycleDay,
            knownFrom: calendar.date(byAdding: .day, value: knownFromCycleDay - 1, to: start)!,
            records: records,
            calendar: calendar
        )
    }

    private func dueDay(cycleDay: Int, calendar: Calendar = CycleTaskQuestionRulesTests.toronto) -> Date {
        calendar.date(byAdding: .day, value: cycleDay - 1, to: Self.day(Self.cycleStart, in: calendar))!
    }

    /// Every task day before `cycleDay` logged, so the task in question is the only gap and
    /// the two-unanswered limit is out of the way.
    private func doneBefore(_ cycleDay: Int, method: RoutineDialMethod) -> [Int: CycleTaskRecord] {
        let days = CycleTaskQuestionRules.taskCycleDays(method: method).filter { $0 < cycleDay }
        return Dictionary(uniqueKeysWithValues: days.map { ($0, CycleTaskRecord(isDone: true)) })
    }

    // MARK: - The task days

    @Test func `A patch cycle carries tasks on days 1, 8, 15, 22 and 29`() {
        #expect(CycleTaskQuestionRules.taskCycleDays(method: .patch) == [1, 8, 15, 22, 29])
        #expect(CycleTaskQuestionRules.taskCycleDays(method: .ring) == [1, 22, 29])
    }

    @Test func `A missed patch put-on asks the day after it was due`() {
        // Day 8 is due: nothing asks yet.
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 8)) == nil)

        let question = CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 9))
        #expect(question == CycleTaskQuestion(
            task: .patchChange(number: 2),
            dueDay: dueDay(cycleDay: 8),
            dayWording: .weekday,
            followUp: .lateLog
        ))
    }

    @Test func `Each patch and ring task returns its own kind and number`() {
        /// The question on the day after `cycleDay`, with every earlier task logged.
        func task(_ cycleDay: Int, _ method: RoutineDialMethod) -> CycleTask? {
            CycleTaskQuestionRules.question(input(
                method: method,
                liveCycleDay: cycleDay + 1,
                records: doneBefore(cycleDay, method: method)
            ))?.task
        }
        #expect(task(1, .patch) == .patchChange(number: 1))
        #expect(task(8, .patch) == .patchChange(number: 2))
        #expect(task(15, .patch) == .patchChange(number: 3))
        #expect(task(22, .patch) == .patchOff)
        #expect(task(29, .patch) == .newPatch)
        #expect(task(1, .ring) == .ringIn)
        #expect(task(22, .ring) == .ringOut)
        #expect(task(29, .ring) == .newRing)
    }

    // MARK: - A late log before the question

    @Test func `A task logged late before the question appears asks nothing`() {
        let records = [8: CycleTaskRecord(isDone: true)]
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 9, records: records)) == nil)
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 14, records: records)) == nil)
    }

    @Test func `An answered task never asks again`() {
        for answer in [MissedDoseAnswer.saidTaken, .saidMissed] {
            let records = [8: CycleTaskRecord(answer: answer)]
            #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 9, records: records)) == nil)
        }
    }

    // MARK: - Only the newest, and how long it lasts

    @Test func `Two missed put-ons ask only about the newer one`() {
        // Day 1 went on, then days 8 and 15 were both missed.
        let records = doneBefore(8, method: .patch)
        // Days 9 to 14: day 8 asks, because day 15 is not due yet.
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 14, records: records))?.dueDay
            == dueDay(cycleDay: 8))
        // From day 16, day 15 asks and day 8 is a dashed step only.
        let question = CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 16, records: records))
        #expect(question?.task == .patchChange(number: 3))
        #expect(question?.dueDay == dueDay(cycleDay: 15))
    }

    @Test func `A question lasts until the next task is due, then stops`() {
        // Day 1's put-on asks from day 2 to day 7; day 8 is its own task day.
        for liveCycleDay in 2...7 {
            #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: liveCycleDay))?.dueDay
                == dueDay(cycleDay: 1))
        }
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 8))?.dueDay == nil)
    }

    @Test func `The day the next cycle is due asks nothing until the day after`() {
        let patch = doneBefore(29, method: .patch)
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 29, records: patch)) == nil)
        #expect(CycleTaskQuestionRules.question(
            input(method: .ring, liveCycleDay: 29, records: doneBefore(29, method: .ring))
        ) == nil)
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 30, records: patch))?.dueDay
            == dueDay(cycleDay: 29))
    }

    // MARK: - Stops after two unanswered tasks

    @Test func `A third unanswered patch task in a row asks nothing`() {
        // Days 1 and 8 unanswered, day 15 unanswered too: three in a row.
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 16)) == nil)
        // Day 1 answered: days 8 and 15 are a run of two, so day 15 still asks.
        let answeredFirst = [1: CycleTaskRecord(answer: .saidMissed)]
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 16, records: answeredFirst))?.task
            == .patchChange(number: 3))
        // Day 1 logged late instead: the run ends there just the same.
        let loggedFirst = [1: CycleTaskRecord(isDone: true)]
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 16, records: loggedFirst))?.task
            == .patchChange(number: 3))
    }

    @Test func `A new ring asks while the ring-out before it is the only other gap`() {
        // Ring day 1 logged, day 22 and day 29 unanswered: a run of two, so day 29 asks.
        let records = [1: CycleTaskRecord(isDone: true)]
        #expect(CycleTaskQuestionRules.question(input(method: .ring, liveCycleDay: 30, records: records))?.task
            == .newRing)
        // Nothing logged at all since day 1: three in a row, so the card goes quiet.
        #expect(CycleTaskQuestionRules.question(input(method: .ring, liveCycleDay: 30)) == nil)
    }

    // MARK: - The new ring and the new patch

    @Test func `The new patch and new ring questions offer Start new, never a late log`() {
        #expect(CycleTaskQuestionRules.question(
            input(method: .patch, liveCycleDay: 30, records: doneBefore(29, method: .patch))
        )?.followUp == .startNew)
        #expect(CycleTaskQuestionRules.question(
            input(method: .ring, liveCycleDay: 30, records: [1: CycleTaskRecord(isDone: true)])
        )?.followUp == .startNew)
        // Every task inside the cycle keeps the late log button.
        #expect(CycleTaskQuestionRules.question(
            input(method: .patch, liveCycleDay: 23, records: doneBefore(22, method: .patch))
        )?.followUp == .lateLog)
        #expect(CycleTaskQuestionRules.question(
            input(method: .ring, liveCycleDay: 23, records: doneBefore(22, method: .ring))
        )?.followUp == .lateLog)
    }

    @Test func `A ring left in past day 22 keeps asking for the new ring with no limit`() {
        let records = [1: CycleTaskRecord(isDone: true)]
        // Three weeks past the day the new ring was due, and on to seven.
        for liveCycleDay in [30, 36, 43, 50, 78] {
            let question = CycleTaskQuestionRules.question(
                input(method: .ring, liveCycleDay: liveCycleDay, records: records)
            )
            #expect(question?.task == .newRing)
            #expect(question?.dueDay == dueDay(cycleDay: 29))
            #expect(question?.followUp == .startNew)
        }
        // The nudges ENG-310 plans from day 30 are untouched: this function plans nothing.
        let nudge = ReminderSchedulePlanner.NewPackNudge(isEnabled: true, cadence: .dailyForAWeek)
        #expect((0..<7).allSatisfy { nudge.fires(daysPastPackEnd: $0) })
    }

    @Test func `An in-cycle question stops at the cycle's end while the new task waits`() {
        // Day 22's ring-out asks to day 28; day 29 and 30 belong to the new ring.
        #expect(CycleTaskQuestionRules.question(input(method: .ring, liveCycleDay: 28))?.task == .ringOut)
        #expect(CycleTaskQuestionRules.question(input(method: .ring, liveCycleDay: 29)) == nil)
    }

    // MARK: - A cycle restarted from Settings

    @Test func `A task due before Pillie knew this cycle never asks`() {
        // She restarted the cycle from Settings on cycle day 10, so days 1 and 8 fall before
        // the cycle Pillie knows: neither asks, and neither counts toward the limit.
        #expect(CycleTaskQuestionRules.question(
            input(method: .patch, liveCycleDay: 11, knownFromCycleDay: 10)
        ) == nil)
        #expect(CycleTaskQuestionRules.question(
            input(method: .patch, liveCycleDay: 14, knownFromCycleDay: 10)
        ) == nil)
        // Day 15 is hers, and days 1 and 8 did not spend the run on her behalf.
        let question = CycleTaskQuestionRules.question(
            input(method: .patch, liveCycleDay: 16, knownFromCycleDay: 10)
        )
        #expect(question?.task == .patchChange(number: 3))
        #expect(question?.dueDay == dueDay(cycleDay: 15))
    }

    @Test func `An answer left on the restarted cycle's own day still silences it`() {
        let records = [15: CycleTaskRecord(answer: .saidMissed)]
        #expect(CycleTaskQuestionRules.question(
            input(method: .patch, liveCycleDay: 16, records: records, knownFromCycleDay: 10)
        ) == nil)
    }

    // MARK: - Day wording

    @Test func `The day is a weekday up to six days back and the date from the seventh`() {
        let records = [1: CycleTaskRecord(isDone: true), 22: CycleTaskRecord(isDone: true)]
        for daysBack in 1...6 {
            #expect(CycleTaskQuestionRules.question(
                input(method: .ring, liveCycleDay: 29 + daysBack, records: records)
            )?.dayWording == .weekday)
        }
        for daysBack in [7, 8, 30] {
            #expect(CycleTaskQuestionRules.question(
                input(method: .ring, liveCycleDay: 29 + daysBack, records: records)
            )?.dayWording == .date)
        }
    }

    // MARK: - Daylight saving and time zones

    /// Toronto clocks fall back on 1 Nov 2026. The put-on on day 29 (Thursday 29 Oct) is six
    /// days back on 4 Nov, so the weekday name still holds across the change.
    @Test func `A due day across the end of daylight saving keeps its day count`() {
        let records = [1: CycleTaskRecord(isDone: true), 22: CycleTaskRecord(isDone: true)]
        let onSix = CycleTaskQuestionRules.question(input(method: .ring, liveCycleDay: 35, records: records))
        #expect(onSix?.dueDay == dueDay(cycleDay: 29))
        #expect(onSix?.dayWording == .weekday)
        // 5 Nov is seven days back: the same weekday name as today, so the date instead.
        #expect(CycleTaskQuestionRules.question(
            input(method: .ring, liveCycleDay: 36, records: records)
        )?.dayWording == .date)
    }

    /// The same cycle read in GMT, which has no 1 Nov change: the question is identical, and
    /// each due day is its own zone's midnight.
    @Test func `The same cycle read in GMT asks the same question`() {
        let records = [1: CycleTaskRecord(isDone: true), 22: CycleTaskRecord(isDone: true)]
        let question = CycleTaskQuestionRules.question(
            input(method: .ring, liveCycleDay: 35, records: records, calendar: Self.gmt)
        )
        #expect(question?.task == .newRing)
        #expect(question?.dueDay == dueDay(cycleDay: 29, calendar: Self.gmt))
        #expect(question?.dayWording == .weekday)
        #expect(question?.dueDay != dueDay(cycleDay: 29))
    }

    /// She flies Toronto to Auckland between the due day and the question. The live day and
    /// the cycle day come in from the store, so the question reads the same task and the
    /// same number of days back; only the due day's midnight moves with her.
    @Test func `A flight between the due day and the question keeps the same task`() {
        let auckland = Self.calendar("Pacific/Auckland")
        let home = CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 11))
        let away = CycleTaskQuestionRules.question(
            input(method: .patch, liveCycleDay: 11, calendar: auckland)
        )
        #expect(home?.task == .patchChange(number: 2))
        #expect(away?.task == home?.task)
        #expect(away?.dayWording == .weekday)
        #expect(away?.dueDay == dueDay(cycleDay: 8, calendar: auckland))
        #expect(away?.dueDay != home?.dueDay)
    }

    // MARK: - Methods with no cycle tasks

    @Test func `A cycle day of one asks nothing, because nothing came before it`() {
        #expect(CycleTaskQuestionRules.question(input(method: .patch, liveCycleDay: 1)) == nil)
        #expect(CycleTaskQuestionRules.question(input(method: .ring, liveCycleDay: 1)) == nil)
    }
}

/// ENG-317: what "Yes, on Monday" writes. The decision is a pure function; applying the
/// answer is the one store call the Home ticket makes.
@MainActor
@Suite(.serialized)
struct CycleTaskAnswerTests {
    /// SwiftData resets models once a container deallocates; fixtures outlive the test.
    private static var retained: [Any] = []

    private func inZone(_ identifier: String, _ body: () throws -> Void) rethrows {
        let original = NSTimeZone.default
        NSTimeZone.default = TimeZone(identifier: identifier)!
        defer {
            NSTimeZone.default = original
            InMemoryStoreFactory.resetClockAndDefaults()
        }
        try body()
    }

    private func day(_ iso: String) -> Date {
        Calendar.current.startOfDay(for: InMemoryStoreFactory.localDate(iso, hour: 12))
    }

    private func fixture(method: ContraceptiveMethod, start: String, now: String) throws -> InMemoryStoreFixture {
        let made = try InMemoryStoreFactory.makeStore(
            now: InMemoryStoreFactory.localDate(now, hour: 12),
            method: method,
            startDate: day(start)
        )
        made.store.reminderHour = 8
        Self.retained.append(made)
        return made
    }

    @Test func `Yes on a missed patch put-on marks its own day and clears the lapsed wear`() throws {
        try inZone("America/Toronto") {
            // Cycle day 1 is 1 Oct, so day 8 is 8 Oct and today is day 10.
            let store = try fixture(method: .patch, start: "2026-10-01", now: "2026-10-10").store
            #expect(store.statusForDate(day("2026-10-08")) == .missed)
            #expect(store.scheduleSnapshot(for: day("2026-10-09"))?.isLapsedWear == true)

            #expect(store.confirmCycleTaskDone(on: day("2026-10-08")))

            #expect(store.statusForDate(day("2026-10-08")) == .taken)
            #expect(store.missedDoseAnswer(on: day("2026-10-08")) == .saidTaken)
            #expect(store.checkIn(on: day("2026-10-08")) == nil)
            #expect(store.scheduleSnapshot(for: day("2026-10-09"))?.isLapsedWear == false)
            #expect(store.scheduleSnapshot(for: day("2026-10-09"))?.isWornDay == true)
        }
    }

    @Test func `Yes on a new patch starts the next cycle on the day it was due`() throws {
        try inZone("America/Toronto") {
            // Day 29 is 29 Oct; she answers on day 31.
            let made = try fixture(method: .patch, start: "2026-10-01", now: "2026-10-31")
            let store = made.store

            #expect(store.confirmCycleTaskDone(on: day("2026-10-29")))

            let pack = try #require(store.activePack)
            #expect(pack.packNumber == 2)
            #expect(pack.startDate == day("2026-10-29"))
            // She did it on the day it was due, so the cycle did not start late.
            #expect(pack.dueDay == pack.startDate)
            #expect(store.statusForDate(day("2026-10-29")) == .taken)
            #expect(store.missedDoseAnswer(on: day("2026-10-29")) == .saidTaken)
        }
    }

    @Test func `Yes on a new ring starts the next cycle without a second pack`() throws {
        try inZone("America/Toronto") {
            let made = try fixture(method: .ring, start: "2026-10-01", now: "2026-10-31")
            let store = made.store

            #expect(store.confirmCycleTaskDone(on: day("2026-10-29")))

            let pack = try #require(store.activePack)
            #expect(pack.packNumber == 2)
            #expect(pack.startDate == day("2026-10-29"))
            #expect(store.statusForDate(day("2026-10-29")) == .taken)
        }
    }

    @Test func `Yes is refused for a day still ahead`() throws {
        try inZone("America/Toronto") {
            let store = try fixture(method: .patch, start: "2026-10-01", now: "2026-10-10").store

            #expect(!store.confirmCycleTaskDone(on: day("2026-10-15")))

            #expect(store.statusForDate(day("2026-10-15")) == .upcoming)
            #expect(store.activePack?.packNumber == 1)
        }
    }
}
#endif
