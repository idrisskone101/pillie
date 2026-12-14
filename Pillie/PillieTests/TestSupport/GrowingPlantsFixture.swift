//
//  GrowingPlantsFixture.swift
//  PillieTests
//

import Foundation

@testable import Pillie

extension GrowingPlants {
    /// `count` seeds in the soil of a garden that is on and shown.
    static func sown(_ count: Int) -> GrowingPlants? {
        let day = DayStamp(Date(timeIntervalSince1970: 0))
        let pots = (0..<count).map { ($0, GardenPlant(kind: .daisy, plantedOn: day)) }
        return GrowingPlants(
            garden: Garden(showing: count / Garden.potsPerShelf + 1, plants: Dictionary(uniqueKeysWithValues: pots)),
            switchIsOn: true
        )
    }
}
