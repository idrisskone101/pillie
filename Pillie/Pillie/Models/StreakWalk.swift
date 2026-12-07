import Foundation

/// How one calendar day stands in the streak, read walking back from today.
enum StreakVerdict: Equatable {
    /// Taken, or a patch or ring day she is known to be wearing: adds one.
    case counts
    /// A break, a skipped day, or a wearing day after a missed put-on: neither adds nor ends.
    case neutral
    /// A dose that went unlogged: the run ends here.
    case missed
    /// A dose day from before Pillie tracked the pack: the run ends here, with nothing missed.
    case unrecorded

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

/// One calendar day of the walk, newest first. The walk stops where the routine began.
struct StreakWalkDay: Equatable {
    let date: Date
    let verdict: StreakVerdict
    /// Before `streakResetDate`: a run that reaches it goes on with the carried count.
    let isBeforeReset: Bool
}

enum StreakWalk {
    /// The run ending on the walk's first day.
    static func streak(of days: some Sequence<StreakWalkDay>, carried: Int) -> Int {
        var streak = 0
        for day in days {
            if day.isBeforeReset { return streak + carried }
            switch day.verdict {
            case .counts: streak += 1
            case .neutral: continue
            case .missed, .unrecorded: return streak
            }
        }
        return streak + carried
    }
}
