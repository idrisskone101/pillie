//
//  WornDayStreakTests.swift
//  PillieTests
//

import XCTest
import SwiftData
@testable import Pillie

/// A patch or ring day with nothing to do counts as done while it is worn: in the
/// streak, in History's green and in the done chip. A missed or skipped put-on
/// leaves the days after it uncoloured until it is logged.
@MainActor
final class WornDayStreakTests: XCTestCase {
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

    /// A 21 + 7 cycle started on 1 May; noon is past the 8:00 AM reminder.
    private func makeStore(_ method: ContraceptiveMethod, today: String, logged: [String] = []) throws -> PillStore {
        let made = try InMemoryStoreFactory.makeStore(
            now: InMemoryStoreFactory.localDate(today, hour: 12),
            method: method,
            startDate: day("2026-05-01")
        )
        fixture = made
        for iso in logged { made.store.markActionAsTaken(on: day(iso)) }
        return made.store
    }

    private func tone(_ store: PillStore, _ iso: String) -> HistoryDayTone {
        let date = day(iso)
        let relation: CalendarDayRelation = date == store.today ? .today : (date < store.today ? .past : .future)
        return HistoryDayTone.resolve(snapshot: store.scheduleSnapshot(for: date), relation: relation)
    }

    private func doneChip(_ store: PillStore) -> Int {
        HistoryMonthSource(store: store, locale: Locale(identifier: "en_US"))
            .model(for: store.today, snapshots: store.monthSnapshots(for: store.today))
            .doneCount
    }

    func testEveryWornPatchDayCountsTodayIncluded() throws {
        let store = try makeStore(.patch, today: "2026-05-12", logged: ["2026-05-01", "2026-05-08"])

        XCTAssertEqual(store.currentStreak, 12, "ten wearing days and two changes")
        XCTAssertEqual(doneChip(store), 12, "the chip counts the same green days")
        XCTAssertEqual(tone(store, "2026-05-12"), .done)
        XCTAssertEqual(store.completedTaskStreak, 2, "the review prompt still counts tasks")
    }

    func testAChangeDueTodayWaitsForItsLog() throws {
        let store = try makeStore(.patch, today: "2026-05-08", logged: ["2026-05-01"])

        XCTAssertEqual(store.currentStreak, 7)
        XCTAssertEqual(store.streakAfterCompletingToday, 8)

        store.markTodayAsTaken()

        XCTAssertEqual(store.currentStreak, 8)
    }

    func testDaysAfterAMissedChangeAreNotDoneUntilItIsLogged() throws {
        let store = try makeStore(.patch, today: "2026-05-11", logged: ["2026-05-01"])

        XCTAssertEqual(store.currentStreak, 0, "the missed change ended the streak")
        XCTAssertEqual(tone(store, "2026-05-08"), .missed)
        XCTAssertEqual(tone(store, "2026-05-09"), .plain, "nothing says a patch is on")
        XCTAssertEqual(tone(store, "2026-05-11"), .plain)
        XCTAssertEqual(doneChip(store), 7)
        XCTAssertEqual(store.shakeWeek(after: store.todayLog).streak, 1)

        store.logCatchUp()

        XCTAssertEqual(store.currentStreak, 1, "the streak starts over on the day it was logged late")
        XCTAssertEqual(tone(store, "2026-05-08"), .missed, "the change itself stays missed")
        XCTAssertEqual(tone(store, "2026-05-10"), .plain, "the days before the late log stay uncoloured")
        XCTAssertEqual(tone(store, "2026-05-11"), .done)
    }

    func testTheNextLoggedChangeStartsTheStreakAgain() throws {
        let store = try makeStore(.patch, today: "2026-05-16", logged: ["2026-05-01", "2026-05-15"])

        XCTAssertEqual(tone(store, "2026-05-14"), .plain, "patch 2 was never logged")
        XCTAssertEqual(tone(store, "2026-05-16"), .done)
        XCTAssertEqual(store.currentStreak, 2, "the change on the 15th and today")
    }

    func testAChangeCannotBeMarkedAsABreak() throws {
        let store = try makeStore(.patch, today: "2026-05-12", logged: ["2026-05-01", "2026-05-08"])

        XCTAssertFalse(store.correctPastDay(on: day("2026-05-08"), to: .breakDay), "a patch is on or it is not")
        XCTAssertEqual(store.currentStreak, 12)
    }

    func testCorrectingAChangeToMissedAndBackMovesItsWeek() throws {
        let store = try makeStore(.patch, today: "2026-05-12", logged: ["2026-05-01", "2026-05-08"])

        XCTAssertTrue(store.correctPastDay(on: day("2026-05-08"), to: .unlogged))

        XCTAssertEqual(tone(store, "2026-05-10"), .plain)
        XCTAssertEqual(store.currentStreak, 0)

        XCTAssertTrue(store.correctPastDay(on: day("2026-05-08"), to: .taken))

        XCTAssertEqual(tone(store, "2026-05-10"), .done, "correcting the change brings its week back")
        XCTAssertEqual(store.currentStreak, 12)
    }

    func testThePatchFreeWeekKeepsTheStreakWithoutAddingToIt() throws {
        let store = try makeStore(
            .patch,
            today: "2026-05-25",
            logged: ["2026-05-01", "2026-05-08", "2026-05-15", "2026-05-22"]
        )

        XCTAssertEqual(store.currentStreak, 22, "21 days worn and the removal")
        XCTAssertEqual(tone(store, "2026-05-24"), .breakPast)
    }

    func testACycleThatEndedWithNoNewOneIsNotDone() throws {
        let store = try makeStore(
            .patch,
            today: "2026-06-02",
            logged: ["2026-05-01", "2026-05-08", "2026-05-15", "2026-05-22"]
        )

        XCTAssertTrue(store.isRefillDue)
        XCTAssertEqual(tone(store, "2026-06-02"), .faint, "no new cycle was started, so today is not a worn day")
        XCTAssertEqual(store.currentStreak, 0)
    }

    func testEveryWornRingDayCounts() throws {
        let store = try makeStore(.ring, today: "2026-05-12", logged: ["2026-05-01"])

        XCTAssertEqual(store.currentStreak, 12)
        XCTAssertEqual(doneChip(store), 12)
        XCTAssertEqual(store.completedTaskStreak, 1)
    }

    func testARingNeverLoggedInIsNotWorn() throws {
        let store = try makeStore(.ring, today: "2026-05-12")

        XCTAssertEqual(store.currentStreak, 0)
        XCTAssertEqual(tone(store, "2026-05-01"), .missed)
        XCTAssertEqual(tone(store, "2026-05-06"), .plain)
        XCTAssertEqual(doneChip(store), 0)
    }

    func testTheRingFreeWeekAndTheNewRingCarryTheStreak() throws {
        let store = try makeStore(.ring, today: "2026-05-29", logged: ["2026-05-01", "2026-05-22"])

        XCTAssertEqual(store.currentStreak, 22)
        XCTAssertEqual(store.streakAfterCompletingToday, 23)

        store.markTodayAsTaken()

        XCTAssertEqual(store.currentStreak, 23, "the streak crosses into the new cycle")
    }

    func testAMethodSwitchStartsTheStreakOnItsFirstWornDay() throws {
        let store = try makeStore(.pill, today: "2026-05-12")
        store.resetAndStartFresh(
            method: .patch,
            regimen: .twentyOneSeven,
            customRegimen: nil,
            cycleDay: 4,
            anchorDay: store.anchorDay(for: .taken)
        )

        XCTAssertEqual(store.currentStreak, 1, "today is worn; the days before Pillie are pale green and uncounted")
        XCTAssertEqual(tone(store, "2026-05-11"), .doneBefore)
        XCTAssertEqual(tone(store, "2026-05-12"), .done)
        XCTAssertEqual(doneChip(store), 1, "the chip skips the pale days too")
    }
}
