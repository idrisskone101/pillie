import Foundation

/// The living plants a trial message names. Exists only for a garden that is on, shown and has
/// one. A locked garden counts: it is the garden a trial leaves behind.
struct GrowingPlants: Hashable {
    let count: Int

    init?(garden: Garden, switchIsOn: Bool = GardenSwitch.isOn) {
        let alive = garden.plantsAlive
        guard GardenAccess(garden: garden, switchIsOn: switchIsOn) != .off, alive > 0 else { return nil }
        count = alive
    }
}

extension Garden {
    /// The living plants a small picture shows: the healthiest, then the furthest grown, then by pot.
    func finestPlants(_ count: Int) -> [GardenPlant] {
        plants.filter { !$0.value.isDead }
            .sorted {
                ($0.value.condition.rawValue, -$0.value.stage.rawValue, $0.key)
                    < ($1.value.condition.rawValue, -$1.value.stage.rawValue, $1.key)
            }
            .prefix(count)
            .map(\.value)
    }
}
