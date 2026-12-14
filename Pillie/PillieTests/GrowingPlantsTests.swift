#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// Which gardens a trial message may name, built from the same links `pillie://debug/garden` reads.
struct GrowingPlantsTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let today = DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9)) ?? .distantPast, calendar: calendar)

    private static func garden(_ query: String) throws -> Garden {
        let url = try #require(URL(string: "pillie://debug/garden?" + query))
        guard case .sample(let sample) = GardenDebugLink(url) else {
            Issue.record("not a sample: \(query)")
            return Garden()
        }
        return sample.garden(today: today)
    }

    @Test("A locked garden after the trial still names its three living plants")
    func lockedGardenCounts() throws {
        let garden = try Self.garden("days=9&plus=off")
        #expect(garden.isLocked)
        #expect(GrowingPlants(garden: garden, switchIsOn: true)?.count == 3)
    }

    @Test("A seed in the soil is a living plant")
    func seedInTheSoilCounts() throws {
        let garden = try Self.garden("days=1")
        #expect(garden.plants.values.allSatisfy { $0.isUnderground })
        #expect(GrowingPlants(garden: garden, switchIsOn: true)?.count == 1)
    }

    @Test("The garden switch off names nothing")
    func switchOff() throws {
        let garden = try Self.garden("days=9")
        #expect(!garden.plants.isEmpty)
        #expect(GrowingPlants(garden: garden, switchIsOn: false) == nil)
    }

    @Test("A hidden garden names nothing")
    func hidden() throws {
        let garden = try Self.garden("days=9&hidden=1")
        #expect(!garden.plants.isEmpty)
        #expect(GrowingPlants(garden: garden, switchIsOn: true) == nil)
    }

    @Test("Dead plants only name nothing")
    func deadPlantsOnly() throws {
        let garden = try Self.garden("days=12&missed=4")
        try #require(!garden.plants.isEmpty)
        #expect(garden.plants.values.allSatisfy { $0.isDead })
        #expect(GrowingPlants(garden: garden, switchIsOn: true) == nil)
    }

    @Test("A garden with nothing planted names nothing")
    func nothingPlanted() throws {
        let garden = try Self.garden("days=0")
        #expect(GrowingPlants(garden: garden, switchIsOn: true) == nil)
    }
}
#endif
