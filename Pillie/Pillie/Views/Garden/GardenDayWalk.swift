import Foundation

extension GardenDay {
    /// The days after `after` from a streak walk, oldest first. `walk` is newest first from
    /// today. With no `after`, only today comes back: a new garden starts counting now.
    static func days(
        from walk: some Sequence<StreakWalkDay>,
        carried: Int,
        after: DayStamp?,
        today: DayStamp,
        calendar: Calendar = .current
    ) -> [GardenDay] {
        let cutoff = after ?? today.advanced(by: -1, calendar: calendar)
        var newestFirst: [(day: DayStamp, verdict: StreakVerdict)] = []
        var run = carried
        for step in walk {
            if step.isBeforeReset { break }
            let day = DayStamp(step.date, calendar: calendar)
            newestFirst.append((day, step.verdict))
            if day <= cutoff, step.verdict.endsRun {
                run = 0
                break
            }
        }
        var days: [GardenDay] = []
        for step in newestFirst.reversed() {
            switch step.verdict {
            case .counts: run += 1
            case .neutral, .covered: break
            case .missed, .unrecorded: run = 0
            }
            if step.day > cutoff {
                days.append(GardenDay(day: step.day, kind: Kind(step.verdict), streak: run))
            }
        }
        return days
    }
}

private extension GardenDay.Kind {
    /// A day from before Pillie tracked the pack ends the run but was never missed, so it rests.
    /// A bridged day is still a missed dose: the garden must see it the same as an uncovered one.
    init(_ verdict: StreakVerdict) {
        switch verdict {
        case .counts: self = .onTrack
        case .missed, .covered: self = .missed
        case .neutral, .unrecorded: self = .rest
        }
    }
}

private extension StreakVerdict {
    var endsRun: Bool {
        switch self {
        case .missed, .unrecorded: true
        case .counts, .neutral, .covered: false
        }
    }
}
