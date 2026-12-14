import Foundation

/// What the seed menu's footer offers for the picked plant, in the board's order (`picker`): a
/// full wall first, then no seeds at all, then not enough.
enum SeedOffer: Equatable {
    case plant(PlantKind)
    case short(PlantKind, missing: Int)
    case noSeeds
    case wallFull(canOpenShelf: Bool)

    init(_ garden: Garden, picked: PlantKind) {
        let missing = picked.row.price - garden.seeds
        if !garden.hasEmptyPot {
            self = .wallFull(canOpenShelf: garden.nextShelf != nil)
        } else if garden.seeds <= 0 {
            self = .noSeeds
        } else if missing > 0 {
            self = .short(picked, missing: missing)
        } else {
            self = .plant(picked)
        }
    }
}

/// Where planting stands on the Garden screen. One value, so the menu, the carried packet and the
/// "Planted" line can never be on screen together.
enum GardenPlanting: Equatable {
    case idle
    /// The seed menu is open. Opened for a pot, by VoiceOver's Plant here, what she picks goes
    /// straight into it.
    case choosing(for: Int?)
    /// The packet waits in the tray, or is under her finger.
    case carrying(PlantKind)
    /// Just planted: the tray says so and the pot shows what it cost.
    case planted(pot: Int, price: Int)

    var carried: PlantKind? {
        if case .carrying(let kind) = self { kind } else { nil }
    }

    var isChoosing: Bool {
        if case .choosing = self { true } else { false }
    }
}

/// The plants the seed menu lists, in the plant table's order: the ones a batch has drawn.
struct SeedCatalog: Equatable {
    let plants: [PlantKind]

    /// The tabs that have a plant, in the table's order.
    var groups: [PlantGroup] {
        PlantGroup.allCases.filter { group in plants.contains { $0.row.group == group } }
    }

    func plants(in group: PlantGroup) -> [PlantKind] {
        plants.filter { $0.row.group == group }
    }

    /// The plant the menu opens on: the first she can afford in the first tab that has one, else
    /// the very first plant.
    func opening(for garden: Garden) -> PlantKind? {
        groups.lazy.compactMap { group in plants(in: group).first(where: garden.canAfford) }.first ?? plants.first
    }

    /// The plant a tab opens on: its first she can afford, else its first.
    func first(in group: PlantGroup, for garden: Garden) -> PlantKind? {
        let list = plants(in: group)
        return list.first(where: garden.canAfford) ?? list.first
    }
}
