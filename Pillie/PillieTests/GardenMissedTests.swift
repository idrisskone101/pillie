#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// Missed days, the resting garden and the dead wall (ENG-292): what the hint row says for each.
/// Value types only, so `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenMissedTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let today = DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9)) ?? .distantPast, calendar: calendar)

    private static func link(_ query: String) throws -> GardenDebugSample {
        let url = try #require(URL(string: "pillie://debug/garden?" + query))
        guard case .sample(let sample) = GardenDebugLink(url) else {
            Issue.record("not a sample: \(query)")
            return GardenDebugSample { _ in nil }
        }
        return sample
    }

    private static func garden(_ query: String) throws -> Garden {
        try link(query).garden(today: today)
    }

    /// The hint for a link, taking today's rest from the link as the screen does for a sample.
    private static func hint(_ query: String) throws -> GardenHint {
        let sample = try link(query)
        return GardenHint(sample.garden(today: today), rest: sample.rest)
    }

    // MARK: - Missed days

    @Test("One missed day: thirsty, 1 missed day, an empty can, an amber dot, and a can for sale")
    func oneMissedDay() throws {
        let hint = try Self.hint("days=12&missed=1")
        #expect(hint == .onSale(.trouble(.dry(.thirsty, missedDays: 1), hasCan: true), missedDays: 1))
        #expect(hint.statusKey == "garden.condition.thirsty")
        #expect(hint.hintKey == "garden.hint.missed_days")
        #expect(hint.can == .empty)
        #expect(hint.isWarning)
        #expect(hint.action == .buyCan)
    }

    @Test("Two missed days: wilting, 2 missed days")
    func twoMissedDays() throws {
        let hint = try Self.hint("days=12&missed=2")
        #expect(hint == .onSale(.trouble(.dry(.wilting, missedDays: 2), hasCan: true), missedDays: 2))
        #expect(hint.statusKey == "garden.condition.wilting")
        #expect(hint.hintKey == "garden.hint.missed_days")
    }

    @Test("Three missed days: dried out, one more and they die")
    func threeMissedDays() throws {
        let hint = try Self.hint("days=12&missed=3")
        #expect(hint == .onSale(.trouble(.dry(.dried, missedDays: 3), hasCan: true), missedDays: 3))
        #expect(hint.statusKey == "garden.condition.dried")
        #expect(hint.hintKey == "garden.hint.one_more")
    }

    @Test("Four missed days: all four planted plants are dead and water no longer helps")
    func fourMissedDays() throws {
        let garden = try Self.garden("days=12&missed=4")
        let hint = GardenHint(garden, rest: nil)
        #expect(hint == .trouble(.dead(plants: 4), hasCan: true))
        #expect(hint.statusKey == "garden.status.no_water_helps")
        #expect(hint.hintKey == "garden.hint.cut_at_soil")
        #expect(hint.can == .empty)
        #expect(hint.isWarning)
        #expect(hint.action == nil)
    }

    @Test("With the shears up over a dead wall the row says how to clear a pot, and the can still reads empty")
    func shearsOverTheDead() throws {
        let garden = try Self.garden("days=12&missed=4")
        let hint = GardenHint(garden, rest: nil, shearsAreLifted: true)
        #expect(hint == .shears(.trouble(.dead(plants: 4), hasCan: true), hasDeadPlant: true))
        #expect(hint.statusKey == "garden.tool.shears")
        #expect(hint.hintKey == "garden.shears.hint_dead")
        #expect(hint.can == .empty)
        #expect(hint.action == nil)
    }

    @Test("The shears put a can for sale aside while they are up")
    func shearsOverAnOffer() throws {
        let garden = try Self.garden("days=12&missed=3")
        #expect(GardenHint(garden, rest: nil, shearsAreLifted: true) == .shears(.trouble(.dry(.dried, missedDays: 3), hasCan: true), hasDeadPlant: false))
        #expect(GardenHint(garden, rest: nil, shearsAreLifted: true).action == nil)
        #expect(GardenHint(garden, rest: nil).action == .buyCan)
    }

    @Test("A dead wall stays dead after the pill is taken, though the can is full")
    func deadWallThenPill() throws {
        let garden = try Self.garden("log=TTTTTTTTTTTTMMMMT&seeds=0")
        #expect(garden.water == .poured)
        #expect(GardenHint(garden, rest: nil) == .trouble(.dead(plants: 4), hasCan: true))
    }

    @Test("Survivors that drank today's water read all watered over the dead")
    func survivorsWatered() throws {
        var garden = try Self.garden("log=TTTTTTTTTTTTMMMMT&seeds=10")
        garden.plant(.daisy, in: 4)
        garden.pourAll()
        #expect(garden.plants[4]?.stage == .sprout)
        #expect(GardenHint(garden, rest: nil) == .allWatered)
    }

    @Test("A new seed beside the dead: the full can is for it, and the next day the dead win again")
    func newSeedBesideTheDead() throws {
        var garden = try Self.garden("log=TTTTTTTTTTTTMMMMT&seeds=10")
        garden.plant(.daisy, in: 4)
        #expect(GardenHint(garden, rest: nil) == .canFull(worn: nil))
        let tomorrow = Self.today.advanced(by: 1, calendar: Self.calendar)
        garden.settle([GardenDay(day: tomorrow, kind: .rest, streak: 1)], today: tomorrow)
        #expect(garden.plants[4]?.stage == .sprout)
        #expect(garden.water == .empty)
        #expect(GardenHint(garden, rest: nil) == .trouble(.dead(plants: 4), hasCan: true))
    }

    @Test("A break week: resting, break day 3 of 7, the can reads resting")
    func breakWeek() throws {
        let hint = try Self.hint("days=21&rest=3&break=3")
        #expect(hint == .resting(.breakDay(3, of: 7)))
        #expect(hint.statusKey == "garden.status.resting")
        #expect(hint.hintKey == "garden.hint.break_day")
        #expect(hint.can == .resting)
        #expect(!hint.isWarning)
    }

    @Test("A skipped day with nothing to take: nothing dries today")
    func skippedDay() throws {
        let hint = GardenHint(try Self.garden("days=21&rest=1"), rest: .day)
        #expect(hint == .resting(.day))
        #expect(hint.hintKey == "garden.hint.nothing_dries")
        #expect(hint.can == .resting)
    }

    @Test("A break inside missed days keeps the plants as they were, the count waits, and the can stays for sale")
    func breakInsideMissedDays() throws {
        let garden = try Self.garden("log=TTTTTTTTTTTTTTMMRR&break=2")
        #expect(garden.plants[0]?.condition == .wilting)
        #expect(garden.missedDays == 2)
        let hint = try Self.hint("log=TTTTTTTTTTTTTTMMRR&break=2")
        #expect(hint == .onSale(.resting(.breakDay(2, of: 7)), missedDays: 2))
        #expect(hint.statusKey == "garden.status.resting")
        #expect(hint.hintKey == "garden.hint.break_day")
        #expect(hint.action == .buyCan)
        #expect(hint.can == .resting)
    }

    @Test("The first day back before the pill: still dry, and the pill fills the can")
    func firstDayBackBeforePill() throws {
        let garden = try Self.garden("log=TTTTTTTTTMMMTR")
        #expect(garden.missedDays == 0)
        let hint = GardenHint(garden, rest: nil)
        #expect(hint == .trouble(.dry(.wilting, missedDays: 0), hasCan: true))
        #expect(hint.statusKey == "garden.condition.wilting")
        #expect(hint.hintKey == "garden.hint.pill_fills")
    }

    @Test("A bought can covers a missed day and lowers the count")
    func boughtCan() throws {
        var garden = try Self.garden("days=12&missed=2&seeds=20")
        #expect(garden.missedDays == 2)
        garden.buyCan()
        #expect(garden.missedDays == 1)
        #expect(GardenHint(garden, rest: nil) == .onSale(.trouble(.dry(.thirsty, missedDays: 1), hasCan: true), missedDays: 1))
    }

    // MARK: - Watering itself

    @Test("Watering itself: missed days read the same, with no can and the pill watering it")
    func itselfMissed() throws {
        let two = try Self.hint("days=12&missed=2&itself=1")
        #expect(two == .onSale(.trouble(.dry(.wilting, missedDays: 2), hasCan: false), missedDays: 2))
        #expect(two.hintKey == "garden.hint.missed_days")
        #expect(two.can == nil)
        let back = GardenHint(try Self.garden("log=TTTTTTTTTMMMTR&itself=1"), rest: nil)
        #expect(back == .trouble(.dry(.wilting, missedDays: 0), hasCan: false))
        #expect(back.hintKey == "garden.hint.pill_waters")
    }

    @Test("Watering itself: a dead wall, and a break day")
    func itselfDeadAndResting() throws {
        let dead = try Self.hint("days=12&missed=4&itself=1")
        #expect(dead == .trouble(.dead(plants: 4), hasCan: false))
        #expect(dead.can == nil)
        let resting = try Self.hint("days=21&rest=3&break=3&itself=1")
        #expect(resting == .itself(.resting(.breakDay(3, of: 7))))
        #expect(resting.hintKey == "garden.hint.break_day")
        #expect(resting.can == nil)
    }

    // MARK: - Debug link

    @Test("Debug link: note and break")
    func debugLinkNoteAndBreak() throws {
        let owed = try Self.link("days=12&missed=4&note=1")
        #expect(owed.owesDriedOutNote == true)
        #expect(owed.rest == nil)
        #expect(try Self.link("days=12&missed=4&note=0").owesDriedOutNote == false)
        #expect(try Self.link("days=12&missed=4").owesDriedOutNote == nil)
        #expect(try Self.link("days=21&rest=3&break=3").rest == .breakDay(3, of: 7))
        #expect(try Self.link("break=0").rest == nil)
        #expect(try Self.link("break=8").rest == nil)
    }
}
#endif
