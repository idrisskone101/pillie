import Foundation

struct ShakeProgress: Equatable {
    let shakes: Int
    let total: Int

    init(shakes: Int, total: Int) {
        self.shakes = min(max(0, shakes), total)
        self.total = total
    }

    var isDone: Bool { shakes >= total }
    var isPastHalfway: Bool { shakes * 2 > total }
    var fraction: Double { Double(shakes) / Double(total) }

    /// The last shake's clip slice still plays before the reveal, so until then
    /// a finished count reads as the step before it.
    func shown(revealed: Bool) -> ShakeProgress {
        revealed ? self : ShakeProgress(shakes: min(shakes, total - 1), total: total)
    }

    var halftoneIndex: Int {
        if isDone { return 3 }
        if shakes == 0 { return 0 }
        return isPastHalfway ? 2 : 1
    }

    func headline(streak: ShakeStreak) -> ShakeHeadline {
        if isDone { return streak.week.heading }
        let kept = streak.isKept
        if shakes == 0 {
            return ShakeHeadline(key: kept ? "shake.streak.headline.start" : "today.action.shake")
        }
        if shakes == total - 1 {
            return kept
                ? ShakeHeadline(key: "shake.streak.headline.almost_count", number: streak.after)
                : ShakeHeadline(key: "shake.streak.headline.almost")
        }
        return kept
            ? ShakeHeadline(key: "shake.streak.headline.counting", number: streak.before)
            : ShakeHeadline(key: "shake.streak.headline.keep_going")
    }
}

struct ShakeHeadline: Equatable {
    let key: String
    var number: Int?

    func text(locale: Locale) -> String {
        guard let number else { return PillieLocalization.string(key, locale: locale) }
        return PillieLocalization.formatted(key, locale: locale, arguments: Int64(number))
    }
}

struct ShakeLoggedNote: Equatable {
    let key: String
    let pillNumber: Int?

    init(action: DoseScheduleAction, regimen: PackRegimen) {
        key = DueActionCopy.loggedKey(for: action)
        pillNumber = if action.type == .pillSugar {
            regimen.day(atIndex: action.cycleDay - 1).number - regimen.activeDays
        } else {
            action.method == .pill ? action.cycleDay : nil
        }
    }

    func text(loggedAt time: String, locale: Locale) -> String {
        guard let pillNumber else { return PillieLocalization.formatted(key, locale: locale, arguments: time) }
        return PillieLocalization.formatted(key, locale: locale, arguments: Int64(pillNumber), time)
    }
}

/// The streak the shake screen shows: the run before this check-in, and the week after it.
struct ShakeStreak: Equatable {
    let before: Int
    let week: ShakeWeek

    var after: Int { week.streak }
    var isKept: Bool { before > 0 && after > before }
    /// Nothing to show in the chip: no streak before, none after.
    var isEmpty: Bool { before == 0 && after == 0 }
}

/// The shake screen's ending (A3 · Week fills in): the last seven days with today on the
/// right, read from the same walk as the streak, so the band holds what the number counts.
struct ShakeWeek: Equatable {
    enum Mark: Equatable {
        case taken
        /// Checked in after its reminder, as the pack card's late tile.
        case takenLate
        case today
        /// A break or a skipped day: neither adds to the streak nor ends it.
        case rest
        case missed
        /// Before Pillie has a record of the day.
        case noRecord
    }

    struct Day: Equatable {
        let date: Date
        let mark: Mark
        /// Inside the band that wraps the run ending today.
        let inStreak: Bool
    }

    static let length = 7

    /// Oldest first; the last is today.
    let days: [Day]
    /// The run ending today once today is logged.
    let streak: Int

    var heading: ShakeHeadline {
        switch streak {
        case 0: ShakeHeadline(key: "global.action.done")
        case 1: ShakeHeadline(key: "shake.streak.day_one")
        default: ShakeHeadline(key: "shake.streak.days_in_a_row", number: streak)
        }
    }

    /// `walk` is newest first from today and stops where the routine began. Days before
    /// a reset carry on the run only when the reset carried one (`carried`).
    /// `restartsToday`: a late log, where the run starts over on today alone.
    init(
        walk: some Sequence<StreakWalkDay>,
        today: Date,
        streak: Int,
        carried: Int,
        restartsToday: Bool,
        isLate: (Date) -> Bool,
        calendar: Calendar = .current
    ) {
        var walked = Array(walk.prefix(Self.length)).makeIterator()
        var isRunOpen = true
        var newestFirst: [(date: Date, mark: Mark, inRun: Bool, counts: Bool)] = []
        for offset in 0..<Self.length {
            let date = calendar.date(byAdding: .day, value: -offset, to: calendar.startOfDay(for: today)) ?? today
            let mark: Mark
            var counts = false
            if let step = walked.next(), !(step.isBeforeReset && carried == 0) {
                switch step.verdict {
                case .counts:
                    mark = isLate(step.date) ? .takenLate : .taken
                    counts = true
                case .neutral:
                    mark = .rest
                case .missed:
                    mark = .missed
                    isRunOpen = false
                case .unrecorded:
                    mark = .noRecord
                    isRunOpen = false
                }
            } else {
                mark = .noRecord
                isRunOpen = false
            }
            newestFirst.append((date, offset == 0 ? .today : mark, isRunOpen, counts && isRunOpen))
            if offset == 0, restartsToday { isRunOpen = false }
        }

        // The band runs from the run's oldest counted day to today. Leading breaks join
        // it only when the run goes on past the week.
        var reachesPastTheWeek = streak > newestFirst.filter(\.counts).count
        days = newestFirst.reversed().map { day in
            reachesPastTheWeek = reachesPastTheWeek || day.counts
            return Day(date: day.date, mark: day.mark, inStreak: day.inRun && reachesPastTheWeek)
        }
        self.streak = streak
    }
}

struct StreakOdometerDigits: Equatable {
    struct Wheel: Equatable {
        let from: Character?
        let to: Character

        var rolls: Bool { from != to }
    }

    let wheels: [Wheel]

    init(from: Int, to: Int) {
        let old = Array(String(max(0, from)))
        let new = Array(String(max(0, to)))
        let padding = max(0, new.count - old.count)
        let alignedOld = Array(
            ([Character?](repeating: nil, count: padding) + old.map { Optional($0) }).suffix(new.count)
        )
        wheels = zip(alignedOld, new).map { Wheel(from: $0, to: $1) }
    }
}
