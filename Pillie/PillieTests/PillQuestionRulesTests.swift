//
//  PillQuestionRulesTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

/// ENG-316: when the pill question asks, which pills it covers and how its day is named.
/// Plain values and fixed clocks in Toronto and GMT: no store, no `PillieClock`, no simulator.
@Suite
struct PillQuestionRulesTests {
    /// A fixed calendar and reminder time. Every date comes from it, so a daylight-saving day
    /// keeps its wall clock and a zone the phone left keeps its own.
    private struct Fixture {
        static let packA = UUID()
        static let packB = UUID()

        let calendar: Calendar
        let clock: ReminderClock

        init(zone: String, reminderHour: Int = 8, change: ReminderTimeChange? = nil) {
            var calendar = Calendar(identifier: .gregorian)
            calendar.timeZone = TimeZone(identifier: zone)!
            self.calendar = calendar
            self.clock = ReminderClock(
                current: ReminderTimeChange.Time(hour: reminderHour, minute: 0),
                change: change,
                calendar: calendar
            )
        }

        func day(_ iso: String) -> Date {
            let parts = iso.split(separator: "-").compactMap { Int($0) }
            return calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))!
        }

        /// The wall-clock moment on `iso`, built the way `DoseWindow` builds a reminder.
        func at(_ iso: String, _ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day(iso))!
        }

        func pill(
            _ iso: String,
            _ number: Int,
            _ standing: PillQuestionDay.Standing = .open,
            pack: UUID = Fixture.packA
        ) -> PillQuestionDay {
            PillQuestionDay(day: day(iso), packID: pack, pill: number, standing: standing)
        }

        /// A break day with no pill to count.
        func breakDay(_ iso: String) -> PillQuestionDay {
            PillQuestionDay(day: day(iso), packID: Fixture.packA, pill: nil, standing: .silent)
        }

        func question(
            _ log: [PillQuestionDay],
            at now: Date,
            lateStart: PillQuestionLateStart? = nil
        ) -> PillQuestion {
            PillQuestionRules.question(log: log, lateStart: lateStart, now: now, clock: clock)
        }

        func run(_ pills: ClosedRange<Int>, _ iso: String, _ wording: PillQuestionDayWording) -> PillQuestion {
            .pills(PillQuestionRun(pills: pills, day: day(iso), wording: wording))
        }
    }

    // MARK: - Shaping

    @Test func aQuestionAppearsWhenTheWindowClosesAndNotBefore() {
        let fixture = Fixture(zone: "America/Toronto")
        let log = [fixture.pill("2026-10-20", 20)]

        #expect(fixture.question(log, at: fixture.at("2026-10-21", 7, 59)) == .none)
        #expect(fixture.question(log, at: fixture.at("2026-10-21", 8)) == fixture.run(20...20, "2026-10-20", .yesterday))
    }

    @Test func onePillTwoPillsAndThreePillsEachShapeTheirOwnRange() {
        let fixture = Fixture(zone: "GMT")
        let now = fixture.at("2026-12-05", 12)

        #expect(fixture.question([
            fixture.pill("2026-12-02", 2, .checkedIn),
            fixture.pill("2026-12-03", 3),
        ], at: now) == fixture.run(3...3, "2026-12-03", .weekday))

        #expect(fixture.question([
            fixture.pill("2026-12-01", 1, .checkedIn),
            fixture.pill("2026-12-02", 2),
            fixture.pill("2026-12-03", 3),
        ], at: now) == fixture.run(2...3, "2026-12-03", .weekday))

        #expect(fixture.question([
            fixture.pill("2026-12-01", 1),
            fixture.pill("2026-12-02", 2),
            fixture.pill("2026-12-03", 3),
        ], at: now) == fixture.run(1...3, "2026-12-03", .weekday))
    }

    @Test func theDayIsYesterdayThenAWeekdayUpToSixDaysBackThenTheDate() {
        let fixture = Fixture(zone: "GMT")
        let log = [fixture.pill("2026-12-01", 10)]

        #expect(fixture.question(log, at: fixture.at("2026-12-02", 12)) == fixture.run(10...10, "2026-12-01", .yesterday))
        #expect(fixture.question(log, at: fixture.at("2026-12-03", 12)) == fixture.run(10...10, "2026-12-01", .weekday))
        #expect(fixture.question(log, at: fixture.at("2026-12-07", 12)) == fixture.run(10...10, "2026-12-01", .weekday))
        #expect(fixture.question(log, at: fixture.at("2026-12-08", 12)) == fixture.run(10...10, "2026-12-01", .date))
    }

    // MARK: - Never asks

    @Test func aSugarPillABreakDayAndADayWrittenBySetupAreNeverAsked() {
        let fixture = Fixture(zone: "America/Toronto")

        let log = [
            fixture.pill("2026-10-22", 22, .silent),
            fixture.breakDay("2026-10-23"),
            fixture.pill("2026-10-24", 24, .silent),
        ]

        #expect(fixture.question(log, at: fixture.at("2026-10-27", 12)) == .none)
    }

    @Test func aDayTheRulesSkipSplitsTheRunInsteadOfJoiningIt() {
        let fixture = Fixture(zone: "America/Toronto")

        let log = [
            fixture.pill("2026-10-14", 14),
            // A cycle-day edit wrote day 15, so the rules never ask about it.
            fixture.pill("2026-10-15", 15, .silent),
            fixture.pill("2026-10-16", 16),
        ]

        #expect(fixture.question(log, at: fixture.at("2026-10-20", 12)) == fixture.run(16...16, "2026-10-16", .weekday))
    }

    @Test func aGapIntoTheBreakWeekAsksOnlyAboutTheActivePills() {
        let fixture = Fixture(zone: "America/Toronto")

        let log = [
            fixture.pill("2026-10-18", 18, .checkedIn),
            fixture.pill("2026-10-19", 19),
            fixture.pill("2026-10-20", 20),
            fixture.pill("2026-10-21", 21),
            fixture.pill("2026-10-22", 22, .silent),
            fixture.pill("2026-10-23", 23, .silent),
            fixture.pill("2026-10-24", 24, .silent),
        ]

        #expect(fixture.question(log, at: fixture.at("2026-10-25", 12)) == fixture.run(19...21, "2026-10-21", .weekday))
    }

    @Test func aTwentyFourFourPackAsksOnlyAboutItsActivePills() {
        let fixture = Fixture(zone: "America/Toronto")

        let log = [
            fixture.pill("2026-10-22", 22, .checkedIn),
            fixture.pill("2026-10-23", 23),
            fixture.pill("2026-10-24", 24),
            fixture.pill("2026-10-25", 25, .silent),
            fixture.pill("2026-10-26", 26, .silent),
            fixture.pill("2026-10-27", 27, .silent),
        ]

        #expect(fixture.question(log, at: fixture.at("2026-10-27", 12)) == fixture.run(23...24, "2026-10-24", .weekday))
    }

    @Test func aMiniPillPackWithNoBreakRunsToTheEndOfThePack() {
        let fixture = Fixture(zone: "America/Toronto")

        let log = [
            fixture.pill("2026-10-26", 26, .checkedIn),
            fixture.pill("2026-10-27", 27),
            fixture.pill("2026-10-28", 28),
        ]

        #expect(fixture.question(log, at: fixture.at("2026-10-30", 12)) == fixture.run(27...28, "2026-10-28", .weekday))
    }

    // MARK: - Runs

    @Test func aGapAcrossAPackChangeIsTwoQuestionsNewestFirst() {
        let fixture = Fixture(zone: "America/Toronto")
        let now = fixture.at("2026-10-25", 12)
        let before = [
            fixture.pill("2026-10-19", 19, .checkedIn),
            fixture.pill("2026-10-20", 20),
            fixture.pill("2026-10-21", 21),
        ]

        let newest = before + [
            fixture.pill("2026-10-22", 1, pack: Fixture.packB),
            fixture.pill("2026-10-23", 2, pack: Fixture.packB),
        ]
        #expect(fixture.question(newest, at: now) == fixture.run(1...2, "2026-10-23", .weekday))

        let answered = before + [
            fixture.pill("2026-10-22", 1, .settled, pack: Fixture.packB),
            fixture.pill("2026-10-23", 2, .settled, pack: Fixture.packB),
        ]
        #expect(fixture.question(answered, at: now) == fixture.run(20...21, "2026-10-21", .weekday))
    }

    /// Board 1F: seven in a row is still one question; an eighth stops the asking.
    @Test func sevenMissedInARowAsksAndEightStopsAsking() {
        let fixture = Fixture(zone: "America/Toronto")
        #expect(PillQuestionRules.maxPills == 7)

        let seven = (1...7).map { fixture.pill(String(format: "2026-10-%02d", $0), $0) }
        #expect(fixture.question(seven, at: fixture.at("2026-10-12", 12)) == fixture.run(1...7, "2026-10-07", .weekday))

        let eight = (1...8).map { fixture.pill(String(format: "2026-10-%02d", $0), $0) }
        #expect(fixture.question(eight, at: fixture.at("2026-10-12", 12)) == .none)
    }

    /// The next check-in starts the count again.
    @Test func aCheckInAfterALongGapStartsTheCountAgain() {
        let fixture = Fixture(zone: "America/Toronto")
        let gap = (1...8).map { fixture.pill(String(format: "2026-10-%02d", $0), $0) }
        let log = gap + [
            fixture.pill("2026-10-09", 9, .checkedIn),
            fixture.pill("2026-10-10", 10),
        ]
        #expect(fixture.question(log, at: fixture.at("2026-10-11", 12)) == fixture.run(10...10, "2026-10-10", .yesterday))
    }

    // MARK: - Lasting

    @Test func aCheckInTodayLeavesYesterdaysQuestionUntilTheEndOfToday() {
        let fixture = Fixture(zone: "America/Toronto")
        let yesterdayOnly = fixture.run(20...20, "2026-10-20", .yesterday)

        let open = [
            fixture.pill("2026-10-19", 19, .checkedIn),
            fixture.pill("2026-10-20", 20),
            fixture.pill("2026-10-21", 21),
        ]
        #expect(fixture.question(open, at: fixture.at("2026-10-21", 12)) == yesterdayOnly)

        // She checks in today. Yesterday's question stays until today's window closes.
        let checkedInToday = [
            fixture.pill("2026-10-19", 19, .checkedIn),
            fixture.pill("2026-10-20", 20),
            fixture.pill("2026-10-21", 21, .checkedIn),
        ]
        #expect(fixture.question(checkedInToday, at: fixture.at("2026-10-21", 12)) == yesterdayOnly)
        #expect(fixture.question(checkedInToday, at: fixture.at("2026-10-22", 7, 59)) == yesterdayOnly)
        #expect(fixture.question(checkedInToday, at: fixture.at("2026-10-22", 8)) == .none)
    }

    @Test func aHistoryCorrectionEndsItsOwnDoseAndNoOlderQuestion() {
        let fixture = Fixture(zone: "America/Toronto")

        // Day 21 was corrected in History: never asked, and it is not a check-in, so day 19's
        // question outlives it.
        let log = [
            fixture.pill("2026-10-19", 19),
            fixture.pill("2026-10-20", 20, .silent),
            fixture.pill("2026-10-21", 21, .settled),
        ]

        #expect(fixture.question(log, at: fixture.at("2026-10-25", 12)) == fixture.run(19...19, "2026-10-19", .weekday))
    }

    // MARK: - Clocks

    @Test func aReminderMovedLaterKeepsTheWindowTheDayWasLivedUnder() {
        let unmoved = Fixture(zone: "America/Toronto")
        let moved = Fixture(
            zone: "America/Toronto",
            reminderHour: 21,
            change: ReminderTimeChange(
                firstNewDay: unmoved.day("2026-10-21"),
                previous: ReminderTimeChange.Time(hour: 8, minute: 0),
                transition: ReminderTimeChange.Time(hour: 21, minute: 0)
            )
        )
        let log = [
            moved.pill("2026-10-19", 19, .checkedIn),
            moved.pill("2026-10-20", 20),
        ]

        // Day 20 was still due at 8:00, the reminder it was lived under.
        #expect(moved.clock.reminder(on: moved.day("2026-10-20")) == moved.at("2026-10-20", 8))
        // Under the old reminder the question would already be up at noon.
        #expect(unmoved.question(log, at: unmoved.at("2026-10-21", 12)) != .none)

        #expect(moved.question(log, at: moved.at("2026-10-21", 12)) == .none)
        #expect(moved.question(log, at: moved.at("2026-10-21", 20, 59)) == .none)
        #expect(moved.question(log, at: moved.at("2026-10-21", 21)) == moved.run(20...20, "2026-10-20", .yesterday))
    }

    /// Toronto clocks spring forward at 2:00 AM on 8 Mar 2026, so day 7's window is 23 real
    /// hours. It still closes at the next 8:00 reminder, and day 7 is still yesterday.
    @Test func theWindowAndTheWordingHoldAcrossTheSpringForward() {
        let fixture = Fixture(zone: "America/Toronto")
        let log = [
            fixture.pill("2026-03-06", 6, .checkedIn),
            fixture.pill("2026-03-07", 7),
        ]

        #expect(fixture.clock.deadline(for: fixture.day("2026-03-07")) == fixture.at("2026-03-08", 8))
        #expect(fixture.at("2026-03-08", 8).timeIntervalSince(fixture.at("2026-03-07", 8)) == 23 * 3600)

        #expect(fixture.question(log, at: fixture.at("2026-03-08", 7, 59)) == .none)
        #expect(fixture.question(log, at: fixture.at("2026-03-08", 8)) == fixture.run(7...7, "2026-03-07", .yesterday))
        #expect(fixture.question(log, at: fixture.at("2026-03-10", 12)) == fixture.run(7...7, "2026-03-07", .weekday))
    }

    /// Toronto clocks fall back at 2:00 AM on 1 Nov 2026, so day 7's window is 25 real hours.
    @Test func theWindowAndTheWordingHoldAcrossTheFallBack() {
        let fixture = Fixture(zone: "America/Toronto")
        let log = [
            fixture.pill("2026-10-30", 6, .checkedIn),
            fixture.pill("2026-10-31", 7),
        ]

        #expect(fixture.clock.deadline(for: fixture.day("2026-10-31")) == fixture.at("2026-11-01", 8))
        #expect(fixture.at("2026-11-01", 8).timeIntervalSince(fixture.at("2026-10-31", 8)) == 25 * 3600)

        #expect(fixture.question(log, at: fixture.at("2026-11-01", 7, 59)) == .none)
        #expect(fixture.question(log, at: fixture.at("2026-11-01", 8)) == fixture.run(7...7, "2026-10-31", .yesterday))
        #expect(fixture.question(log, at: fixture.at("2026-11-03", 12)) == fixture.run(7...7, "2026-10-31", .weekday))
    }

    /// She flies Toronto to London mid-gap. The store re-anchors each stored day into the new
    /// zone (`StoredDay`), and the same three doses are asked about once: none twice, none lost.
    @Test func travelAcrossTimeZonesAsksAboutEachDoseOnce() {
        let toronto = Fixture(zone: "America/Toronto")
        let london = Fixture(zone: "Europe/London")
        let now = toronto.at("2026-10-21", 12)
        let home = [
            toronto.pill("2026-10-17", 17, .checkedIn),
            toronto.pill("2026-10-18", 18),
            toronto.pill("2026-10-19", 19),
            toronto.pill("2026-10-20", 20),
        ]

        #expect(toronto.question(home, at: now) == toronto.run(18...20, "2026-10-20", .yesterday))

        let moved = home.map { stored in
            PillQuestionDay(
                day: StoredDay.day(of: stored.day, writtenIn: "America/Toronto", calendar: london.calendar),
                packID: stored.packID,
                pill: stored.pill,
                standing: stored.standing
            )
        }

        #expect(london.question(moved, at: now) == london.run(18...20, "2026-10-20", .yesterday))
    }

    @Test func theClockSetBackADayNeverAsksAnAnsweredDoseAgain() {
        let fixture = Fixture(zone: "America/Toronto")
        let log = [
            fixture.pill("2026-10-18", 18, .checkedIn),
            fixture.pill("2026-10-19", 19, .settled),
            fixture.pill("2026-10-20", 20),
        ]

        #expect(fixture.question(log, at: fixture.at("2026-10-22", 12)) == fixture.run(20...20, "2026-10-20", .weekday))
        // The phone's clock goes back a day. Day 19 is answered, so it is never asked again,
        // and day 20's window is open again.
        #expect(fixture.question(log, at: fixture.at("2026-10-21", 12)) == fixture.run(20...20, "2026-10-20", .yesterday))
        #expect(fixture.question(log, at: fixture.at("2026-10-20", 12)) == .none)
    }

    // MARK: - New pack started late

    @Test func aNewPackStartedLateComesBeforeAPillQuestion() {
        let fixture = Fixture(zone: "America/Toronto")
        let now = fixture.at("2026-11-03", 12)
        let log = [
            fixture.pill("2026-10-20", 20),
            fixture.pill("2026-10-21", 21),
            fixture.pill("2026-11-03", 1, pack: Fixture.packB),
        ]
        let due = fixture.day("2026-10-29")

        #expect(
            fixture.question(log, at: now, lateStart: PillQuestionLateStart(dueDay: due, isAnswered: false))
                == .newPack(dueDay: due)
        )
        #expect(
            fixture.question(log, at: now, lateStart: PillQuestionLateStart(dueDay: due, isAnswered: true))
                == fixture.run(20...21, "2026-10-21", .date)
        )
    }

    @Test func aNewPackIsAskedAboutOnceItsOwnWindowCloses() {
        let fixture = Fixture(zone: "America/Toronto")
        let due = fixture.day("2026-10-29")
        let lateStart = PillQuestionLateStart(dueDay: due, isAnswered: false)

        #expect(fixture.question([], at: fixture.at("2026-10-29", 12), lateStart: lateStart) == .none)
        #expect(fixture.question([], at: fixture.at("2026-10-30", 7, 59), lateStart: lateStart) == .none)
        #expect(fixture.question([], at: fixture.at("2026-10-30", 8), lateStart: lateStart) == .newPack(dueDay: due))
    }

    @Test func aNewPackQuestionLastsUntilTheEndOfItsFirstCheckInDay() {
        let fixture = Fixture(zone: "America/Toronto")
        let due = fixture.day("2026-10-29")
        let lateStart = PillQuestionLateStart(dueDay: due, isAnswered: false)
        let log = [fixture.pill("2026-11-03", 1, .checkedIn, pack: Fixture.packB)]

        #expect(fixture.question(log, at: fixture.at("2026-11-03", 12), lateStart: lateStart) == .newPack(dueDay: due))
        #expect(fixture.question(log, at: fixture.at("2026-11-04", 7, 59), lateStart: lateStart) == .newPack(dueDay: due))
        #expect(fixture.question(log, at: fixture.at("2026-11-04", 8), lateStart: lateStart) == .none)
    }
}
