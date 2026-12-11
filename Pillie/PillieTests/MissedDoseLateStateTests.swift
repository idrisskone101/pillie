//
//  MissedDoseLateStateTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

/// ENG-319: a dose stays on time for three hours after its reminder, and the quiet line that
/// follows. Plain values and fixed clocks: no store, no `PillieClock`, no simulator.
@Suite
struct MissedDoseLateStateTests {
    /// A fixed calendar and reminder time, so a daylight-saving day keeps its wall clock.
    private struct Fixture {
        let calendar: Calendar
        let clock: ReminderClock

        init(zone: String = "America/Toronto", reminderHour: Int = 8, change: ReminderTimeChange? = nil) {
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

        func at(_ iso: String, _ hour: Int, _ minute: Int = 0) -> Date {
            calendar.date(bySettingHour: hour, minute: minute, second: 0, of: day(iso))!
        }

        /// The standing of `iso`'s untaken pill at `now`.
        func standing(_ iso: String, at now: Date, grace: LateGrace = .threeHours) -> DoseStanding? {
            DoseStanding.resolve(
                action: .pillActive,
                status: .upcoming,
                day: day(iso),
                now: now,
                reminder: clock.reminder(on: day(iso)),
                deadline: clock.deadline(for: day(iso)),
                grace: grace,
                calendar: calendar
            )
        }

        func late(_ iso: String) -> DoseStanding {
            .late(until: clock.deadline(for: day(iso))!)
        }

        /// A check-in for `iso` at `at`, measured from the reminder that day really used.
        func checkIn(_ iso: String, at: Date, timeZoneChanged: Bool = false) -> DoseCheckIn {
            DoseCheckIn(at: at, reminder: clock.reminder(on: day(iso)), timeZoneChanged: timeZoneChanged)
        }

        func line(
            standing: DoseStanding? = nil,
            checkIn: DoseCheckIn? = nil,
            grace: LateGrace = .threeHours,
            now: Date
        ) -> MissedDoseLateLine? {
            MissedDoseLateLine.resolve(
                standing: standing,
                checkIn: checkIn,
                reminder: clock.reminder(on: calendar.startOfDay(for: now)),
                grace: grace,
                now: now,
                calendar: calendar
            )
        }
    }

    // MARK: The amber state

    @Test func theDoseIsStillOnTimeAtItsReminder() {
        let fixture = Fixture()
        #expect(fixture.standing("2026-12-09", at: fixture.at("2026-12-09", 8)) == .upcoming)
    }

    /// Board 4B: 10:40 AM on an 8:00 AM reminder reads exactly as 8:01 does.
    @Test func theDoseIsStillOnTimeTwoHoursFiftyNineMinutesIn() {
        let fixture = Fixture()
        #expect(fixture.standing("2026-12-09", at: fixture.at("2026-12-09", 10, 59)) == .upcoming)
    }

    /// Board 4A: at three hours the card turns amber.
    @Test func theDoseGoesLateAtThreeHours() {
        let fixture = Fixture()
        #expect(fixture.standing("2026-12-09", at: fixture.at("2026-12-09", 11)) == fixture.late("2026-12-09"))
    }

    @Test func anElevenPMReminderGoesLateAtTwoTheNextMorning() {
        let fixture = Fixture(reminderHour: 23)
        #expect(fixture.standing("2026-12-09", at: fixture.at("2026-12-10", 1, 59)) == .upcoming)
        #expect(fixture.standing("2026-12-09", at: fixture.at("2026-12-10", 2)) == fixture.late("2026-12-09"))
    }

    /// A reminder saved in Settings applies from the next dose day, so today's three hours
    /// still count from the time this day was lived under.
    @Test func theGraceCountsFromTheReminderTheDayReallyUsed() {
        let plain = Fixture()
        let change = ReminderTimeChange(
            firstNewDay: plain.day("2026-12-10"),
            previous: ReminderTimeChange.Time(hour: 8, minute: 0),
            transition: ReminderTimeChange.Time(hour: 20, minute: 0)
        )
        let fixture = Fixture(reminderHour: 20, change: change)
        #expect(fixture.standing("2026-12-09", at: fixture.at("2026-12-09", 10, 59)) == .upcoming)
        #expect(fixture.standing("2026-12-09", at: fixture.at("2026-12-09", 11)) == fixture.late("2026-12-09"))
    }

    /// A follow-up reminder is a notification: the card does not move for it.
    @Test func nothingChangesBetweenTheReminderAndThreeHours() {
        let fixture = Fixture()
        for minutes in stride(from: 0, through: 179, by: 15) {
            let now = fixture.at("2026-12-09", 8).addingTimeInterval(TimeInterval(minutes) * 60)
            #expect(fixture.standing("2026-12-09", at: now) == .upcoming, "\(minutes) minutes in")
        }
    }

    /// Toronto springs forward at 2 AM on 14 March 2027. Three real hours from a 1 AM
    /// reminder land at 5 AM on the wall clock, not at 4.
    @Test func aDaylightSavingChangeInsideTheGraceCountsRealHours() {
        let fixture = Fixture(reminderHour: 1)
        #expect(fixture.standing("2027-03-14", at: fixture.at("2027-03-14", 4, 59)) == .upcoming)
        #expect(fixture.standing("2027-03-14", at: fixture.at("2027-03-14", 5)) == fixture.late("2027-03-14"))
    }

    /// Release keeps today's card until `MissedDoseSwitch` is on.
    @Test func theGraceOffKeepsLateStartingAtTheReminder() {
        let fixture = Fixture()
        #expect(fixture.standing("2026-12-09", at: fixture.at("2026-12-09", 8), grace: .off) == fixture.late("2026-12-09"))
    }

    // MARK: The line

    @Test func theAmberCardCarriesTheOverThreeHoursLine() {
        let fixture = Fixture()
        let now = fixture.at("2026-12-09", 11)
        #expect(fixture.line(standing: fixture.late("2026-12-09"), now: now) == .stillLate(hours: 3))
    }

    @Test func theLateLineCountsWholeHoursFromTheReminder() {
        let fixture = Fixture()
        let late = fixture.late("2026-12-09")
        #expect(fixture.line(standing: late, now: fixture.at("2026-12-09", 13, 59)) == .stillLate(hours: 5))
        #expect(fixture.line(standing: late, now: fixture.at("2026-12-09", 14)) == .stillLate(hours: 6))
    }

    @Test func aDoseThatIsStillOnTimeHasNoLine() {
        let fixture = Fixture()
        let now = fixture.at("2026-12-09", 10, 59)
        #expect(fixture.line(standing: .upcoming, now: now) == nil)
    }

    @Test func aCheckInUnderThreeHoursHasNoLine() {
        let fixture = Fixture()
        let now = fixture.at("2026-12-09", 10, 59)
        #expect(fixture.line(standing: .taken, checkIn: fixture.checkIn("2026-12-09", at: now), now: now) == nil)
    }

    /// Whole hours, rounded down.
    @Test func theLineNamesWholeHoursRoundedDown() {
        let fixture = Fixture()
        for (hour, minute, hours) in [(11, 0, 3), (11, 59, 3), (12, 0, 4), (20, 30, 12)] {
            let now = fixture.at("2026-12-09", hour, minute)
            let line = fixture.line(standing: .taken, checkIn: fixture.checkIn("2026-12-09", at: now), now: now)
            #expect(line == .checkedIn(hours: hours), "checked in at \(hour):\(minute)")
        }
    }

    @Test func theLineStaysUntilMidnight() {
        let fixture = Fixture()
        let checkIn = fixture.checkIn("2026-12-09", at: fixture.at("2026-12-09", 11, 20))
        #expect(fixture.line(standing: .taken, checkIn: checkIn, now: fixture.at("2026-12-09", 23, 59)) == .checkedIn(hours: 3))
        #expect(fixture.line(standing: .taken, checkIn: checkIn, now: fixture.at("2026-12-10", 0, 1)) == nil)
    }

    @Test func aDayTheTimeZoneChangedHasNoLine() {
        let fixture = Fixture()
        let now = fixture.at("2026-12-09", 11, 20)
        let checkIn = fixture.checkIn("2026-12-09", at: now, timeZoneChanged: true)
        #expect(fixture.line(standing: .taken, checkIn: checkIn, now: now) == nil)
    }

    /// A day from before ENG-313, or one History corrected: how late it was is unknown.
    @Test func anUnknownLatenessHasNoLine() {
        let fixture = Fixture()
        let now = fixture.at("2026-12-09", 11, 20)
        let checkIn = DoseCheckIn(at: now, reminder: nil, timeZoneChanged: false)
        #expect(fixture.line(standing: .taken, checkIn: checkIn, now: now) == nil)
    }

    @Test func theGraceOffShowsNoLine() {
        let fixture = Fixture()
        let now = fixture.at("2026-12-09", 11)
        #expect(fixture.line(standing: fixture.late("2026-12-09"), grace: .off, now: now) == nil)
        let checkIn = fixture.checkIn("2026-12-09", at: now)
        #expect(fixture.line(standing: .taken, checkIn: checkIn, grace: .off, now: now) == nil)
    }

    // MARK: The words

    @Test func theLineWritesTheGraceOutInEnglish() {
        let english = Locale(identifier: "en")
        #expect(MissedDoseLateLine.stillLate(hours: 4).text(locale: english)
            .contains("\(LateGrace.threeHours.hours)"))
        #expect(MissedDoseLateLine.checkedIn(hours: 3).text(locale: english) == "Checked in 3 hours late")
        #expect(MissedDoseLateLine.checkedIn(hours: 12).text(locale: english) == "Checked in 12 hours late")
    }
}
