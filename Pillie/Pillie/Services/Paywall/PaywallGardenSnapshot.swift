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

    static let off = PaywallGardenSnapshot(garden: nil, switchIsOn: false)

    init(garden: Garden?, switchIsOn: Bool = GardenSwitch.isOn) {
        isOn = switchIsOn
        growing = garden.flatMap { GrowingPlants(garden: $0, switchIsOn: switchIsOn) }
        finest = garden?.finestPlants(3) ?? []
    }
}
