//
//  ReminderTravelTests.swift
//  PillieTests
//

import Foundation
import Testing
@testable import Pillie

/// The reminder keeps its moment when the phone changes time zone, so doses stay a day apart.
@MainActor
@Suite(.serialized)
struct ReminderTravelTests {
    /// SwiftData resets models once a container deallocates; stores built mid-test stand in for later launches.
    private static var retained: [Any] = []

    private typealias Time = ReminderTimeChange.Time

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

    private func at(_ iso: String, _ hour: Int, _ minute: Int = 0) -> Date {
        InMemoryStoreFactory.localDate(iso, hour: hour, minute: minute)
    }

    private func land(in identifier: String, _ store: PillStore) {
        NSTimeZone.default = TimeZone(identifier: identifier)!
        store.refreshDayContextIfNeeded()
    }

    /// A pack from 1 Dec with every pill checked in on time through `through`, reminder at `reminderHour`.
    private func fixture(now: Date, through days: [String], reminderHour: Int) throws -> InMemoryStoreFixture {
        let made = try InMemoryStoreFactory.makeStore(now: now, startDate: day("2026-12-01"))
        made.store.reminderHour = reminderHour
        for date in days { made.store.markActionAsTaken(on: day(date)) }
        Self.retained.append(made)
        return made
    }

    private let firstTen = (1...10).map { String(format: "2026-12-%02d", $0) }

    private func calendar(_ identifier: String) -> Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: identifier)!
        return calendar
    }

    // MARK: - The moment

    @Test func eightInTokyoIsThreeTheDayBeforeInLosAngeles() throws {
        let losAngeles = calendar("America/Los_Angeles")
        let now = try #require(ISO8601DateFormatter().date(from: "2026-12-10T00:00:00Z"))
        let travel = try #require(ReminderTravel.moving(Time(hour: 8, minute: 0), from: "Asia/Tokyo", at: now, calendar: losAngeles))

        #expect(travel.time(Time(hour: 8, minute: 0)) == Time(hour: 15, minute: 0))
        #expect(travel.dayShift == -1)
    }

    @Test func anEveningInLosAngelesIsTheNextAfternoonInTokyo() throws {
        let tokyo = calendar("Asia/Tokyo")
        let now = try #require(ISO8601DateFormatter().date(from: "2026-12-10T00:00:00Z"))
        let travel = try #require(ReminderTravel.moving(Time(hour: 20, minute: 0), from: "America/Los_Angeles", at: now, calendar: tokyo))

        #expect(travel.time(Time(hour: 20, minute: 0)) == Time(hour: 13, minute: 0))
        #expect(travel.dayShift == 1)
    }

    @Test func aHalfHourZoneKeepsTheMinutes() throws {
        let kolkata = calendar("Asia/Kolkata")
        let now = try #require(ISO8601DateFormatter().date(from: "2026-12-10T00:00:00Z"))
        let travel = try #require(ReminderTravel.moving(Time(hour: 8, minute: 0), from: "Europe/London", at: now, calendar: kolkata))

        #expect(travel.time(Time(hour: 8, minute: 0)) == Time(hour: 13, minute: 30))
        #expect(travel.dayShift == 0)
    }

    @Test func theSameZoneIsNoTravel() {
        let tokyo = calendar("Asia/Tokyo")
        #expect(ReminderTravel.moving(Time(hour: 8, minute: 0), from: "Asia/Tokyo", at: .now, calendar: tokyo) == nil)
        #expect(ReminderTravel.moving(Time(hour: 8, minute: 0), from: nil, at: .now, calendar: tokyo) == nil)
    }

    // MARK: - The store

    /// She checks in at 8:30 AM on 10 Dec in Tokyo and lands in Los Angeles, where it is still
    /// 9 Dec. Her last pill was 3:30 PM on the 9th there, and the next reminder is 3:00 PM on the
    /// 10th: 24 hours after the one she answered, not 41.
    @Test func aFlightWestKeepsTheNextReminderADayAfterTheLast() throws {
        try inZone("Asia/Tokyo") {
            let store = try fixture(now: at("2026-12-10", 8, 30), through: firstTen, reminderHour: 8).store
            let answered = try #require(store.reminderClock.reminder(on: day("2026-12-10")))

            land(in: "America/Los_Angeles", store)

            #expect(store.reminderHour == 15)
            #expect(store.reminderMinute == 0)
            #expect(store.today == day("2026-12-09"))
            #expect(store.isTodayTaken)
            #expect(store.reminderClock.reminder(on: day("2026-12-09")) == answered)
            #expect(store.pack.startDate == day("2026-11-30"))

            PillieClock.setFixedNowForTesting(at("2026-12-10", 15, 1))
            store.refreshDayContextIfNeeded()
            #expect(store.today == day("2026-12-10"))
            #expect(!store.isTodayTaken)
            #expect(store.reminderClock.reminder(on: day("2026-12-10")) == answered.addingTimeInterval(24 * 60 * 60))
        }
    }

    /// The 10th's reminder rang in Tokyo before boarding. She taps Complete on it after
    /// landing in Los Angeles, where that pill's day is the 9th.
    @Test func aReminderFromBeforeTheFlightChecksInItsOwnPill() throws {
        try inZone("Asia/Tokyo") {
            let store = try fixture(now: at("2026-12-10", 8, 1), through: Array(firstTen.prefix(9)), reminderHour: 8).store
            let payload: [AnyHashable: Any] = [
                NotificationManager.PayloadKey.dueDayEpoch: Int(day("2026-12-10").timeIntervalSince1970),
                NotificationManager.PayloadKey.dueDayTimeZone: "Asia/Tokyo"
            ]
            let rang = at("2026-12-10", 8)

            land(in: "America/Los_Angeles", store)
            let manager = KeptNotificationManager.make(hasBlockerSetup: false)
            let dueDate = try #require(manager.dueDateFromPayload(userInfo: payload, deliveredAt: rang, store: store))
            manager.completeReminder(store: store, dueDate: dueDate)

            #expect(dueDate == day("2026-12-09"))
            #expect(store.isTodayTaken)
        }
    }

    /// She checks in at 8:30 PM on 9 Dec in Los Angeles and lands in Tokyo, where it is already
    /// the afternoon of the 10th. That pill is the 10th's there, and nothing is late.
    @Test func aFlightEastDoesNotLeaveADoseLateOnLanding() throws {
        try inZone("America/Los_Angeles") {
            let store = try fixture(now: at("2026-12-09", 20, 30), through: Array(firstTen.prefix(9)), reminderHour: 20).store

            land(in: "Asia/Tokyo", store)

            #expect(store.reminderHour == 13)
            #expect(store.today == day("2026-12-10"))
            #expect(store.isTodayTaken)
        }
    }

    @Test func theFlightHomePutsEverythingBack() throws {
        try inZone("Asia/Tokyo") {
            let store = try fixture(now: at("2026-12-10", 8, 30), through: firstTen, reminderHour: 8).store

            land(in: "America/Los_Angeles", store)
            #expect(store.reminderTravelNotice != nil)
            land(in: "Asia/Tokyo", store)

            #expect(store.reminderHour == 8)
            #expect(store.today == day("2026-12-10"))
            #expect(store.isTodayTaken)
            #expect(store.pack.startDate == day("2026-12-01"))
            #expect(store.reminderTravelNotice == nil)
        }
    }

    @Test func aZoneChangeWhilePillieWasClosedMovesTheReminderAtLaunch() throws {
        try inZone("Asia/Tokyo") {
            let made = try fixture(now: at("2026-12-10", 8, 30), through: firstTen, reminderHour: 8)

            NSTimeZone.default = TimeZone(identifier: "America/Los_Angeles")!
            let store = PillStore(modelContext: made.context)
            Self.retained.append(store)

            #expect(store.reminderHour == 15)
            #expect(store.today == day("2026-12-09"))
            #expect(store.isTodayTaken)
            #expect(store.reminderTravelNotice?.previous == Time(hour: 8, minute: 0))
        }
    }

    /// The launch that moved everything saves it, so the next launch in the same zone
    /// starts from the moved days and still shows the notice.
    @Test func theLaunchAfterTheMoveKeepsIt() throws {
        try inZone("Asia/Tokyo") {
            let made = try fixture(now: at("2026-12-10", 8, 30), through: firstTen, reminderHour: 8)

            NSTimeZone.default = TimeZone(identifier: "America/Los_Angeles")!
            Self.retained.append(PillStore(modelContext: made.context))
            let next = PillStore(modelContext: made.context)
            Self.retained.append(next)

            #expect(next.reminderHour == 15)
            #expect(next.appActivatedDate == day("2026-11-30"))
            #expect(next.today == day("2026-12-09"))
            #expect(next.isTodayTaken)
            #expect(next.reminderTravelNotice?.previous == Time(hour: 8, minute: 0))
        }
    }

    // MARK: - The notice

    @Test func theNoticeNamesWhereSheLeftAndBothTimes() throws {
        try inZone("Asia/Tokyo") {
            let store = try fixture(now: at("2026-12-10", 8, 30), through: firstTen, reminderHour: 8).store

            land(in: "America/Los_Angeles", store)

            let notice = try #require(store.reminderTravelNotice)
            #expect(notice.fromIdentifier == "Asia/Tokyo")
            #expect(notice.previous == Time(hour: 8, minute: 0))
            #expect(notice.current == Time(hour: 15, minute: 0))
            #expect(notice.earlierOption == Time(hour: 8, minute: 0))
            #expect(notice.hoursApartAfterMovingEarlier == 17)
        }
    }

    /// Toronto to Los Angeles: 8:00 AM becomes 5:00 AM. 8:00 AM there would be 27 hours
    /// after the last reminder, so it is not offered.
    @Test func aLaterTimeIsNeverOffered() throws {
        try inZone("America/Toronto") {
            let store = try fixture(now: at("2026-12-10", 8, 30), through: firstTen, reminderHour: 8).store

            land(in: "America/Los_Angeles", store)

            let notice = try #require(store.reminderTravelNotice)
            #expect(notice.current == Time(hour: 5, minute: 0))
            #expect(notice.earlierOption == nil)
        }
    }

    @Test func aLayoverIsOneTrip() throws {
        try inZone("America/Toronto") {
            let store = try fixture(now: at("2026-12-10", 8, 30), through: firstTen, reminderHour: 8).store

            land(in: "America/Chicago", store)
            land(in: "Europe/London", store)

            let notice = try #require(store.reminderTravelNotice)
            #expect(notice.fromIdentifier == "America/Toronto")
            #expect(notice.previous == Time(hour: 8, minute: 0))
            #expect(notice.current == Time(hour: 13, minute: 0))
        }
    }

    @Test func pickingATimeOrClosingTheNoticeEndsIt() throws {
        try inZone("Asia/Tokyo") {
            let store = try fixture(now: at("2026-12-10", 8, 30), through: firstTen, reminderHour: 8).store
            land(in: "America/Los_Angeles", store)

            store.changeReminderTime(hour: 8, minute: 0)
            #expect(store.reminderTravelNotice == nil)
            #expect(store.reminderClock.reminder(on: day("2026-12-10")) == at("2026-12-10", 8))

            land(in: "Europe/London", store)
            #expect(store.reminderTravelNotice != nil)
            store.dismissReminderTravelNotice()
            #expect(store.reminderTravelNotice == nil)
        }
    }

    @Test func theNoticeLastsTwoDays() {
        let notice = ReminderTravelNotice(
            fromIdentifier: "Asia/Tokyo",
            previous: Time(hour: 8, minute: 0),
            current: Time(hour: 15, minute: 0),
            at: Date(timeIntervalSince1970: 0)
        )
        #expect(notice.isFresh(at: Date(timeIntervalSince1970: 47 * 3600)))
        #expect(!notice.isFresh(at: Date(timeIntervalSince1970: 48 * 3600)))
    }
}
