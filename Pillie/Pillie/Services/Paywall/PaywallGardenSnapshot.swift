//
//  PaywallGardenSnapshot.swift
//  Pillie
//

/// Her garden as a paywall names and draws it.
struct PaywallGardenSnapshot {
    /// A paywall may name the garden, even with nothing growing in it.
    let isOn: Bool
    let growing: GrowingPlants?
    /// Up to three plants for a small picture.
    let finest: [GardenPlant]
    /// Her days in a row, shown beside the plants.
    let streak: Int

    static let off = PaywallGardenSnapshot(garden: nil, streak: 0, switchIsOn: false)

    init(garden: Garden?, streak: Int, switchIsOn: Bool = GardenSwitch.isOn) {
        isOn = switchIsOn
        growing = garden.flatMap { GrowingPlants(garden: $0, switchIsOn: switchIsOn) }
        finest = growing == nil ? [] : garden?.finestPlants(3) ?? []
        self.streak = streak
    }
}
