#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// What VoiceOver offers on a pot (ENG-300), state by state from the debug links. Value types only,
/// so `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenPotActionTests {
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

    private static func offered(_ query: String, pot: Int, carrying: PlantKind? = nil, isUpClose: Bool = false) throws -> [GardenPotAction] {
        GardenPotAction.offered(for: pot, in: try garden(query), carrying: carrying, isUpClose: isUpClose)
    }

    @Test("A seed still under the soil can be watered and removed, not trimmed")
    func seed() throws {
        #expect(try Self.offered("bare=1&planted=5", pot: 0) == [.water, .remove, .stepCloser])
    }

    @Test("A plant that is up can be watered, trimmed and removed")
    func sprout() throws {
        #expect(try Self.offered("bare=1&planted=5", pot: 1) == [.water, .trim, .remove, .stepCloser])
        #expect(try Self.offered("bare=1&planted=5", pot: 4) == [.water, .trim, .remove, .stepCloser])
    }

    @Test("Before the pill the can is empty, so no plant is offered Water")
    func canEmpty() throws {
        #expect(try Self.offered("log=TTTR&bare=1&planted=2", pot: 1) == [.trim, .remove, .stepCloser])
    }

    @Test("A plant that drank today's water is not offered Water again")
    func wateredToday() throws {
        #expect(try Self.offered("days=3", pot: 0) == [.water, .trim, .remove, .stepCloser])
        #expect(try Self.offered("days=3&water=poured", pot: 0) == [.trim, .remove, .stepCloser])
    }

    @Test("A dead plant can only be removed")
    func dead() throws {
        #expect(try Self.offered("days=12&missed=4", pot: 0) == [.remove, .stepCloser])
    }

    @Test("An empty pot offers Plant here, or the packet she carries")
    func empty() throws {
        #expect(try Self.offered("bare=1&planted=2", pot: 3) == [.plantHere, .stepCloser])
        #expect(try Self.offered("bare=1&planted=2", pot: 3, carrying: .daffodil) == [.plant(.daffodil)])
    }

    @Test("While she carries a packet a planted pot keeps its care but does not step closer")
    func carryingOverAPlant() throws {
        #expect(try Self.offered("bare=1&planted=2", pot: 1, carrying: .daisy) == [.water, .trim, .remove])
    }

    @Test("Up close there is no stepping closer")
    func upClose() throws {
        #expect(try Self.offered("bare=1&planted=2", pot: 1, isUpClose: true) == [.water, .trim, .remove])
        #expect(try Self.offered("bare=1&planted=2", pot: 3, isUpClose: true) == [.plantHere])
    }

    @Test("A frozen garden offers nothing but a closer look")
    func frozen() throws {
        #expect(try Self.offered("hidden=1&bare=1&planted=2", pot: 1) == [.stepCloser])
        #expect(try Self.offered("hidden=1&bare=1&planted=2", pot: 3) == [.stepCloser])
        #expect(try Self.offered("hidden=1&bare=1&planted=2", pot: 1, isUpClose: true) == [])
    }

    private static func link(_ query: String) throws -> GardenPotActionLink? {
        GardenPotActionLink(try #require(URL(string: "pillie://debug/garden-action?" + query)))
    }

    @Test("The debug link names a pot and an action, and only an offered action runs")
    func debugLink() throws {
        let link = try #require(try Self.link("pot=1&do=trim"))
        #expect(link.pot == 1)
        #expect(link.action(in: [.water, .trim, .remove]) == .trim)
        #expect(link.action(in: [.water, .remove]) == nil)
        let plant = try #require(try Self.link("pot=3&do=plant"))
        #expect(plant.action(in: [.plant(.daisy)]) == .plant(.daisy))
        #expect(try Self.link("do=water") == nil)
    }
}
#endif
