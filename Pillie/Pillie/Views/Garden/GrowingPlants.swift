import Foundation

/// The living plants a trial message names. Exists only for a garden that is on, shown and has
/// one. A locked garden counts: it is the garden a trial leaves behind.
struct GrowingPlants: Hashable {
    let count: Int

    init?(garden: Garden, switchIsOn: Bool = GardenSwitch.isOn) {
        let access = GardenAccess(switchIsOn: switchIsOn, isHidden: garden.isHidden, hasPlus: !garden.isLocked)
        let alive = garden.plantsAlive
        guard access != .off, alive > 0 else { return nil }
        count = alive
    }
}
