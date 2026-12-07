//
//  TrialEndExtendReminder.swift
//  Pillie
//
//  The extend offer is no longer sold. People who already accepted it were
//  promised a reminder two days before the free week charges. That request
//  stays scheduled until the free week is no longer going to renew.
//

import Foundation

enum TrialEndExtendReminder {
    static let identifier = "pillie_trial_end_extend_renewal"

    /// Keep the pending day-5 warning only while `annual.extend` is still in
    /// its free week and set to renew, and the warning itself is still ahead.
    /// A missing fire date counts as still ahead: the request is the promise,
    /// and a rebuild must not cancel it just because the date could not be read.
    static func shouldKeep(
        isActive: Bool,
        productID: String?,
        willRenew: Bool,
        isTrial: Bool,
        fireDate: Date?,
        now: Date
    ) -> Bool {
        guard isActive, willRenew, isTrial,
              productID == SubscriptionManager.extendAnnualProductID
        else { return false }
        guard let fireDate else { return true }
        return fireDate > now
    }
}
