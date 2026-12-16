//
//  PlusAccessState.swift
//  Pillie
//

import Foundation

/// Plus Access (CONTEXT.md): the single gate every Pillie Plus feature checks.
/// A user has Plus Access iff they hold a Plus entitlement or an active
/// Reverse Trial — there is no per-feature trial gating. This value type is the
/// one place that predicate lives; `SubscriptionManager` evaluates it and every
/// feature reads the manager's `hasPlusAccess`.
struct PlusAccessState: Equatable {
    /// Whether RevenueCat reports the `pillie_plus` entitlement as active.
    var hasEntitlement: Bool
    /// The persisted Reverse Trial grant moment, if one was ever granted.
    var trialGrantDate: Date?
    /// The time zone the trial was granted in, when it was recorded.
    var trialGrantZone: String? = nil
    /// Pack rhythm the clock walks: a ledger-backed trial's saved snapshot,
    /// every calendar day on an install from ENG-242 on.
    var schedule: ActiveDaySchedule = .everyCalendarDay
    /// Days the trial counted under earlier pack rhythms; `schedule` counts the rest.
    var trialLivedDays: TrialLivedDays? = nil
    /// The trial_length_v1 length stored beside the grant.
    var trialLength: TrialLength = .fourteenDays
    /// When a paid plan stops, if it won't renew or already ended.
    var planEnd: PlanEnd? = nil

    /// The Reverse Trial clock every trial surface reads, if a trial was ever granted.
    var trialClock: ReverseTrialClock? {
        trialGrantDate.map {
            ReverseTrialClock(
                grantDate: $0,
                grantZone: trialGrantZone,
                schedule: schedule,
                lived: trialLivedDays,
                fullDays: trialLength.fullDays
            )
        }
    }

    /// Derived, never stored (ADR 0007): whether the Reverse Trial covers `now`.
    func trialActive(calendar: Calendar, now: Date) -> Bool {
        trialClock?.isActive(calendar: calendar, now: now) ?? false
    }

    /// The Plus Access predicate: entitlement || active trial.
    func hasPlusAccess(calendar: Calendar, now: Date) -> Bool {
        hasEntitlement || trialActive(calendar: calendar, now: now)
    }

    /// What the wall names once Plus is gone.
    func ending(calendar: Calendar) -> PlusEnding {
        PlusEnding(planEnd: planEnd, trialExpiry: trialClock?.expiryMoment(calendar: calendar))
    }
}
