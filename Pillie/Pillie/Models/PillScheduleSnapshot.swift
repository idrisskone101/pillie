//
//  PillScheduleSnapshot.swift
//  Pillie
//

import Foundation

/// Read-only schedule snapshot used by UI surfaces that need synchronized
/// status/action rendering for the same day.
struct PillScheduleSnapshot {
    let date: Date
    let pack: PillPack
    let cycleDayIndex: Int
    let dueAction: DoseScheduleAction?
    let status: PillDay.Status?
    let actionType: PillDay.ActionType?
    /// A patch or ring wearing day after a put-on task that was missed or skipped,
    /// before any late log: nothing says the patch or ring is on, so the day is
    /// neither done nor missed.
    var isLapsedWear = false

    /// Whether this day has any schedule context (action, passive, or break).
    var hasScheduleContext: Bool {
        dueAction != nil
    }

    /// Whether this day requires explicit user action (check-in), a sugar pill
    /// included. Passive active days and no-pill break days do NOT require action.
    var isDue: Bool {
        guard let action = dueAction else { return false }
        return action.type.requiresUserAction
    }

    /// Whether this day is a passive "wearing" day with no user action needed.
    var isPassiveActive: Bool {
        dueAction?.type.isPassiveActive ?? false
    }

    /// Whether this day is a break/off-week day.
    var isBreak: Bool {
        dueAction?.isBreak ?? false
    }

    /// A patch or ring day with nothing to do that she is known to be wearing it:
    /// inside the cycle the pack models, after a put-on that was logged. These days
    /// are done in History and count toward the streak with no check-in.
    var isWornDay: Bool {
        guard isPassiveActive, !isLapsedWear,
              pack.elapsedCycleDays(on: date) < pack.cycleLength else { return false }
        return status == .taken || status == .upcoming
    }

    var countsTowardAdherence: Bool {
        (dueAction?.type.enforcesAdherence ?? false) && status != .breakDay
    }
}
