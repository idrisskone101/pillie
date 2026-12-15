//
//  GrowingPlantsFixture.swift
//  PillieTests
//

import Foundation

@testable import Pillie

extension GrowingPlants {
    /// `count` seeds in the soil of a garden that is on and shown.
    static func sown(_ count: Int) -> GrowingPlants? {
        GrowingPlants(garden: .sown(count), switchIsOn: true)
    }
}

extension PaywallGardenSnapshot {
    /// A garden that is on and shown, with `count` seeds in the soil.
    static func sown(_ count: Int, streak: Int = 0) -> PaywallGardenSnapshot {
        PaywallGardenSnapshot(garden: .sown(count), streak: streak, switchIsOn: true)
    }
}

extension Garden {
    static func sown(_ count: Int) -> Garden {
        let day = DayStamp(Date(timeIntervalSince1970: 0))
        let pots = (0..<count).map { ($0, GardenPlant(kind: .daisy, plantedOn: day)) }
        return Garden(showing: count / Garden.potsPerShelf + 1, plants: Dictionary(uniqueKeysWithValues: pots))
    }
}
