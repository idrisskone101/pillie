//
//  ReminderTimeChangeTests.swift
//  PillieTests
//

import XCTest
import SwiftData
@testable import Pillie

/// A new reminder time applies from the next dose day. Days already lived keep the
/// status they had: a late dose never turns missed and a missed one never reopens
/// because the reminder moved.
@MainActor
final class ReminderTimeChangeTests: XCTestCase {
    /// Holds the in-memory container for the whole test; SwiftData resets models once it deallocates.
    private var fixture: InMemoryStoreFixture?

    override func tearDown() {
        fixture = nil
        InMemoryStoreFactory.resetClockAndDefaults()
        super.tearDown()
    }

    private func day(_ iso: String) -> Date {
        Calendar.current.startOfDay(for: InMemoryStoreFactory.localDate(iso, hour: 12))
    }

    private func at(_ iso: String, _ hour: Int, _ minute: Int = 0) -> Date {
        InMemoryStoreFactory.localDate(iso, hour: hour, minute: minute)
    }

    private func setNow(_ instant: Date, _ store: PillStore) {
        PillieClock.setFixedNowForTesting(instant)
        store.refreshDayContextIfNeeded()
    }

    /// 21/7 pack from 1 May, logged through 8 May, with the reminder at `hour`.
    private func makeStore(now: Date, reminderHour: Int) throws -> PillStore {
        let made = try InMemoryStoreFactory.makeStore(now: at("2026-05-08", 23), startDate: day("2026-05-01"))
        fixture = made
        let store = made.store
        store.reminderHour = reminderHour
        for date in ["2026-05-01", "2026-05-02", "2026-05-03", "2026-05-04", "2026-05-05", "2026-05-06", "2026-05-07", "2026-05-08"] {
            store.markActionAsTaken(on: day(date))
        }
        setNow(now, store)
        return store
    }

    /// Reminder 10 PM. Pill 9 (9 May) is late; at 9 PM on 10 May the reminder moves to 8 PM.
    func testMovingTheReminderEarlierKeepsALateDoseOpenUntilItsDeadline() throws {
        let store = try makeStore(now: at("2026-05-10", 21), reminderHour: 22)
        XCTAssertEqual(store.today, day("2026-05-09"))

        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 20, minute: 0)

        XCTAssertEqual(store.today, day("2026-05-09"))
        XCTAssertEqual(store.doseStanding(on: day("2026-05-09")), .late(until: at("2026-05-10", 22)))

        setNow(at("2026-05-10", 22, 1), store)

        XCTAssertEqual(store.statusForDate(day("2026-05-09")), .missed)
        XCTAssertEqual(store.today, day("2026-05-10"))

        setNow(at("2026-05-11", 20, 30), store)

        XCTAssertEqual(store.today, day("2026-05-11"))
    }

    /// Reminder 10 PM, pill 9 late, moved to 8 PM at 9 PM on 10 May. That day still opens
    /// at 10 PM, so app blocking starts then and moves to 8 PM only once it has.
    func testAppBlockingStartsWhenTheNextReminderRings() throws {
        let store = try makeStore(now: at("2026-05-10", 21), reminderHour: 22)
        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 20, minute: 0)

        XCTAssertEqual(store.blockingScheduleTime, .init(hour: 22, minute: 0))
        store.syncTodayTakenToAppGroup()
        XCTAssertEqual(ScreenTimeSharedState.reminderTime().hour, 22)

        setNow(at("2026-05-10", 22, 1), store)

        XCTAssertEqual(store.blockingScheduleTime, .init(hour: 20, minute: 0))
        XCTAssertEqual(store.blockingRoutine.liveDayReminder, .init(hour: 22, minute: 0))
    }

    /// Reminder 10 PM, pill 9 taken. At 9 AM on 10 May the reminder moves to 8 AM, which
    /// has passed, so 10 May still opens at 10 PM. The shields stay down until then.
    func testAppBlockingWaitsForADayThatKeepsItsOldTime() throws {
        let store = try makeStore(now: at("2026-05-09", 23), reminderHour: 22)
        store.markTodayAsTaken()
        setNow(at("2026-05-10", 9), store)
        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 8, minute: 0)

        func decision(at now: Date) -> BlockingInterventionDecision {
            store.syncTodayTakenToAppGroup()
            let time = ScreenTimeSharedState.reminderTime()
            return BlockingInterventionPolicy.decision(
                schedule: ScreenTimeSharedState.blockingScheduleMirror,
                handledStamp: ScreenTimeSharedState.todayTakenStamp,
                now: now,
                reminderHour: time.hour,
                reminderMinute: time.minute
            )
        }

        XCTAssertEqual(store.blockingScheduleTime, .init(hour: 22, minute: 0))
        XCTAssertEqual(decision(at: at("2026-05-10", 9)), .clearShields)

        setNow(at("2026-05-10", 22), store)

        XCTAssertEqual(decision(at: at("2026-05-10", 22)), .applyShields)
        XCTAssertEqual(store.blockingScheduleTime, .init(hour: 8, minute: 0))
    }

    /// Reminder 8 PM. Pill 9 was missed at 8 PM on 10 May and pill 10 logged at 8:05 PM;
    /// at 9 PM the reminder moves to 10 PM.
    func testMovingTheReminderLaterKeepsAMissedDoseMissed() throws {
        let store = try makeStore(now: at("2026-05-10", 20, 5), reminderHour: 20)
        store.markTodayAsTaken()
        setNow(at("2026-05-10", 21), store)
        XCTAssertEqual(store.statusForDate(day("2026-05-09")), .missed)
        XCTAssertEqual(store.currentStreak, 1)

        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 22, minute: 0)

        XCTAssertEqual(store.today, day("2026-05-10"))
        XCTAssertEqual(store.statusForDate(day("2026-05-09")), .missed)
        XCTAssertTrue(store.isTodayTaken)
        XCTAssertEqual(store.currentStreak, 1)
    }

    /// Reminder 10 PM, pill 9 taken. At 10 AM on 10 May the reminder moves to 8 PM:
    /// tonight's pill 10 uses the new time. It reads late three hours after 8 PM (ENG-319),
    /// which is 11 PM; on the old 10 PM reminder it would not be late until 1 AM.
    func testMovingTheReminderEarlierWithNothingLateAppliesTonight() throws {
        let store = try makeStore(now: at("2026-05-10", 10), reminderHour: 22)
        store.markTodayAsTaken()

        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 20, minute: 0)
        setNow(at("2026-05-10", 22, 59), store)

        XCTAssertEqual(store.today, day("2026-05-10"))
        XCTAssertEqual(store.doseStanding(on: day("2026-05-10")), .upcoming)

        setNow(at("2026-05-10", 23), store)

        XCTAssertEqual(store.doseStanding(on: day("2026-05-10")), .late(until: at("2026-05-11", 20)))
    }

    /// Reminder 10 PM, pill 9 taken. At 3 PM on 10 May the reminder moves to 10 AM, a time
    /// today has already passed. Pill 10 still opens at 10 PM tonight and is not late;
    /// the new time starts with pill 11.
    func testMovingTheReminderToATimeAlreadyPassedTodayKeepsTonightsTime() throws {
        let store = try makeStore(now: at("2026-05-10", 15), reminderHour: 22)
        store.markTodayAsTaken()

        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 10, minute: 0)

        XCTAssertEqual(store.today, day("2026-05-09"))

        setNow(at("2026-05-10", 22, 1), store)

        XCTAssertEqual(store.today, day("2026-05-10"))
        XCTAssertEqual(store.doseStanding(on: day("2026-05-10")), .upcoming)

        setNow(at("2026-05-11", 10, 1), store)

        XCTAssertEqual(store.today, day("2026-05-11"))
    }

    /// The same move made through a passed time on the way to a later one, as VoiceOver's
    /// steps on the wheel do: 10 PM, then 10 AM, then 6 PM. Pill 10 opens at 6 PM.
    func testAPassedTimeOnTheWayToALaterOneLeavesNoTrace() throws {
        let store = try makeStore(now: at("2026-05-10", 15), reminderHour: 22)
        store.markTodayAsTaken()

        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 10, minute: 0)
        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 18, minute: 0)

        XCTAssertEqual(store.today, day("2026-05-09"))

        setNow(at("2026-05-10", 18, 1), store)

        XCTAssertEqual(store.today, day("2026-05-10"))
        XCTAssertEqual(store.doseStanding(on: day("2026-05-10")), .upcoming)
    }

    /// Stepping down through times still ahead to one already passed: 10 PM, then 6 PM,
    /// then 10 AM, all at 3 PM. Pill 10 opens at 10 PM, the time it had before the edits,
    /// not at 6 PM, a time she only passed through.
    func testSteppingDownToAPassedTimeKeepsTheTimeBeforeTheEdits() throws {
        let store = try makeStore(now: at("2026-05-10", 15), reminderHour: 22)
        store.markTodayAsTaken()

        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 18, minute: 0)
        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 10, minute: 0)
        setNow(at("2026-05-10", 18, 1), store)

        XCTAssertEqual(store.today, day("2026-05-09"))

        setNow(at("2026-05-10", 22, 1), store)

        XCTAssertEqual(store.today, day("2026-05-10"))
    }

    /// The same steps hours apart are two changes, not one turn of the wheel. Reminder
    /// 10 PM, pill 10 taken. At 11 PM she sets 8 AM; at 7 AM she sets 6 AM, already
    /// passed. Pill 11 opens at 8 AM, the time she had chosen, not at 10 PM.
    func testAnEditHoursLaterDoesNotReachBackPastTheLastOne() throws {
        let store = try makeStore(now: at("2026-05-10", 23), reminderHour: 22)
        store.markTodayAsTaken()

        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 8, minute: 0)
        setNow(at("2026-05-11", 7), store)
        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 6, minute: 0)

        XCTAssertEqual(store.today, day("2026-05-10"))

        setNow(at("2026-05-11", 8, 1), store)

        XCTAssertEqual(store.today, day("2026-05-11"))
    }

    /// When the time from before the edits has passed too, the day keeps the time it opens
    /// at now. Reminder 2 PM: at 1:58 PM she sets 6 PM, and at 2:05 PM 10 AM. Pill 10
    /// opens at 6 PM, not at 2 PM, which has gone by.
    func testWhenTheTimeBeforeTheEditsHasPassedTooTheDayKeepsItsOpening() throws {
        let store = try makeStore(now: at("2026-05-10", 13, 58), reminderHour: 14)
        store.markTodayAsTaken()

        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 18, minute: 0)
        setNow(at("2026-05-10", 14, 5), store)
        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 10, minute: 0)

        XCTAssertEqual(store.today, day("2026-05-09"))

        setNow(at("2026-05-10", 18, 1), store)

        XCTAssertEqual(store.today, day("2026-05-10"))
    }

    /// A change saved before `scheduled` was recorded still decodes.
    func testAChangeSavedBeforeTheScheduledTimeWasRecordedDecodes() throws {
        let saved = Data(#"{"firstNewDay":0,"previous":{"hour":22,"minute":0},"transition":{"hour":10,"minute":0}}"#.utf8)

        let change = try JSONDecoder().decode(ReminderTimeChange.self, from: saved)

        XCTAssertNil(change.scheduled)
        XCTAssertNil(change.edited)
        XCTAssertEqual(change.transition, .init(hour: 10, minute: 0))
    }

    /// The reminder for a day that kept its old time fires at that time.
    func testTheReminderForADayThatKeptItsTimeFiresThen() throws {
        let store = try makeStore(now: at("2026-05-10", 15), reminderHour: 22)
        store.markTodayAsTaken()
        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 10, minute: 0)

        let requests = KeptNotificationManager.make(hasBlockerSetup: false)
            .managedRequestSummariesForTesting(store: store, now: at("2026-05-10", 15))
        func base(_ iso: String) -> Int? {
            requests.first { $0.dueDayEpoch == Int(day(iso).timeIntervalSince1970) && $0.requestKind == "base" }?
                .dateComponents.hour
        }

        XCTAssertEqual(base("2026-05-10"), 22)
        XCTAssertEqual(base("2026-05-11"), 10)
    }

    /// The reminder for the day after a late dose fires at the time its window opens.
    func testTheReminderAfterALateDoseFiresWhenItsWindowOpens() throws {
        let store = try makeStore(now: at("2026-05-10", 21), reminderHour: 22)
        ScheduleCriticalSettingChange.saveSettingsReminderTime(store: store, hour: 20, minute: 0)

        let tenthReminder = KeptNotificationManager.make(hasBlockerSetup: false)
            .managedRequestSummariesForTesting(store: store, now: at("2026-05-10", 21))
            .first { $0.dueDayEpoch == Int(day("2026-05-10").timeIntervalSince1970) && $0.requestKind == "base" }

        XCTAssertEqual(tenthReminder?.dateComponents.hour, 22)
    }
}
