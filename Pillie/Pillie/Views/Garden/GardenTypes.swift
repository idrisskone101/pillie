import Foundation

/// The garden and its rules. Days come in from the streak walk, so nothing here reads a clock.
///
/// A day on track earns a seed and fills the can. Water poured on a plant grows it one stage,
/// or lifts one step of dryness first. A missed day dries every plant one step. A break day
/// changes nothing.
///
/// Saved as JSON. A field added later must decode when it is absent, or the saved garden is lost.
struct Garden: Codable, Equatable {
    static let potsPerShelf = 4
    static let starterSeeds = 5

    private(set) var seeds = Garden.starterSeeds
    private(set) var plants: [Int: GardenPlant] = [:]
    /// The day whose check-in filled the can. Nil is an empty can.
    private(set) var can: DayStamp?
    private(set) var settledThrough: DayStamp?
    private(set) var bestStreak = 0
    /// Shelves opened with seeds ahead of their streak, counted from shelf two.
    private(set) var shelvesBought = 0
    private var award: Award?

    /// What the newest settled day gave, kept so undoing that check-in takes it back.
    private struct Award: Codable, Equatable {
        let day: DayStamp
        let seeds: Int
        let settledBefore: DayStamp?
    }

    var shelves: Int {
        1 + max(GardenShelf.unlocks.prefix { bestStreak >= $0.streak }.count, shelvesBought)
    }

    var potCount: Int { shelves * Self.potsPerShelf }

    /// What opens the next shelf. Nil once every shelf is open.
    var nextShelf: GardenShelf.Unlock? {
        GardenShelf.unlocks.indices.contains(shelves - 1) ? GardenShelf.unlocks[shelves - 1] : nil
    }

    var water: GardenWaterLevel {
        guard can != nil else { return .empty }
        if plants.isEmpty { return .full }
        return plants.keys.contains(where: canWater) ? .full : .poured
    }

    func canAfford(_ species: PlantSpecies) -> Bool { seeds >= species.seedCost }

    func canPlant(_ species: PlantSpecies, in pot: Int) -> Bool {
        (0..<potCount).contains(pot) && plants[pot] == nil && canAfford(species)
    }

    func canWater(_ pot: Int) -> Bool {
        guard let can, let plant = plants[pot] else { return false }
        return plant.wateredFor != can
    }

    /// Folds in every day after the last one settled. `days` is oldest first and ends on
    /// `today`, which settles only once it counts. Returns the seeds this call earned.
    @discardableResult
    mutating func settle(_ days: [GardenDay], today: DayStamp) -> Int {
        takeBackAwardIfUndone(days, today: today)
        bestStreak = max(bestStreak, days.map(\.streak).max() ?? 0)
        var earned = 0
        for day in days where isUnsettled(day.day, today: today) {
            if day.day == today, day.verdict != .counts { break }
            pourLeftover(before: day.day)
            let settledBefore = settledThrough
            switch day.verdict {
            case .counts:
                let seedsForDay = day.streak > 0 && day.streak.isMultiple(of: 7) ? 4 : 1
                seeds += seedsForDay
                earned += seedsForDay
                can = day.day
                award = Award(day: day.day, seeds: seedsForDay, settledBefore: settledBefore)
            case .missed:
                for pot in plants.keys { plants[pot]?.dry() }
                can = nil
            case .neutral, .unrecorded:
                break
            }
            settledThrough = day.day
        }
        pourLeftover(before: today)
        return earned
    }

    @discardableResult
    mutating func plant(_ species: PlantSpecies, in pot: Int) -> Bool {
        guard canPlant(species, in: pot) else { return false }
        seeds -= species.seedCost
        plants[pot] = GardenPlant(species: species)
        return true
    }

    @discardableResult
    mutating func water(_ pot: Int) -> Bool {
        guard let can, canWater(pot) else { return false }
        plants[pot]?.water(for: can)
        return true
    }

    @discardableResult
    mutating func buyNextShelf() -> Bool {
        guard let price = nextShelf?.seeds, seeds >= price else { return false }
        seeds -= price
        shelvesBought = shelves
        return true
    }

    private func isUnsettled(_ day: DayStamp, today: DayStamp) -> Bool {
        guard let settledThrough else { return day >= today }
        return day > settledThrough
    }

    /// Water nobody poured reaches every plant overnight, so pouring is never a chore owed.
    private mutating func pourLeftover(before day: DayStamp) {
        guard let filled = can, filled < day else { return }
        for pot in plants.keys where canWater(pot) { plants[pot]?.water(for: filled) }
        can = nil
    }

    private mutating func takeBackAwardIfUndone(_ days: [GardenDay], today: DayStamp) {
        guard let given = award, given.day == today,
              days.last(where: { $0.day == today })?.verdict != .counts else { return }
        seeds = max(0, seeds - given.seeds)
        if can == today { can = nil }
        settledThrough = given.settledBefore
        award = nil
    }
}

struct GardenPlant: Codable, Equatable {
    static let fullyGrown = 4
    static let driest = 3

    let species: PlantSpecies
    /// 0 seed, 1 sprout, 2 leaves, 3 bud or growing, 4 bloom or ripe.
    private(set) var stage = 0
    /// 0 fresh, 1 thirsty, 2 wilting, 3 dried.
    private(set) var dryness = 0
    private(set) var wateredFor: DayStamp?

    init(species: PlantSpecies) {
        self.species = species
    }

    fileprivate mutating func water(for day: DayStamp) {
        wateredFor = day
        if dryness > 0 {
            dryness -= 1
        } else {
            stage = min(Self.fullyGrown, stage + 1)
        }
    }

    fileprivate mutating func dry() {
        dryness = min(Self.driest, dryness + 1)
    }
}

enum GardenWaterLevel: Equatable {
    /// No check-in has filled the can since it was last poured out.
    case empty
    case full
    /// Every plant has had today's water.
    case poured
}

enum GardenShelf {
    struct Unlock: Equatable {
        let streak: Int
        /// Nil when only the streak opens it.
        let seeds: Int?
    }

    /// What opens each shelf after the first: a streak reached, or seeds paid early.
    static let unlocks = [
        Unlock(streak: 7, seeds: 15),
        Unlock(streak: 14, seeds: 25),
        Unlock(streak: 30, seeds: 40),
        Unlock(streak: 60, seeds: 60),
        Unlock(streak: 100, seeds: nil),
    ]
}

/// One calendar day as the garden sees it: its verdict and the run that ends on it.
struct GardenDay: Equatable {
    let day: DayStamp
    let verdict: StreakVerdict
    let streak: Int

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
            case .neutral: break
            case .missed, .unrecorded: run = 0
            }
            if step.day > cutoff {
                days.append(GardenDay(day: step.day, verdict: step.verdict, streak: run))
            }
        }
        return days
    }
}

/// A calendar day as year, month and day, so a saved garden reads the same in any time zone.
struct DayStamp: Codable, Comparable, Hashable {
    private let value: Int

    init(_ date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        value = (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    static func < (lhs: DayStamp, rhs: DayStamp) -> Bool { lhs.value < rhs.value }

    func advanced(by days: Int, calendar: Calendar = .current) -> DayStamp {
        let parts = DateComponents(year: value / 10_000, month: value / 100 % 100, day: value % 100 + days)
        return calendar.date(from: parts).map { DayStamp($0, calendar: calendar) } ?? self
    }
}

extension PlantSpecies {
    var seedCost: Int {
        switch self {
        case .daisy: 5
        case .tomato: 10
        }
    }
}

private extension StreakVerdict {
    var endsRun: Bool {
        switch self {
        case .missed, .unrecorded: true
        case .counts, .neutral: false
        }
    }
}
