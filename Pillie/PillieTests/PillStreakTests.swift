//
//  PillStreakTests.swift
//  PillieTests
//

import XCTest
import SwiftData
@testable import Pillie

/// Pill streak, History tone and done chip agree: hormone pills count, sugar pills
/// and pill-free days neither add nor end the run, pills before Pillie are pale, and
/// a new pack type or pill number keeps the run.
@MainActor
final class PillStreakTests: XCTestCase {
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

    private func days(_ from: Int, through last: Int) -> [String] {
        (from...last).map { String(format: "2026-05-%02d", $0) }
    }

    /// A pack started on 1 May; noon is past the 8:00 AM reminder.
    private func makeStore(
        _ regimen: PillPack.PillRegimenPreset = .twentyOneSeven,
        today: String,
        logged: [String] = []
    ) throws -> PillStore {
        let made = try InMemoryStoreFactory.makeStore(
            now: InMemoryStoreFactory.localDate(today, hour: 12),
            method: .pill,
            regimen: regimen,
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

    func testSugarPillsNeitherAddToNorEndTheStreak() throws {
        let store = try makeStore(today: "2026-05-25", logged: days(1, through: 21))

        XCTAssertEqual(store.currentStreak, 21)
        XCTAssertEqual(store.streakAfterCompletingToday, 21, "logging a sugar pill adds nothing")
        XCTAssertEqual(tone(store, "2026-05-23"), .breakPast)
        XCTAssertEqual(doneChip(store), 21)
    }

    func testALoggedSugarPillStaysLavender() throws {
        let store = try makeStore(today: "2026-05-25", logged: days(1, through: 23))

        XCTAssertEqual(tone(store, "2026-05-23"), .breakPast, "green is for doses that count")

        store.markTodayAsTaken()

        XCTAssertEqual(tone(store, "2026-05-25"), .breakAhead)
        XCTAssertEqual(store.currentStreak, 21)
        XCTAssertEqual(doneChip(store), 21)
    }

    func testAHormonePillIsTakenOrMissedNeverABreak() throws {
        let store = try makeStore(today: "2026-05-12", logged: days(1, through: 4) + days(6, through: 11))

        XCTAssertFalse(store.correctPastDay(on: day("2026-05-05"), to: .breakDay), "a break would bridge the miss")
        XCTAssertEqual(store.currentStreak, 6)
    }

    func testPillFreeDaysKeepTheStreak() throws {
        let store = try makeStore(.twentyOneOnly, today: "2026-05-25", logged: days(1, through: 21))

        XCTAssertEqual(store.currentStreak, 21)
        XCTAssertEqual(tone(store, "2026-05-23"), .breakPast)
    }

    func testAMissedPillEndsTheStreakUntilItIsCorrected() throws {
        let store = try makeStore(today: "2026-05-12", logged: days(1, through: 4) + days(6, through: 11))

        XCTAssertEqual(store.currentStreak, 6)
        XCTAssertEqual(tone(store, "2026-05-05"), .missed)
        XCTAssertEqual(doneChip(store), 10)

        XCTAssertTrue(store.correctPastDay(on: day("2026-05-05"), to: .taken))

        XCTAssertEqual(store.currentStreak, 11)
        XCTAssertEqual(doneChip(store), 11)
    }

    func testANewPackStartedOnTimeCarriesTheStreak() throws {
        let store = try makeStore(.everyDay, today: "2026-05-29", logged: days(1, through: 28))

        store.startNewPack()
        store.markTodayAsTaken()

        XCTAssertEqual(store.currentStreak, 29)
    }

    func testAMidPackStartIsPaleAndUncounted() throws {
        let store = try makeStore(today: "2026-05-12")
        store.resetAndStartFresh(
            method: .pill,
            regimen: .twentyOneSeven,
            customRegimen: nil,
            cycleDay: 9,
            anchorDay: store.anchorDay(for: nil)
        )

        XCTAssertEqual(tone(store, "2026-05-11"), .doneBefore)
        XCTAssertEqual(store.currentStreak, 0)
        XCTAssertEqual(doneChip(store), 0, "pills taken before Pillie are not check-ins")

        store.markTodayAsTaken()

        XCTAssertEqual(store.currentStreak, 1)
        XCTAssertEqual(doneChip(store), 1)
    }

    func testANewPillNumberKeepsTheStreak() throws {
        let store = try makeStore(today: "2026-05-12", logged: days(1, through: 11))

        store.resetAndStartFresh(
            method: .pill,
            regimen: .twentyOneSeven,
            customRegimen: nil,
            cycleDay: 9,
            anchorDay: store.anchorDay(for: nil)
        )

        XCTAssertEqual(store.currentStreak, 11)
        XCTAssertEqual(store.completedTaskStreak, 11)

        store.markTodayAsTaken()

        XCTAssertEqual(store.currentStreak, 12)
    }

    func testANewPackTypeKeepsTheStreak() throws {
        let store = try makeStore(today: "2026-05-12", logged: days(1, through: 11))

        store.resetAndStartFresh(
            method: .pill,
            regimen: .twentyFourFour,
            customRegimen: nil,
            cycleDay: 1,
            anchorDay: store.anchorDay(for: nil)
        )
        store.markTodayAsTaken()

        XCTAssertEqual(store.currentStreak, 12)
    }

    func testTheCarriedStreakEndsAtTheNextMiss() throws {
        let store = try makeStore(today: "2026-05-12", logged: days(1, through: 11))
        store.updateCycleDay(5)

        XCTAssertEqual(store.currentStreak, 11)

        PillieClock.setFixedNowForTesting(InMemoryStoreFactory.localDate("2026-05-14", hour: 12))

        XCTAssertEqual(store.currentStreak, 0, "pills 5 and 6 were never taken")
    }

    func testAMissBeforeTheChangeIsNotCarried() throws {
        let store = try makeStore(today: "2026-05-12", logged: days(1, through: 10))

        store.resetAndStartFresh(
            method: .pill,
            regimen: .twentyOneSeven,
            customRegimen: nil,
            cycleDay: 12,
            anchorDay: store.anchorDay(for: nil)
        )
        store.markTodayAsTaken()

        XCTAssertEqual(store.currentStreak, 1)
    }
}
