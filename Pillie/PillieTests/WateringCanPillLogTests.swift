//
//  WateringCanPillLogTests.swift
//  PillieTests
//

import XCTest
import SwiftData
@testable import Pillie

/// ENG-281: the garden's `coveredDays` only ever feeds the streak. Buying a can must never
/// touch the pill log, `scheduleSnapshot`, or the day's own `.missed` status.
@MainActor
final class WateringCanPillLogTests: XCTestCase {
    override func tearDown() {
        InMemoryStoreFactory.resetClockAndDefaults()
        super.tearDown()
    }

    func testCoveringAMissedDayNeverTouchesTheLogOrItsStatus() throws {
        let today = InMemoryStoreFactory.fixedDate("2026-05-26")
        let startDate = InMemoryStoreFactory.fixedDate("2026-05-20")
        let fixture = try InMemoryStoreFactory.makeStore(now: today, startDate: startDate)
        let store = fixture.store

        for offset in [0, 1, 2, 4, 5] {
            store.markActionAsTaken(on: InMemoryStoreFactory.fixedDate("2026-05-\(20 + offset)"))
        }
        let missedDay = InMemoryStoreFactory.fixedDate("2026-05-23")
        XCTAssertEqual(store.scheduleSnapshot(for: missedDay)?.status, .missed)
        XCTAssertEqual(store.currentStreak, 2)

        let before = try capture(fixture.pack, missedDay: missedDay, store: store)

        // A real can, bought the way the garden actually offers one.
        var garden = Garden()
        let missedStamp = DayStamp(missedDay)
        for streak in 1...5 {
            let day = missedStamp.advanced(by: streak - 6)
            garden.settle([GardenDay(day: day, kind: .onTrack, streak: streak)], today: day)
        }
        garden.settle([GardenDay(day: missedStamp, kind: .missed, streak: 0)], today: DayStamp(today))
        XCTAssertFalse(garden.buyCan().isEmpty)
        XCTAssertEqual(garden.coveredDays, [missedStamp])

        store.canCoveredDays = garden.coveredDays

        let after = try capture(fixture.pack, missedDay: missedDay, store: store)
        XCTAssertEqual(before, after)
        XCTAssertEqual(store.scheduleSnapshot(for: missedDay)?.status, .missed)
        XCTAssertEqual(store.currentStreak, 5)
    }

    private struct LogSnapshot: Equatable {
        let days: Data
        let snapshotStatus: PillDay.Status?
        let snapshotActionType: PillDay.ActionType?
    }

    /// `PillDay` is a SwiftData model, not `Codable`: this mirrors the stored fields a
    /// watering can must never change.
    private struct CodableDay: Codable, Equatable {
        let date: Date
        let status: PillDay.Status
        let actionType: PillDay.ActionType
        let takenAt: Date?
    }

    private func capture(_ pack: PillPack, missedDay: Date, store: PillStore) throws -> LogSnapshot {
        let encodableDays = pack.days
            .sorted { $0.date < $1.date }
            .map { CodableDay(date: $0.date, status: $0.status, actionType: $0.actionType, takenAt: $0.takenAt) }
        let snapshot = store.scheduleSnapshot(for: missedDay)
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        return LogSnapshot(
            days: try encoder.encode(encodableDays),
            snapshotStatus: snapshot?.status,
            snapshotActionType: snapshot?.actionType
        )
    }
}
