import Foundation

/// Kept apart from `StreakWalk.swift`, which the Linux garden rules build without the app.
extension StreakVerdict {
    /// `isFirstDay` is the day the walk starts on, which may still be open.
    init(_ snapshot: PillScheduleSnapshot, isFirstDay: Bool, countingFirstAsTaken: Bool) {
        // A patch or ring day with nothing to do counts while it is worn, today
        // included. A day after a missed or skipped put-on is neutral: the miss
        // itself ends the streak.
        if snapshot.isPassiveActive {
            self = snapshot.isWornDay ? .counts : .neutral
        } else if isFirstDay, snapshot.status == .upcoming {
            self = countingFirstAsTaken && snapshot.countsTowardAdherence ? .counts : .neutral
        } else if !snapshot.countsTowardAdherence {
            // Days with nothing to take, and a user-declared skip.
            self = .neutral
        } else {
            self = switch snapshot.status {
            case .taken: .counts
            case .noData: .unrecorded
            default: .missed
            }
        }
    }
}
