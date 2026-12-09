//
//  GardenAccessPlusAccessTests.swift
//  PillieTests
//
//  GardenAccess fed from Plus Access (ENG-304): an active trial or an entitlement opens the
//  garden, neither locks it. `PlusAccessState` needs the app target, so this stays out of
//  `scripts/garden-rules` (see `GardenAccessTests.swift` for the pure cases).
//

import Foundation
import Testing

@testable import Pillie

struct GardenAccessPlusAccessTests {
    private var calendar: Calendar {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
        return calendar
    }

    /// 2026-07-20 12:00 Paris.
    private var now: Date {
        calendar.date(from: DateComponents(year: 2026, month: 7, day: 20, hour: 12))!
    }

    /// Granted 2026-07-10 → active at `now` (day 10 of 14).
    private var activeGrant: Date {
        calendar.date(from: DateComponents(year: 2026, month: 7, day: 10, hour: 9))!
    }

    /// Granted 2026-05-01 → long expired at `now`.
    private var expiredGrant: Date {
        calendar.date(from: DateComponents(year: 2026, month: 5, day: 1, hour: 9))!
    }

    private func access(entitlement: Bool, grant: Date?) -> GardenAccess {
        let hasPlus = PlusAccessState(hasEntitlement: entitlement, trialGrantDate: grant)
            .hasPlusAccess(calendar: calendar, now: now)
        return GardenAccess(switchIsOn: true, isHidden: false, hasPlus: hasPlus)
    }

    @Test("An active trial opens the garden")
    func activeTrialOpens() {
        #expect(access(entitlement: false, grant: activeGrant) == .open)
    }

    @Test("An entitlement alone opens the garden")
    func entitlementOpens() {
        #expect(access(entitlement: true, grant: nil) == .open)
    }

    @Test("Neither an entitlement nor an active trial locks the garden")
    func neitherLocks() {
        #expect(access(entitlement: false, grant: expiredGrant) == .locked)
        #expect(access(entitlement: false, grant: nil) == .locked)
    }
}
