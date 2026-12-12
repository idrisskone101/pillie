//
//  CycleTaskNoticeTests.swift
//  PillieTests
//

#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// ENG-321: what the cycle card's one slot holds, which dashed steps a tap asks again, and the
/// words board 5 puts on each. Fixed calendars, so nothing here reads the simulator's zone or
/// clock.
struct CycleTaskNoticeTests {
    /// Another ticket ships the `missed_dose.cycle.*` catalog. Until it lands every one of its
    /// keys renders as itself, so the tests that read the words wait for it.
    static let hasCycleCopy = PillieLocalization.string(
        "missed_dose.cycle.yes.weekday",
        locale: Locale(identifier: "en_US")
    ) != "missed_dose.cycle.yes.weekday"

    private static let english = Locale(identifier: "en_US")
    private static let toronto: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "America/Toronto")!
        return calendar
    }()

    /// Thursday 1 Oct 2026 is cycle day 1, so cycle day 5 is Monday 5 Oct.
    private static let cycleStart = "2026-10-01"

    private func day(_ cycleDay: Int) -> Date {
        let calendar = Self.toronto
        let parts = Self.cycleStart.split(separator: "-").compactMap { Int($0) }
        let noon = calendar.date(from: DateComponents(
            calendar: calendar,
            timeZone: calendar.timeZone,
            year: parts[0],
            month: parts[1],
            day: parts[2],
            hour: 12
        ))!
        return calendar.date(byAdding: .day, value: cycleDay - 1, to: calendar.startOfDay(for: noon))!
    }

    private func instant(_ cycleDay: Int, hour: Int) -> Date {
        Self.toronto.date(byAdding: .hour, value: hour, to: day(cycleDay))!
    }

    /// Monday 5 Oct, the day every copy assertion names.
    private var monday: Date { day(5) }

    private func notice(
        method: RoutineDialMethod,
        liveCycleDay: Int,
        days: [Int: CycleTaskDay] = [:],
        askedCycleDay: Int? = nil,
        nowCycleDay: Int? = nil,
        knownFromCycleDay: Int = 1
    ) -> CycleTaskNotice {
        CycleTaskNotice(
            method: method,
            liveCycleDay: liveCycleDay,
            knownFrom: day(knownFromCycleDay),
            days: days,
            askedCycleDay: askedCycleDay,
            moment: LiveMoment(
                today: day(liveCycleDay),
                now: instant(nowCycleDay ?? liveCycleDay, hour: 11),
                calendar: Self.toronto
            )
        )
    }

    /// Patch days 1 and 8 settled today, day 15 still a gap: one candidate for each of the
    /// four things the slot can hold.
    private func everyCandidate(liveCycleDay: Int = 16) -> [Int: CycleTaskDay] {
        [
            1: CycleTaskDay(reading: .missed, caughtUpAt: instant(liveCycleDay, hour: 9)),
            8: CycleTaskDay(reading: .missed, answer: .saidMissed, answeredAt: instant(liveCycleDay, hour: 10)),
            15: CycleTaskDay(reading: .missed)
        ]
    }

    private func question(_ task: CycleTask, _ wording: CycleTaskDayWording = .weekday) -> CycleTaskQuestion {
        CycleTaskQuestion(task: task, dueDay: monday, dayWording: wording, followUp: .lateLog)
    }

    // MARK: - What the slot holds

    @Test func `A tap beats the late row, which beats the answer, which beats the live question`() {
        let days = everyCandidate()

        #expect(notice(method: .patch, liveCycleDay: 16, days: days, askedCycleDay: 15).shown
            == .question(CycleTaskQuestion(
                task: .patchChange(number: 3),
                dueDay: day(15),
                dayWording: .weekday,
                followUp: .lateLog
            )))

        #expect(notice(method: .patch, liveCycleDay: 16, days: days).shown
            == .late(task: .patchChange(number: 1), days: 15, dueDay: day(1)))

        var noLateLog = days
        noLateLog[1] = CycleTaskDay(reading: .missed, answer: .saidTaken)
        #expect(notice(method: .patch, liveCycleDay: 16, days: noLateLog).shown
            == .answered(task: .patchChange(number: 2), dueDay: day(8)))

        var noAnswerToday = noLateLog
        noAnswerToday[8] = CycleTaskDay(reading: .missed, answer: .saidMissed)
        #expect(notice(method: .patch, liveCycleDay: 16, days: noAnswerToday).shown
            == .question(CycleTaskQuestion(
                task: .patchChange(number: 3),
                dueDay: day(15),
                dayWording: .weekday,
                followUp: .lateLog
            )))

        var allSettled = noAnswerToday
        allSettled[15] = CycleTaskDay(reading: .taken)
        #expect(notice(method: .patch, liveCycleDay: 16, days: allSettled).shown == .nothing)
        #expect(CycleTaskNotice.silent.shown == .nothing)
        #expect(CycleTaskNotice.silent.askableCycleDays.isEmpty)
    }

    @Test func `The late and answered rows are gone the next day`() {
        let days = everyCandidate()
        // Day 17's slot: the late log and the answer both fell before its midnight.
        let next = notice(method: .patch, liveCycleDay: 17, days: days, nowCycleDay: 17)
        #expect(next.shown == .question(CycleTaskQuestion(
            task: .patchChange(number: 3),
            dueDay: day(15),
            dayWording: .weekday,
            followUp: .lateLog
        )))
        // An answer from an earlier session shows no row, whatever the clock reads.
        var answeredOnly = days
        answeredOnly[1] = CycleTaskDay(reading: .taken)
        answeredOnly[15] = CycleTaskDay(reading: .taken)
        #expect(notice(method: .patch, liveCycleDay: 17, days: answeredOnly, nowCycleDay: 17).shown == .nothing)
    }

    @Test func `A new patch logged late shows no row, because day 29 has no catch-up window`() {
        let days = [29: CycleTaskDay(reading: .missed, caughtUpAt: instant(30, hour: 9))]
        #expect(notice(method: .patch, liveCycleDay: 30, days: days).shown == .nothing)
        #expect(CycleTask.newPatch.lateText(days: 1, locale: Self.english) == nil)
    }

    @Test func `A new cycle question takes the card's action away, an in-cycle one does not`() {
        let settled = Dictionary(uniqueKeysWithValues: [1, 8, 15, 22].map {
            ($0, CycleTaskDay(reading: .taken))
        })
        let newPatch = notice(method: .patch, liveCycleDay: 30, days: settled)
        #expect(newPatch.shown == .question(CycleTaskQuestion(
            task: .newPatch,
            dueDay: day(29),
            dayWording: .weekday,
            followUp: .startNew
        )))
        #expect(newPatch.hidesCardAction)

        var missedTakeOff = settled
        missedTakeOff[22] = CycleTaskDay(reading: .missed)
        let inCycle = notice(method: .patch, liveCycleDay: 23, days: missedTakeOff)
        #expect(inCycle.shown == .question(CycleTaskQuestion(
            task: .patchOff,
            dueDay: day(22),
            dayWording: .weekday,
            followUp: .lateLog
        )))
        #expect(!inCycle.hidesCardAction)
        #expect(!CycleTaskNotice.silent.hidesCardAction)
    }

    @Test func `A ring out logged late today reads its own row`() {
        let days = [
            1: CycleTaskDay(reading: .taken),
            22: CycleTaskDay(reading: .missed, caughtUpAt: instant(25, hour: 9))
        ]
        #expect(notice(method: .ring, liveCycleDay: 25, days: days).shown
            == .late(task: .ringOut, days: 3, dueDay: day(22)))
    }

    // MARK: - The dashed steps a tap asks again

    @Test func `Askable days skip the day on show and the day she already answered`() {
        let days = everyCandidate()
        // The late row is on show. Day 1 was logged late, so its step is not dashed; day 8 is
        // dashed but answered, so a tap would ask nothing; day 15 is the one left.
        #expect(notice(method: .patch, liveCycleDay: 16, days: days).askableCycleDays == [15])
        // The tap put day 15 on show, so no step is askable while it is up.
        #expect(notice(method: .patch, liveCycleDay: 16, days: days, askedCycleDay: 15)
            .askableCycleDays.isEmpty)
    }

    @Test func `A step stays askable after the rules have stopped asking`() {
        // Four patch tasks in a row with no check-in: past two, the card asks nothing itself.
        let days = Dictionary(uniqueKeysWithValues: [1, 8, 15, 22].map {
            ($0, CycleTaskDay(reading: .missed))
        })
        let quiet = notice(method: .patch, liveCycleDay: 23, days: days)
        #expect(quiet.shown == .nothing)
        #expect(quiet.askableCycleDays == [1, 8, 15, 22])

        // A tap on the oldest asks it, and names the date because it is 22 days back.
        let asked = notice(method: .patch, liveCycleDay: 23, days: days, askedCycleDay: 1)
        #expect(asked.shown == .question(CycleTaskQuestion(
            task: .patchChange(number: 1),
            dueDay: day(1),
            dayWording: .date,
            followUp: .lateLog
        )))
        #expect(asked.askableCycleDays == [8, 15, 22])
    }

    // MARK: - What the store's day readings mean

    @Test func `A day is dashed while it is missed and never logged late`() {
        #expect(CycleTaskDay(reading: .init(.missed)).isDashed)
        #expect(!CycleTaskDay(reading: .init(.missed)).isDone)
        #expect(CycleTaskDay(reading: .init(.missed)).record.isOpen)

        let caughtUp = CycleTaskDay(reading: .init(.missed), caughtUpAt: monday)
        #expect(!caughtUp.isDashed)
        #expect(caughtUp.isDone)
        #expect(!caughtUp.record.isOpen)

        #expect(!CycleTaskDay(reading: .init(.taken)).isDashed)
        #expect(!CycleTaskDay(reading: .init(.taken)).record.isOpen)
        #expect(CycleTaskDay(reading: .init(.upcoming)).record.isOpen)
        #expect(!CycleTaskDay(reading: .init(.missed), answer: .saidMissed).record.isOpen)
        #expect(CycleTaskDay(reading: .init(nil)).record.isOpen)
    }

    // MARK: - The day phrase

    @Test func `The day is its weekday up to six days back and its date from the seventh`() {
        #expect(CycleTaskDayWording(dueDay: monday, now: day(11), calendar: Self.toronto) == .weekday)
        #expect(CycleTaskDayWording(dueDay: monday, now: day(12), calendar: Self.toronto) == .date)
        #expect(CycleTaskDayWording(dueDay: monday, now: monday, calendar: Self.toronto) == .weekday)

        #expect(CycleTaskDayWording.weekday.dayText(monday, calendar: Self.toronto, locale: Self.english)
            == "Monday")
        #expect(CycleTaskDayWording.date.dayText(monday, calendar: Self.toronto, locale: Self.english)
            == "Oct 5")

        // The card's own copy opens with the day in nine locales, so its weekday is the
        // standalone name, capitalized. Italian writes a weekday lowercase mid-sentence.
        let italian = Locale(identifier: "it_IT")
        #expect(CycleTaskDayWording.weekday.dayText(monday, calendar: Self.toronto, locale: italian)
            == "lunedì")
        #expect(CycleTaskDayWording.weekday.cycleDayText(monday, calendar: Self.toronto, locale: italian)
            == "Lunedì")
        #expect(CycleTaskDayWording.weekday.cycleDayText(monday, calendar: Self.toronto, locale: Self.english)
            == "Monday")
        #expect(CycleTaskDayWording.date.cycleDayText(monday, calendar: Self.toronto, locale: Self.english)
            == "Oct 5")
        // The page says a day the same way, through the same decider.
        #expect(MissedDosePageLabel.dayText(monday, now: day(11), calendar: Self.toronto, locale: Self.english)
            == "Monday")
        #expect(MissedDosePageLabel.dayText(monday, now: day(12), calendar: Self.toronto, locale: Self.english)
            == "Oct 5")
    }

    // MARK: - The page each task opens

    @Test func `Each task opens the page on its own label`() {
        #expect(question(.patchChange(number: 3)).pageLabel == .patch(number: 3, due: monday))
        #expect(question(.patchOff).pageLabel == .patchOff(due: monday))
        #expect(question(.newPatch).pageLabel == .newPatch(due: monday))
        #expect(question(.ringOut).pageLabel == .ringOut(due: monday))
        // A ring cycle's day 1 is a new ring from her view, so both put-ins read the same.
        #expect(question(.ringIn).pageLabel == .newRing(due: monday))
        #expect(question(.newRing).pageLabel == .newRing(due: monday))

        #expect(RoutineDialMethod.patch.missedDosePageLabel == .yourPatch)
        #expect(RoutineDialMethod.ring.missedDosePageLabel == .yourRing)
    }

    // MARK: - Board 5's words

    @Test(.enabled(if: hasCycleCopy)) func `Every task asks its own question`() {
        func asked(_ task: CycleTask) -> String {
            question(task).text(calendar: Self.toronto, locale: Self.english)
        }
        #expect(asked(.patchChange(number: 2)) == "Did you change your patch on Monday?")
        #expect(asked(.patchOff) == "Did you take your patch off on Monday?")
        #expect(asked(.newPatch) == "Did you start your new patch on Monday?")
        #expect(asked(.ringOut) == "Did you take your ring out on Monday?")
        #expect(asked(.ringIn) == "Did you put your new ring in on Monday?")
        #expect(asked(.newRing) == "Did you put your new ring in on Monday?")
        #expect(question(.patchChange(number: 2), .date).text(calendar: Self.toronto, locale: Self.english)
            == "Did you change your patch on Oct 5?")
    }

    @Test(.enabled(if: hasCycleCopy)) func `The two answers name the weekday, then the date`() {
        let weekday = question(.patchOff)
        #expect(weekday.yes(calendar: Self.toronto, locale: Self.english) == "Yes, on Monday")
        #expect(weekday.no(calendar: Self.toronto, locale: Self.english) == "Not on Monday")

        let date = question(.patchOff, .date)
        #expect(date.yes(calendar: Self.toronto, locale: Self.english) == "Yes, on Oct 5")
        #expect(date.no(calendar: Self.toronto, locale: Self.english) == "Not on Oct 5")
    }

    @Test(.enabled(if: hasCycleCopy)) func `Every task says what was due, and when it was late`() {
        let sixDaysOn = day(11)
        func due(_ task: CycleTask, now: Date? = nil) -> String {
            task.dueText(dueDay: monday, now: now ?? sixDaysOn, calendar: Self.toronto, locale: Self.english)
        }
        #expect(due(.patchChange(number: 3)) == "Patch 3 was due Monday")
        #expect(due(.patchOff) == "Your patch was due off Monday")
        #expect(due(.newPatch) == "Your new patch was due Monday")
        #expect(due(.ringOut) == "Your ring was due out Monday")
        #expect(due(.ringIn) == "Your new ring was due Monday")
        #expect(due(.newRing) == "Your new ring was due Monday")
        // From the seventh day back the row names the date too.
        #expect(due(.patchChange(number: 3), now: day(12)) == "Patch 3 was due Oct 5")

        #expect(CycleTask.patchChange(number: 3).lateText(days: 1, locale: Self.english) == "Changed 1 day late")
        #expect(CycleTask.patchChange(number: 3).lateText(days: 2, locale: Self.english) == "Changed 2 days late")
        #expect(CycleTask.patchOff.lateText(days: 1, locale: Self.english) == "Patch off 1 day late")
        #expect(CycleTask.ringOut.lateText(days: 3, locale: Self.english) == "Ring out 3 days late")
        #expect(CycleTask.ringIn.lateText(days: 1, locale: Self.english) == "Ring in 1 day late")
        #expect(CycleTask.newRing.lateText(days: 1, locale: Self.english) == "Ring in 1 day late")
    }

    @Test(.enabled(if: hasCycleCopy)) func `The Cycle options row names the method`() {
        #expect(PillieLocalization.string(RoutineDialMethod.patch.cameOffMenuKey, locale: Self.english)
            == "Patch came off?")
        #expect(PillieLocalization.string(RoutineDialMethod.ring.cameOffMenuKey, locale: Self.english)
            == "Ring came out?")
    }
}
#endif
