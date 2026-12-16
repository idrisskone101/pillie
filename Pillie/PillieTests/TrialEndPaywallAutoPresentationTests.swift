//
//  TrialEndPaywallAutoPresentationTests.swift
//  PillieTests
//
//  Value-type unit tests for the Trial-End Paywall's exactly-once auto-present
//  decision (issue #169 / ADR 0007): shown on the first launch at-or-after
//  Reverse Trial expiry, never auto-repeated after dismissal — the Protection
//  Off card is the way back. Mirrors TrialExpiredEventTests.
//

import XCTest

@testable import Pillie

final class TrialEndPaywallAutoPresentationTests: XCTestCase {
    func testPlusAccessEndingTriggersPaywallReevaluation() {
        XCTAssertTrue(TrialEndPaywallAutoPresentation.shouldReevaluate(
            previousPlusAccess: true,
            currentPlusAccess: false
        ))
        XCTAssertFalse(TrialEndPaywallAutoPresentation.shouldReevaluate(
            previousPlusAccess: false,
            currentPlusAccess: true
        ))
    }

    /// A grandfathered install whose trial ran out while the app was closed: the free
    /// Lifetime gift is handed out once the splash clears, so no priced paywall comes first.
    func testADueEarlyGiftHoldsThePaywallBack() {
        let now = Date()
        let grantDate = Calendar.current.date(byAdding: .day, value: -16, to: now)!
        func presents(earlyGiftIsDue: Bool) -> Bool {
            TrialEndPaywallAutoPresentation.shouldPresent(
                state: PlusAccessState(hasEntitlement: false, trialGrantDate: grantDate),
                terms: .legacy,
                termsCohort: .preCutover,
                entitlementResolved: true,
                configurationResolved: true,
                alreadyShown: false,
                earlyGiftIsDue: earlyGiftIsDue,
                calendar: .current,
                now: now
            )
        }

        XCTAssertFalse(presents(earlyGiftIsDue: true))
        XCTAssertTrue(presents(earlyGiftIsDue: false))
    }

    func testAWallWithNoCloseLetsOutOncePlusTurnsOnElsewhere() {
        let wall = HonestPaywallMoment.trialEnded(.hardPaywall).chrome
        XCTAssertTrue(wall.letsOutOnPlus(hasEntitlement: true, isBusy: false, showsSuccess: false))
        XCTAssertFalse(wall.letsOutOnPlus(hasEntitlement: false, isBusy: false, showsSuccess: false))
        // Its own purchase or restore shows its own success screen.
        XCTAssertFalse(wall.letsOutOnPlus(hasEntitlement: true, isBusy: true, showsSuccess: false))
        XCTAssertFalse(wall.letsOutOnPlus(hasEntitlement: true, isBusy: false, showsSuccess: true))
        // A paywall with a close button stays as it is.
        XCTAssertFalse(HonestPaywallMoment.duringTrial.chrome.letsOutOnPlus(hasEntitlement: true, isBusy: false, showsSuccess: false))
    }

    func testKillSwitchPresentsLegacySurfaceAfterHardWallWasShown() {
        let now = Date()
        let grantDate = Calendar.current.date(byAdding: .day, value: -16, to: now)!

        XCTAssertTrue(TrialEndPaywallAutoPresentation.shouldPresent(
            state: PlusAccessState(hasEntitlement: false, trialGrantDate: grantDate),
            terms: .legacy,
            termsCohort: .postCutover,
            entitlementResolved: true,
            configurationResolved: true,
            alreadyShown: true,
            calendar: .current,
            now: now
        ))
        XCTAssertFalse(TrialEndPaywallAutoPresentation.shouldPresent(
            state: PlusAccessState(hasEntitlement: false, trialGrantDate: grantDate),
            terms: .legacy,
            termsCohort: .postCutover,
            entitlementResolved: true,
            configurationResolved: true,
            alreadyShown: true,
            rollbackAlreadyShown: true,
            calendar: .current,
            now: now
        ))
    }


    private var calendar: Calendar = {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "Europe/Paris")!
        return cal
    }()

    private func date(
        _ year: Int, _ month: Int, _ day: Int,
        _ hour: Int = 12, _ minute: Int = 0
    ) -> Date {
        calendar.date(from: DateComponents(
            year: year, month: month, day: day, hour: hour, minute: minute
        ))!
    }

    // Granted 2026-06-21 → expiry 2026-07-06 00:00.
    private func state(hasEntitlement: Bool = false, granted: Bool = true) -> PlusAccessState {
        PlusAccessState(
            hasEntitlement: hasEntitlement,
            trialGrantDate: granted ? date(2026, 6, 21, 10, 0) : nil
        )
    }

    private var firstExpiredMorning: Date { date(2026, 7, 6, 9, 0) }

    func testPresentsOnFirstOpenAtOrAfterExpiry() {
        XCTAssertTrue(TrialEndPaywallAutoPresentation.shouldPresent(
            state: state(),
            entitlementResolved: true,
            alreadyShown: false,
            calendar: calendar,
            now: firstExpiredMorning
        ))
    }

    func testNeverAutoRepeatsOnceShown() {
        XCTAssertFalse(TrialEndPaywallAutoPresentation.shouldPresent(
            state: state(),
            entitlementResolved: true,
            alreadyShown: true,
            calendar: calendar,
            now: firstExpiredMorning
        ))
    }

    func testHardPaywallPresentsEvenWhenLegacySheetWasAlreadyShown() {
        XCTAssertTrue(TrialEndPaywallAutoPresentation.shouldPresent(
            state: state(),
            terms: .hardPaywall,
            entitlementResolved: true,
            configurationResolved: true,
            alreadyShown: true,
            calendar: calendar,
            now: firstExpiredMorning
        ))
    }

    func testDefersWhileEntitlementIsUnresolved() {
        // `hasEntitlement` starts false before RevenueCat resolves — deciding
        // early would misread a mid-trial converter as expired (#167 seam).
        XCTAssertFalse(TrialEndPaywallAutoPresentation.shouldPresent(
            state: state(),
            entitlementResolved: false,
            alreadyShown: false,
            calendar: calendar,
            now: firstExpiredMorning
        ))
    }

    func testNothingWhileTrialIsActive() {
        XCTAssertFalse(TrialEndPaywallAutoPresentation.shouldPresent(
            state: state(),
            entitlementResolved: true,
            alreadyShown: false,
            calendar: calendar,
            now: date(2026, 7, 5, 9, 0)
        ))
    }

    func testNothingForEntitledUsersAndUngrantedInstalls() {
        XCTAssertFalse(TrialEndPaywallAutoPresentation.shouldPresent(
            state: state(hasEntitlement: true),
            entitlementResolved: true,
            alreadyShown: false,
            calendar: calendar,
            now: firstExpiredMorning
        ))
        XCTAssertFalse(TrialEndPaywallAutoPresentation.shouldPresent(
            state: state(granted: false),
            entitlementResolved: true,
            alreadyShown: false,
            calendar: calendar,
            now: firstExpiredMorning
        ))
    }
}
