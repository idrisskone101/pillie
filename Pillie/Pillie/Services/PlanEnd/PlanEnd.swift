//  When a paid Pillie Plus plan stops (lapsed subscriber, Dec 15 2026): a
//  warning two days before, a note on the day, and a wall that says the plan
//  ended. No come-back series and no grace period.

import Foundation

/// The end of a paid plan: one set not to renew, or one already over. Nil
/// while the plan renews, for Lifetime, and for someone who never paid.
struct PlanEnd: Equatable {
    let endsAt: Date
}

extension PlanEnd {
    /// The one reading of RevenueCat's `pillie_plus` entitlement, active or not.
    init?(isActive: Bool, willRenew: Bool, expirationDate: Date?) {
        guard let expirationDate, !(isActive && willRenew) else { return nil }
        self.init(endsAt: expirationDate)
    }
}

/// What ended her Plus: the free trial or a plan she paid for. Whichever
/// ended last speaks, so a plan that outlasted the trial is named.
enum PlusEnding: Equatable {
    case trial
    case plan

    init(planEnd: PlanEnd?, trialExpiry: Date?) {
        guard let planEnd, trialExpiry.map({ planEnd.endsAt >= $0 }) ?? true else {
            self = .trial
            return
        }
        self = .plan
    }
}
