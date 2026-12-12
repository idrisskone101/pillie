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

    /// The day the wall rests on while she reads the seed screen, and never goes back under: her
    /// seed is up and in its first leaves, tall enough to see on a wall this small.
    static let firstLeaves = 2

    /// Bottom shelf first. A plant goes in every few days, so only a few grow at once, and the
    /// last is in by day 42, so the wall has stopped growing when the count reaches 60.
    static let plantings: [Planting] = [
        Planting(pot: 0, kind: .daffodil, day: 0),
        Planting(pot: 1, kind: .sunflower, day: 20),
        Planting(pot: 2, kind: .rose, day: 6),
        Planting(pot: 3, kind: .daisy, day: 3),
        Planting(pot: 4, kind: .geranium, day: 10),
        Planting(pot: 5, kind: .tulip, day: 8),
        Planting(pot: 6, kind: .pea, day: 17),
        Planting(pot: 7, kind: .basil, day: 13),
        Planting(pot: 8, kind: .poppy, day: 23),
        Planting(pot: 9, kind: .strawberry, day: 27),
        Planting(pot: 10, kind: .lavender, day: 15),
        Planting(pot: 11, kind: .corn, day: 19),
        Planting(pot: 12, kind: .radish, day: 29),
        Planting(pot: 13, kind: .chili, day: 25),
        Planting(pot: 14, kind: .dill, day: 34),
        Planting(pot: 16, kind: .mint, day: 32),
        Planting(pot: 17, kind: .carrot, day: 42),
        Planting(pot: 18, kind: .chamomile, day: 37),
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
