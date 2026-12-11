import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The garden 60 days of check-ins grow, shown once in onboarding. It is a fixed picture: the
/// same every time, never saved, and never her garden.
enum GardenDemoSample {
    struct Planting: Equatable {
        let pot: Int
        let kind: PlantKind
        /// The check-in day it went in, 1 to `days`.
        let day: Int
    }

    static let days = 60
    static let shelves = 4
    /// In thumb reach on the bottom shelf. The first-touch hint rings its flower.
    static let sunflowerPot = 1
    /// The shelf the step-closer hint rings.
    static let shelfAsked = 1

    /// Bottom shelf first. The upper shelves went in later, so they are younger and emptier.
    static let plantings: [Planting] = [
        Planting(pot: 0, kind: .daffodil, day: 6),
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
    /// What the seed menu offers, for "72 kinds to grow".
    static var kindCount: Int { PlantKind.allCases.count }

    /// The wall on day 60.
    static var garden: Garden { growing { stage(of: $0) } }
    /// Hers: the same wall with nothing planted. Only its bottom shelf is open to her.
    static var yours: Garden { Garden(showing: shelves, plants: [:]) }

    /// One stage a day of water after the day it went in, until it is grown.
    static func stage(of planting: Planting) -> Int {
        min(max(days - planting.day, 0), GardenPlant.Stage.grown.rawValue)
    }

    static func planting(in pot: Int) -> Planting? {
        plantings.first { $0.pot == pot }
    }

    /// Each planting at the stage `stage` gives it, or left out for nil.
    static func growing(stage: (Planting) -> Int?) -> Garden {
        var plants: [Int: GardenPlant] = [:]
        for planting in plantings {
            guard let waterings = stage(planting) else { continue }
            let day = dayOne.advanced(by: planting.day - 1, calendar: calendar)
            var plant = GardenPlant(kind: planting.kind, plantedOn: day)
            for _ in 0..<max(waterings, 0) { _ = plant.water(on: day) }
            plants[planting.pot] = plant
        }
        return Garden(showing: shelves, plants: plants)
    }

    /// The planted pot a finger at `point`, in the scene, is among the leaves of.
    static func pot(at point: CGPoint, in layout: GardenLayout, garden: Garden) -> Int? {
        let reach = layout.potSize.width * 0.9
        let height = layout.rowHeight * 0.95
        let touched = garden.plants.keys.filter { pot in
            let soil = layout.soilPoint(pot)
            let frame = layout.potFrame(pot)
            return abs(point.x - soil.x) < reach && point.y > soil.y - height && point.y < frame.maxY
        }
        return touched.min { abs(point.x - layout.soilPoint($0).x) < abs(point.x - layout.soilPoint($1).x) }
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
