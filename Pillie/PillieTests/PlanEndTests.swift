//
//  PlanEndTests.swift
//  PillieTests
//
//  A paid plan that stops: how RevenueCat's entitlement reads as a plan end,
//  where the reminders stop, the two notices, and the wall's title. Value
//  types and a bare `PillPack` only, on a Toronto calendar.
//

import Foundation
import Testing

@testable import Pillie

struct PlanEndDerivationTests {
    private let expiry = Date(timeIntervalSince1970: 1_797_000_000)

    @Test func `The entitlement reads as a plan end only when it stops`() {
        func end(_ isActive: Bool, _ willRenew: Bool, _ expirationDate: Date?) -> Date? {
            PlanEnd(isActive: isActive, willRenew: willRenew, expirationDate: expirationDate)?.endsAt
        }

        #expect(end(true, true, expiry) == nil, "renews")
        #expect(end(true, false, expiry) == expiry, "renewal turned off")
        #expect(end(false, false, expiry) == expiry, "ended")
        #expect(end(false, true, expiry) == expiry, "ended in billing retry")
        #expect(end(true, false, nil) == nil, "Lifetime")
        #expect(end(true, true, nil) == nil, "no expiration")
        #expect(end(false, false, nil) == nil, "never paid")
    }

    @Test func `Whichever ended last names the ending`() {
        let trialExpiry = expiry
        let later = PlanEnd(endsAt: expiry.addingTimeInterval(86_400))
        let earlier = PlanEnd(endsAt: expiry.addingTimeInterval(-86_400))

        #expect(PlusEnding(planEnd: nil, trialExpiry: trialExpiry) == .trial)
        #expect(PlusEnding(planEnd: nil, trialExpiry: nil) == .trial)
        #expect(PlusEnding(planEnd: later, trialExpiry: nil) == .plan)
        #expect(PlusEnding(planEnd: later, trialExpiry: trialExpiry) == .plan)
        #expect(PlusEnding(planEnd: PlanEnd(endsAt: trialExpiry), trialExpiry: trialExpiry) == .plan)
        #expect(PlusEnding(planEnd: earlier, trialExpiry: trialExpiry) == .trial)
    }
}
