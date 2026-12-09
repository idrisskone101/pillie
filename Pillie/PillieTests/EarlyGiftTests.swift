//
//  EarlyGiftTests.swift
//  PillieTests
//
//  ADR 0008, 2026-12-08: early users are gifted lifetime Pillie Plus.
//

import Foundation
import Testing

@testable import Pillie

private var paris: Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: "Europe/Paris")!
    return calendar
}

private func date(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 12, _ minute: Int = 0) -> Date {
    paris.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

/// Handed out Tuesday, November 17, 2026 at 18:30: the last waiting day is
/// Thursday, December 17, and the gift becomes the wall at midnight into
/// December 18.
private let gift = EarlyGift(startedAt: date(2026, 11, 17, 18, 30))

struct EarlyGiftPhaseTests {
    @Test func `The start day has 30 days left and the last waiting day none`() {
        #expect(gift.phase(now: date(2026, 11, 17, 18, 30), calendar: paris) == .waiting(daysLeft: 30))
        #expect(gift.phase(now: date(2026, 11, 27, 9), calendar: paris) == .waiting(daysLeft: 20))
        #expect(gift.phase(now: date(2026, 12, 17, 23, 59), calendar: paris) == .waiting(daysLeft: 0))
    }

    @Test func `It is required from local midnight after the last waiting day`() {
        #expect(gift.phase(now: date(2026, 12, 18, 0, 0), calendar: paris) == .required)
        #expect(gift.phase(now: date(2027, 6, 1), calendar: paris) == .required)
    }

    @Test func `Last waiting day and required moment are local midnights`() {
        #expect(gift.lastWaitingDay(calendar: paris) == date(2026, 12, 17, 0, 0))
        #expect(gift.requiredAt(calendar: paris) == date(2026, 12, 18, 0, 0))
    }

    @Test func `A clock set before the start still reads 30 days`() {
        #expect(gift.phase(now: date(2026, 11, 16), calendar: paris) == .waiting(daysLeft: 30))
    }
}

struct EarlyGiftCodeTests {
    @Test func `Letters and digits make a code`() {
        #expect(EarlyGiftCode("EARLY2026")?.rawValue == "EARLY2026")
        #expect(EarlyGiftCode(offeringMetadata: ["early_gift_code": "Pillie7"])?.rawValue == "Pillie7")
    }

    @Test func `Missing, empty, or anything else is no gift`() {
        #expect(EarlyGiftCode(nil) == nil)
        #expect(EarlyGiftCode("") == nil)
        #expect(EarlyGiftCode("EARLY 2026") == nil)
        #expect(EarlyGiftCode("EARLY-2026") == nil)
        #expect(EarlyGiftCode("CODE&id=1") == nil)
        #expect(EarlyGiftCode("ÉARLY") == nil)
        #expect(EarlyGiftCode(offeringMetadata: [:]) == nil)
        #expect(EarlyGiftCode(offeringMetadata: ["early_gift_code": 42]) == nil)
    }

    @Test func `The code opens Apple's redemption page for Pillie`() {
        #expect(EarlyGiftCode("EARLY2026")?.redemptionURL.absoluteString
            == "https://apps.apple.com/redeem?ctx=offercodes&id=6759352439&code=EARLY2026")
    }
}

struct EarlyGiftStartTests {
    private func state(
        cohort: TrialTermsCohort = .preCutover,
        alreadyStarted: Bool = false,
        onboarded: Bool = true,
        entitlementResolved: Bool = true,
        configurationResolved: Bool = true,
        hardPaywallEnabled: Bool = true,
        hasGiftCode: Bool = true,
        hasPlusAccess: Bool = false
    ) -> EarlyGiftStart.State {
        EarlyGiftStart.State(
            termsCohort: cohort,
            alreadyStarted: alreadyStarted,
            isOnboardingComplete: onboarded,
            isEntitlementResolved: entitlementResolved,
            isConfigurationResolved: configurationResolved,
            hardPaywallEnabled: hardPaywallEnabled,
            hasGiftCode: hasGiftCode,
            hasPlusAccess: hasPlusAccess
        )
    }

    @Test func `A resolved, onboarded, non-paying grandfathered install with a code starts`() {
        #expect(EarlyGiftStart.evaluate(state()) == .start)
    }

    @Test func `Every guard suppresses with its own reason`() {
        #expect(EarlyGiftStart.evaluate(state(cohort: .postCutover)) == .suppressed(.postCutoverInstall))
        #expect(EarlyGiftStart.evaluate(state(alreadyStarted: true)) == .suppressed(.alreadyStarted))
        #expect(EarlyGiftStart.evaluate(state(onboarded: false)) == .suppressed(.stillOnboarding))
        #expect(EarlyGiftStart.evaluate(state(entitlementResolved: false)) == .suppressed(.entitlementUnresolved))
        #expect(EarlyGiftStart.evaluate(state(configurationResolved: false)) == .suppressed(.configurationUnresolved))
        #expect(EarlyGiftStart.evaluate(state(hardPaywallEnabled: false)) == .suppressed(.hardPaywallDisabled))
        #expect(EarlyGiftStart.evaluate(state(hasGiftCode: false)) == .suppressed(.noGiftCode))
        #expect(EarlyGiftStart.evaluate(state(hasPlusAccess: true)) == .suppressed(.hasPlusAccess))
    }
}

struct EarlyGiftClaimTests {
    @Test func `Claiming waits on Apple, then the entitlement decides`() {
        let redeeming = EarlyGiftClaim.idle.next(.claimTapped)
        #expect(redeeming == .redeeming)
        #expect(redeeming.next(.redemptionEnded(entitled: true)) == .claimed)
        #expect(redeeming.next(.redemptionEnded(entitled: false)) == .idle)
    }

    @Test func `An entitlement that turns on at any point is the claim`() {
        #expect(EarlyGiftClaim.idle.next(.entitlementActivated) == .claimed)
        #expect(EarlyGiftClaim.redeeming.next(.entitlementActivated) == .claimed)
    }

    @Test func `A claim never goes back, and stray events change nothing`() {
        #expect(EarlyGiftClaim.claimed.next(.redemptionEnded(entitled: false)) == .claimed)
        #expect(EarlyGiftClaim.claimed.next(.claimTapped) == .claimed)
        #expect(EarlyGiftClaim.idle.next(.redemptionEnded(entitled: false)) == .idle)
        #expect(EarlyGiftClaim.redeeming.next(.claimTapped) == .redeeming)
    }
}
