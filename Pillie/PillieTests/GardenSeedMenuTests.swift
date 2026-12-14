#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// The seed menu's rules, one test per row under "Seeds" in the garden's edge-case table that is a
/// rule and not a picture. Pure values only, so `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenSeedMenuTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let catalog = SeedCatalog(plants: PlantKind.allCases)

    private static func day(_ number: Int) -> DayStamp {
        DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: number)) ?? .distantPast, calendar: calendar)
    }

    private static func link(_ query: String) throws -> GardenDebugLink {
        GardenDebugLink(try #require(URL(string: "pillie://debug/garden?" + query)))
    }

    /// The garden a `pillie://debug/garden` link shows on December 28, and where planting starts.
    private static func sample(_ query: String) throws -> (garden: Garden, planting: GardenPlanting) {
        guard case .sample(let sample) = try link(query) else {
            Issue.record("not a sample: \(query)")
            return (Garden(), .idle)
        }
        return (sample.garden(today: day(28)), sample.planting)
    }

    @Test("Not enough seeds for a plant: the button says how many are missing")
    func notEnoughSeeds() throws {
        let garden = try Self.sample("seeds=13&shelves=2&planted=3").garden
        #expect(SeedOffer(garden, picked: .sunflower) == .short(.sunflower, missing: 7))
        #expect(SeedOffer(garden, picked: .daffodil) == .plant(.daffodil))
        #expect(SeedOffer(garden, picked: .daisy) == .plant(.daisy))
    }

    @Test("No seeds at all: the menu says where seeds come from")
    func noSeedsAtAll() throws {
        let garden = try Self.sample("seeds=0").garden
        #expect(SeedOffer(garden, picked: .daisy) == .noSeeds)
        #expect(SeedOffer(garden, picked: .sunflower) == .noSeeds)
    }

    @Test("Every pot full: says why, before seeds, on any shelf count")
    func everyPotFull() throws {
        let wholeWall = try Self.sample("full=1&seeds=31").garden
        #expect(SeedOffer(wholeWall, picked: .thyme) == .wallFull(canOpenShelf: false))
        let poor = try Self.sample("full=1&seeds=0").garden
        #expect(SeedOffer(poor, picked: .sunflower) == .wallFull(canOpenShelf: false))
        let oneShelf = try Self.sample("days=0&planted=5").garden
        #expect(oneShelf.hasEmptyPot == false)
        #expect(SeedOffer(oneShelf, picked: .daisy) == .wallFull(canOpenShelf: true))
    }

    @Test("Every pot full: nothing is spent")
    func everyPotFullSpendsNothing() throws {
        var garden = try Self.sample("full=1&seeds=31").garden
        let before = garden
        let planted = garden.plant(.daisy, in: 4)
        #expect(planted == [])
        #expect(garden == before)
        #expect(garden.seeds == 31)
    }

    @Test("Packet dropped on a taken pot, or off the shelf: nothing is spent")
    func droppedOnATakenPotOrOffTheShelf() throws {
        var garden = try Self.sample("seeds=13&shelves=2&planted=3").garden
        let before = garden
        #expect(garden.plant(.daffodil, in: 0) == [])
        #expect(garden.plant(.daffodil, in: 10) == [])
        #expect(garden.plant(.daffodil, in: -1) == [])
        #expect(garden == before)
        #expect(garden.seeds == 13)
    }

    @Test("Planting spends exactly the price")
    func plantingSpendsThePrice() throws {
        var garden = try Self.sample("seeds=13&shelves=2&planted=3").garden
        #expect(garden.plants[4] == nil)
        let planted = garden.plant(.daffodil, in: 4)
        #expect(planted == [.planted(pot: 4, kind: .daffodil, price: 10)])
        #expect(garden.seeds == 3)
        #expect(garden.plants[4]?.kind == .daffodil)
        #expect(garden.plants[4]?.stage == .planted)
        #expect(SeedOffer(garden, picked: .daffodil) == .short(.daffodil, missing: 7))
    }

    @Test("Planting while the garden is wilting: the seed waits and does not dry")
    func plantingWhileWilting() throws {
        var garden = try Self.sample("days=12&missed=2&seeds=10").garden
        #expect(garden.plants[0]?.condition == .wilting)
        let empty = try #require((0..<garden.potCount).first { garden.plants[$0] == nil })
        #expect(garden.plant(.tomato, in: empty) == [.planted(pot: empty, kind: .tomato, price: 10)])
        #expect(garden.seeds == 0)
        let today = Self.day(28)
        garden.settle([GardenDay(day: today.advanced(by: 1), kind: .missed, streak: 0)], today: today.advanced(by: 2))
        #expect(garden.plants[0]?.condition == .dried)
        #expect(garden.plants[empty]?.condition == .fresh)
        #expect(garden.plants[empty]?.stage == .planted)
    }

    @Test("Planting while the garden is resting: allowed")
    func plantingWhileResting() throws {
        var garden = try Self.sample("days=21&rest=7&seeds=5").garden
        let empty = try #require((0..<garden.potCount).first { garden.plants[$0] == nil })
        #expect(garden.plant(.daisy, in: empty) == [.planted(pot: empty, kind: .daisy, price: 5)])
        #expect(garden.seeds == 0)
    }

    @Test("The menu opens on the first plant she can afford")
    func menuOpensOnAnAffordablePlant() throws {
        let thirteen = try Self.sample("seeds=13").garden
        #expect(Self.catalog.opening(for: thirteen) == .daisy)
        #expect(Self.catalog.first(in: .food, for: thirteen) == .tomato)
        #expect(Self.catalog.first(in: .herbs, for: thirteen) == .basil)
        let broke = try Self.sample("seeds=0").garden
        #expect(Self.catalog.opening(for: broke) == .daisy)
        #expect(Self.catalog.first(in: .food, for: broke) == .tomato)
        let drawnSoFar = SeedCatalog(plants: [.sunflower, .carrot, .basil])
        #expect(drawnSoFar.opening(for: try Self.sample("seeds=5").garden) == .carrot)
        #expect(drawnSoFar.groups == [.flowers, .food, .herbs])
        #expect(SeedCatalog(plants: [.daisy, .basil]).groups == [.flowers, .herbs])
    }

    @Test("Debug link: the seed menu and a carried packet")
    func debugLinkPlanting() throws {
        #expect(try Self.sample("seeds=13&menu=1").planting == .choosing(for: nil))
        #expect(try Self.sample("seeds=13&carry=daffodil").planting == .carrying(.daffodil))
        #expect(try Self.sample("carry=daffodil&menu=1").planting == .carrying(.daffodil))
        #expect(try Self.sample("carry=weed").planting == .idle)
        #expect(try Self.sample("seeds=13").planting == .idle)
        #expect(try Self.sample("seeds=13&carry=daffodil").garden.seeds == 13)
    }
}
#endif
