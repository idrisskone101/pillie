import Foundation

/// The garden 60 days of check-ins grow, played once in onboarding. It is a fixed picture: the
/// same every time, never saved, and never her garden. Day 0 is her practice check-in, which
/// plants the seed in her first pot.
enum GardenDemoSample {
    struct Planting: Equatable {
        let pot: Int
        let kind: PlantKind
        /// The check-in day it went in, 0 to `days`.
        let day: Int
    }

    static let days = 60
    /// The wall is sized for this many shelves from the first screen, so nothing moves when they open.
    static let shelves = 4

    /// Bottom shelf first. The upper shelves open later, so they are younger and emptier.
    static let plantings: [Planting] = [
        Planting(pot: 0, kind: .daffodil, day: 0),
        Planting(pot: 1, kind: .sunflower, day: 41),
        Planting(pot: 2, kind: .rose, day: 12),
        Planting(pot: 3, kind: .daisy, day: 3),
        Planting(pot: 4, kind: .geranium, day: 18),
        Planting(pot: 5, kind: .tulip, day: 24),
        Planting(pot: 6, kind: .pea, day: 33),
        Planting(pot: 7, kind: .basil, day: 29),
        Planting(pot: 8, kind: .poppy, day: 38),
        Planting(pot: 9, kind: .strawberry, day: 44),
        Planting(pot: 10, kind: .lavender, day: 57),
        Planting(pot: 11, kind: .corn, day: 57),
        Planting(pot: 12, kind: .radish, day: 58),
        Planting(pot: 13, kind: .chili, day: 57),
        Planting(pot: 14, kind: .dill, day: 58),
        Planting(pot: 16, kind: .mint, day: 59),
        Planting(pot: 17, kind: .carrot, day: 59),
        Planting(pot: 18, kind: .chamomile, day: 58),
    ]

    static var plantCount: Int { plantings.count }

    /// The wall on day 60.
    static var grown: Garden { garden(on: days) }

    /// The wall after `day` days of check-ins in a row: the shelves the streak has opened, and each
    /// planting a stage further for every day since it went in, until it is grown. Nothing shows
    /// before the day it was planted.
    static func garden(on day: Int) -> Garden {
        var plants: [Int: GardenPlant] = [:]
        for planting in plantings {
            guard let waterings = stage(of: planting, on: day) else { continue }
            let planted = dayOne.advanced(by: planting.day - 1, calendar: calendar)
            var plant = GardenPlant(kind: planting.kind, plantedOn: planted)
            for _ in 0..<waterings { _ = plant.water(on: planted) }
            plants[planting.pot] = plant
        }
        return Garden(showing: shelvesOpen(on: day), plants: plants)
    }

    static func stage(of planting: Planting, on day: Int) -> Int? {
        guard day >= planting.day else { return nil }
        return min(day - planting.day, GardenPlant.Stage.grown.rawValue)
    }

    /// The garden's own rule: a shelf opens on the day the streak reaches its unlock.
    static func shelvesOpen(on day: Int) -> Int {
        min(1 + GardenShelf.unlocks.filter { $0.streak <= day }.count, shelves)
    }

    private static let calendar: Calendar = {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = TimeZone(identifier: "UTC") ?? .current
        return calendar
    }()

    private static var dayOne: DayStamp {
        DayStamp(Date(timeIntervalSince1970: 0), calendar: calendar)
    }
}
