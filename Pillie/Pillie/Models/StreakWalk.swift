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
    /// A missed dose a watering can covered, inside a run short enough to bridge: neither
    /// adds nor ends. `bridged(_:covered:)` is the only place this is produced.
    case covered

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
            case .neutral, .covered: continue
            case .missed, .unrecorded: return streak
            }
        }
        return streak + carried
    }

    /// A run of one or two missed days, every one covered, neither adds to the streak nor
    /// ends it: `.missed` days in it read back as `.covered`. Three or more never bridge,
    /// however many are covered, and one covered day beside one that is not bridges neither.
    static let longestBridge = 2

    /// `days` is newest first. Stays lazy with the smallest lookahead a run needs: at most
    /// `longestBridge` missed days plus the day that ends the run.
    static func bridged(
        _ days: some Sequence<StreakWalkDay>,
        covered: Set<DayStamp>,
        calendar: Calendar = .current
    ) -> some Sequence<StreakWalkDay> {
        BridgedStreakWalk(base: days, covered: covered, calendar: calendar)
    }
}

/// `StreakWalk.bridged(_:covered:)`'s lazy pass. `covered.isEmpty` short-circuits to the
/// base walk untouched, so an empty garden never changes a verdict.
private struct BridgedStreakWalk<Base: Sequence>: Sequence where Base.Element == StreakWalkDay {
    let base: Base
    let covered: Set<DayStamp>
    let calendar: Calendar

    func makeIterator() -> Iterator {
        Iterator(base: base.makeIterator(), covered: covered, calendar: calendar)
    }

    struct Iterator: IteratorProtocol {
        var base: Base.Iterator
        let covered: Set<DayStamp>
        let calendar: Calendar
        /// Days already resolved, waiting to be handed out in order.
        var buffer: [StreakWalkDay] = []
        /// A run already failed to bridge once: later missed days in it stop trying.
        var isRunBroken = false

        mutating func next() -> StreakWalkDay? {
            if !buffer.isEmpty { return buffer.removeFirst() }
            guard let day = base.next() else { return nil }
            guard !covered.isEmpty else { return day }
            if day.isBeforeReset {
                isRunBroken = false
                return day
            }
            switch day.verdict {
            case .counts, .unrecorded:
                isRunBroken = false
                return day
            case .neutral, .covered:
                return day
            case .missed:
                return resolveRun(startingAt: day)
            }
        }

        /// `day` is an uncarried `.missed` day. Tries to buffer it and whatever follows into
        /// a bridgeable run; on success the buffered misses read back as `.covered`.
        private mutating func resolveRun(startingAt day: StreakWalkDay) -> StreakWalkDay {
            guard !isRunBroken, covered.contains(DayStamp(day.date, calendar: calendar)) else {
                isRunBroken = true
                return day
            }
            var pending = [day]
            // The day ending the run on `isBeforeReset` is appended before its own verdict is
            // ever checked against `covered`, so only dates that passed that check are
            // eligible to be rewritten below.
            var verifiedMissed: Set<Date> = [day.date]
            var missedCount = 1
            var failed = false
            runLoop: while let next = base.next() {
                pending.append(next)
                if next.isBeforeReset { break runLoop }
                switch next.verdict {
                case .counts, .unrecorded:
                    break runLoop
                case .neutral, .covered:
                    continue runLoop
                case .missed:
                    missedCount += 1
                    let stillShort = missedCount <= StreakWalk.longestBridge
                    let stillCovered = covered.contains(DayStamp(next.date, calendar: calendar))
                    guard stillShort, stillCovered else {
                        failed = true
                        break runLoop
                    }
                    verifiedMissed.insert(next.date)
                }
            }
            if failed {
                isRunBroken = true
            } else {
                for index in pending.indices where verifiedMissed.contains(pending[index].date) {
                    pending[index] = StreakWalkDay(
                        date: pending[index].date,
                        verdict: .covered,
                        isBeforeReset: pending[index].isBeforeReset
                    )
                }
            }
            buffer = pending
            return buffer.removeFirst()
        }
    }
}
