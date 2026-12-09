import Foundation

/// One calendar day as the garden sees it: what kind of day it was and the run that ends on it.
struct GardenDay: Equatable {
    enum Kind: String, Codable {
        case onTrack, missed, rest
    }

    let day: DayStamp
    let kind: Kind
    /// The run ending on this day, as the streak counts it.
    let streak: Int
}

struct GardenPlant: Codable, Equatable {
    enum Stage: Int, Codable, Comparable, CaseIterable {
        case planted, sprout, leaves, budding, grown

        static func < (lhs: Stage, rhs: Stage) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    enum Condition: Int, Codable, Comparable, CaseIterable {
        case fresh, thirsty, wilting, dried, dead

        static func < (lhs: Condition, rhs: Condition) -> Bool { lhs.rawValue < rhs.rawValue }
    }

    /// The last water a plant took, kept so a day taken back can take its water back too.
    struct Watering: Codable, Equatable {
        enum Effect: String, Codable {
            case grew, recovered, none
        }

        let day: DayStamp
        let effect: Effect
    }

    let kind: PlantKind
    let plantedOn: DayStamp
    private(set) var stage = Stage.planted
    private(set) var condition = Condition.fresh
    private(set) var watered: Watering?

    init(kind: PlantKind, plantedOn: DayStamp) {
        self.kind = kind
        self.plantedOn = plantedOn
    }

    /// Seeds and bulbs wait in the soil until their first water. They do not dry and they
    /// survive the day the wall dies.
    var isUnderground: Bool { stage == .planted }
    var isDead: Bool { condition == .dead }
    var isDry: Bool { condition > .fresh && !isDead }

    /// A dry plant drinks itself one step fresher first. Only a fresh plant grows.
    mutating func water(on day: DayStamp) -> Watering.Effect {
        let effect: Watering.Effect
        if isDry {
            condition = condition.step(-1)
            effect = .recovered
        } else if stage < .grown {
            stage = stage.step(1)
            effect = .grew
        } else {
            effect = .none
        }
        watered = Watering(day: day, effect: effect)
        return effect
    }

    mutating func takeWaterBack() -> Watering.Effect? {
        guard let effect = watered?.effect else { return nil }
        switch effect {
        case .grew: stage = stage.step(-1)
        case .recovered: condition = condition.step(1)
        case .none: break
        }
        watered = nil
        return effect
    }

    /// One step drier, stopping at dried. False when nothing changed.
    mutating func dry() -> Bool {
        guard condition < .dried else { return false }
        condition = condition.step(1)
        return true
    }

    mutating func recover() -> Bool {
        guard isDry else { return false }
        condition = condition.step(-1)
        return true
    }

    mutating func die() {
        condition = .dead
    }

    mutating func revive() {
        condition = .dried
    }
}

/// What one call did to the garden, in the order it happened, for the screens to play back.
enum GardenChange: Equatable {
    enum SeedReason: Equatable { case day, seventhDay, corrected }
    enum TakeBackReason: Equatable { case undone, corrected }
    enum WaterSource: Equatable { case poured, soakedIn, itself }
    enum DryReason: Equatable { case missedDay, corrected, undone }
    enum RecoverReason: Equatable { case poured, soakedIn, itself, boughtCan, corrected }
    enum ShelfKey: Equatable { case streak, seeds(Int) }

    case seedsPaid(Int, reason: SeedReason)
    case seedsTakenBack(Int, reason: TakeBackReason)
    case canFilled
    /// `pots` is sorted.
    case watered(pots: [Int], by: WaterSource)
    case waterTakenBack(pots: [Int])
    case grew(pot: Int, kind: PlantKind, to: GardenPlant.Stage)
    case dried(plants: Int, by: DryReason)
    case recovered(plants: Int, by: RecoverReason)
    case wallDied(plants: Int)
    /// Dead plants a corrected log brought back, as dried.
    case revived(plants: Int)
    /// `shelf` counts from 1, the shelf every garden starts with.
    case shelfOpened(shelf: Int, by: ShelfKey)
    case planted(pot: Int, kind: PlantKind, price: Int)
    case removed(pot: Int, kind: PlantKind, wasDead: Bool)
    case canBought(covering: DayStamp)
}

/// Cans for sale, one for each missed day in the current run that no can has covered yet. The
/// next can covers the oldest. Each costs `Garden.canPrice`. Whether they keep the streak is the
/// streak's to say: the garden's ledger starts on its first day and cannot see the whole run.
struct CanOffer: Equatable {
    /// Oldest first, never empty.
    let days: [DayStamp]

    var day: DayStamp { days[0] }
    var missedDays: Int { days.count }
}

/// The next shelf, for the sheet behind its outline: when the streak opens it, and what it costs now.
struct ShelfOffer: Equatable, Identifiable {
    /// Counted from 1, the shelf every garden starts with.
    let shelf: Int
    let unlock: GardenShelf.Unlock
    /// Days in a row still to go, at least 1: a shelf the streak has reached is already open.
    let daysLeft: Int
    /// Seeds held.
    let seeds: Int

    var id: Int { shelf }
    /// Seeds still to earn before it can be bought. 0 when it can.
    var missing: Int { max(0, unlock.seeds - seeds) }
}

/// One plant and the water in the can: still waiting for it, or had it.
enum GardenThirst: Equatable {
    case waiting, watered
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
        let seeds: Int
    }

    /// What opens each shelf after the first: a streak reached, or seeds paid early.
    static let unlocks = [
        Unlock(streak: 7, seeds: 15),
        Unlock(streak: 14, seeds: 25),
        Unlock(streak: 30, seeds: 40),
        Unlock(streak: 60, seeds: 60),
        Unlock(streak: 100, seeds: 85),
    ]
}

/// A calendar day as year, month and day, so a saved garden reads the same in any time zone.
/// Saved as one number, 20261209.
struct DayStamp: Codable, Comparable, Hashable {
    private let value: Int

    init(_ date: Date, calendar: Calendar = .current) {
        let parts = calendar.dateComponents([.year, .month, .day], from: date)
        value = (parts.year ?? 0) * 10_000 + (parts.month ?? 0) * 100 + (parts.day ?? 0)
    }

    init(from decoder: Decoder) throws {
        value = try decoder.singleValueContainer().decode(Int.self)
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        try container.encode(value)
    }

    static func < (lhs: DayStamp, rhs: DayStamp) -> Bool { lhs.value < rhs.value }

    func advanced(by days: Int, calendar: Calendar = .current) -> DayStamp {
        let parts = DateComponents(year: value / 10_000, month: value / 100 % 100, day: value % 100 + days)
        return calendar.date(from: parts).map { DayStamp($0, calendar: calendar) } ?? self
    }

    /// Whole days from this day to `other`, negative when `other` is earlier.
    func days(to other: DayStamp, calendar: Calendar = .current) -> Int {
        func date(_ stamp: DayStamp) -> Date? {
            calendar.date(from: DateComponents(year: stamp.value / 10_000, month: stamp.value / 100 % 100, day: stamp.value % 100))
        }
        guard let from = date(self), let to = date(other) else { return 0 }
        return calendar.dateComponents([.day], from: from, to: to).day ?? 0
    }
}

private extension RawRepresentable where RawValue == Int, Self: CaseIterable {
    /// The case `by` steps along, held at the first and last case.
    func step(_ by: Int) -> Self {
        Self(rawValue: rawValue + by) ?? self
    }
}
