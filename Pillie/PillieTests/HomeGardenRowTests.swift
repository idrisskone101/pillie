#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// The Home card's row and the shelves it shows (ENG-297), state by state from the debug links.
/// Value types only, so `scripts/garden-rules/run.sh` runs this file on Linux.
struct HomeGardenRowTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let today = DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9)) ?? .distantPast, calendar: calendar)

    private static func sample(_ query: String) throws -> GardenDebugSample {
        let url = try #require(URL(string: "pillie://debug/garden?" + query))
        guard case .sample(let sample) = GardenDebugLink(url) else {
            Issue.record("not a sample: \(query)")
            return GardenDebugSample { _ in nil }
        }
        return sample
    }

    private static func row(_ query: String) throws -> HomeGardenRow {
        let sample = try sample(query)
        return HomeGardenRow(sample.garden(today: today), rest: sample.rest)
    }

    @Test("Before the pill: a grey can and no button")
    func beforeThePill() throws {
        let row = try Self.row("log=TTTR")
        #expect(row.hint == .canEmpty)
        #expect(row.picture == .can(hasWater: false))
        #expect(row.button == nil)
    }

    @Test("A full can counts the plants and offers Water")
    func canFull() throws {
        let row = try Self.row("days=9")
        #expect(row.hint == .plantsToGo(3))
        #expect(row.picture == .can(hasWater: true))
        #expect(row.button == .water)
    }

    @Test("Poured: a grey can and Open")
    func poured() throws {
        let row = try Self.row("days=9&water=poured")
        #expect(row.hint == .allWatered)
        #expect(row.picture == .can(hasWater: false))
        #expect(row.button == .open)
    }

    @Test("Missed days: the warning row and Open")
    func missedDays() throws {
        let row = try Self.row("days=12&missed=2")
        #expect(row.hint == .onSale(.trouble(.dry(.wilting, missedDays: 2), hasCan: true), missedDays: 2))
        #expect(row.hint.isWarning)
        #expect(row.picture == .can(hasWater: false))
        #expect(row.button == .open)
    }

    @Test("The dead wall: Open")
    func deadWall() throws {
        let row = try Self.row("days=12&missed=4")
        #expect(row.hint.statusKey == "garden.status.no_water_helps")
        #expect(row.button == .open)
    }

    @Test("A break day: the moon and no button")
    func resting() throws {
        let row = try Self.row("days=9&rest=1&break=3")
        #expect(row.hint == .resting(.breakDay(3, of: 7)))
        #expect(row.picture == .moon)
        #expect(row.button == nil)
    }

    @Test("Nothing planted yet: the seeds to plant, and Open")
    func nothingPlanted() throws {
        let row = try Self.row("log=")
        #expect(row.hint == .nothingPlanted(.seeds(5, daisy: 5), can: .empty))
        #expect(row.picture == .can(hasWater: false))
        #expect(row.button == .open)
    }

    @Test("It waters itself: drops, no can, Open once watered")
    func watersItself() throws {
        let watered = try Self.row("days=9&itself=1")
        #expect(watered.hint == .itself(.watered(at: nil)))
        #expect(watered.picture == .drops)
        #expect(watered.button == .open)

        let waiting = try Self.row("log=TTTR&itself=1")
        #expect(waiting.hint == .itself(.notWatered))
        #expect(waiting.picture == .drops)
        #expect(waiting.button == nil)
    }

    @Test("One or two shelves show whole")
    func fewShelves() throws {
        #expect(try Self.sample("days=3").garden(today: Self.today).homeShelves == 0..<1)
        #expect(try Self.sample("days=3&shelves=2").garden(today: Self.today).homeShelves == 0..<2)
    }

    @Test("A taller wall shows the two shelves still growing, the lower pair on a tie")
    func growingShelves() throws {
        #expect(try Self.sample("days=3&shelves=4").garden(today: Self.today).homeShelves == 0..<2)
        var garden = try Self.sample("days=3&shelves=4&seeds=100").garden(today: Self.today)
        for pot in 10...15 { garden.plant(.daisy, in: pot) }
        // Three plants on shelf 0, five on shelf 2, one on shelf 3.
        #expect(garden.homeShelves == 2..<4)
    }
}
#endif
