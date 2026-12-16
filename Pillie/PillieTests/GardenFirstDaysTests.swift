#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// The first days (ENG-295): what the hint row says before anything grows, for a garden that
/// starts with a streak, and on patch and ring days. Value types only, so
/// `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenFirstDaysTests {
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

    /// The hint for a link, taking today's rest and wear from the link as the screen does for a sample.
    private static func hint(_ query: String) throws -> GardenHint {
        let sample = try link(query)
        return GardenHint(sample.garden(today: today), rest: sample.rest, wear: sample.wear)
    }

    // MARK: - Nothing planted

    @Test("A first visit: one shelf, five empty pots, 5 seeds, and the hint points at Seeds")
    func firstVisit() throws {
        let garden = try Self.garden("days=0")
        #expect(garden.shelves == 1)
        #expect(garden.plants.isEmpty)
        #expect(garden.seeds == 5)
        let hint = GardenHint(garden, rest: nil)
        #expect(hint == .nothingPlanted(.seeds(5, daisy: 5), can: .empty))
        #expect(hint.statusKey == "garden.status.have_seeds")
        #expect(hint.hintKey == "garden.hint.daisy_costs")
        #expect(hint.action == nil)
        #expect(!hint.isWarning)
    }

    @Test("A full can and nothing planted: the can waits and the hint points at Seeds")
    func fullCanNothingPlanted() throws {
        let garden = try Self.garden("days=1&bare=1")
        #expect(garden.seeds == 6)
        let hint = GardenHint(garden, rest: nil)
        #expect(hint == .nothingPlanted(.canWaits, can: .full))
        #expect(hint.statusKey == "garden.status.nothing_to_water")
        #expect(hint.hintKey == "garden.hint.plant_first")
        #expect(hint.action == nil)
    }

    @Test("A first visit on a break day rests, and seeds planted now wait for water")
    func firstVisitOnABreakDay() throws {
        let hint = try Self.hint("days=0&break=3")
        #expect(hint == .nothingPlanted(.resting, can: .resting))
        #expect(hint.statusKey == "garden.status.resting")
        #expect(hint.hintKey == "garden.hint.seeds_wait")
    }

    @Test("Too few seeds for a daisy and nothing planted: Today’s check-in fills it, as before")
    func fewSeeds() throws {
        #expect(try Self.hint("days=0&seeds=4") == .canEmpty)
        #expect(try Self.hint("days=0&seeds=4&break=3") == .resting(.breakDay(3, of: 7)))
    }

    @Test("A garden the pill waters, with nothing planted, has no can in the tray")
    func watersItselfNothingPlanted() throws {
        let hint = try Self.hint("days=0&itself=1")
        #expect(hint == .nothingPlanted(.seeds(5, daisy: 5), can: nil))
        #expect(hint.can == nil)
    }

    // MARK: - A head start

    @Test("Updating with an 86-day streak: 5 shelves open, 5 seeds, and the hint says so once")
    func headStart() throws {
        var garden = try Self.garden("days=0&streak=86")
        #expect(garden.shelves == 5)
        #expect(garden.potCount == 25)
        #expect(garden.seeds == 5)
        #expect(garden.newShelf == nil)
        #expect(garden.headStart == 86)
        let hint = GardenHint(garden, rest: nil)
        #expect(hint == .nothingPlanted(.headStart(shelves: 5, days: 86), can: .empty))
        #expect(hint.statusKey == "garden.status.shelves_open")
        #expect(hint.hintKey == "garden.hint.days_count")
        garden.shelfSeen()
        #expect(garden.headStart == nil)
        #expect(GardenHint(garden, rest: nil) == .nothingPlanted(.seeds(5, daisy: 5), can: .empty))
    }

    @Test("A head start counts the days since: 86 before the garden, then 3 on track")
    func headStartOverDays() throws {
        let garden = try Self.garden("days=3&streak=86&bare=1")
        #expect(garden.shelves == 5)
        #expect(garden.headStart == 89)
        #expect(garden.seeds == 8)
        #expect(GardenHint(garden, rest: nil) == .nothingPlanted(.headStart(shelves: 5, days: 89), can: .full))
    }

    @Test("A frozen garden with nothing planted does not point at Seeds", arguments: ["days=0&plus=off", "days=0&hidden=1", "days=0&streak=86&plus=off"])
    func frozenGardenKeepsItsLine(query: String) throws {
        #expect(try Self.hint(query) == .canEmpty)
    }

    @Test("An empty can lifted over empty pots reads Can is empty, and a full one still waits")
    func canLiftedOverEmptyPots() throws {
        #expect(GardenHint(try Self.garden("days=0"), rest: nil, canIsLifted: true) == .canEmpty)
        #expect(GardenHint(try Self.garden("days=1&bare=1"), rest: nil, canIsLifted: true) == .nothingPlanted(.canWaits, can: .full))
    }

    @Test("A streak under 7 opens no shelf, so there is no head start")
    func noHeadStartUnderSeven() throws {
        let garden = try Self.garden("days=0&streak=6")
        #expect(garden.shelves == 1)
        #expect(garden.headStart == nil)
        #expect(GardenHint(garden, rest: nil) == .nothingPlanted(.seeds(5, daisy: 5), can: .empty))
    }

    @Test("A streak reached later marks the new shelf, not a head start")
    func laterShelfIsNoHeadStart() throws {
        let garden = try Self.garden("days=7")
        #expect(garden.newShelf == 2)
        #expect(garden.headStart == nil)
    }

    @Test("A garden saved before the head start decodes without one")
    func savedBeforeHeadStart() throws {
        let saved = Data("""
        {"balance":5,"plants":{},"today":20261209,"ledger":[],"coveredDays":[],"bestStreak":86,
         "shelvesBought":0,"watersItself":false,"isHidden":false,"isLocked":false}
        """.utf8)
        let garden = try JSONDecoder().decode(Garden.self, from: saved)
        #expect(garden.shelves == 5)
        #expect(garden.headStart == nil)
    }

    @Test("A head start survives saving")
    func headStartRoundTrips() throws {
        let garden = try Self.garden("days=0&streak=86")
        let saved = try JSONEncoder().encode(garden)
        #expect(try JSONDecoder().decode(Garden.self, from: saved).headStart == 86)
    }

    // MARK: - Patch and ring

    @Test("A worn patch day: the can is full with nothing to log, and the hint says the patch is on")
    func patchDay() throws {
        let hint = try Self.hint("days=9&patch=3")
        #expect(hint == .canFull(worn: .patch(day: 3, of: 7)))
        #expect(hint.statusKey == "garden.status.can_full")
        #expect(hint.hintKey == "garden.hint.patch_on")
        #expect(hint.action == .waterAll)
        #expect(hint.can == .full)
    }

    @Test("A worn ring day says the ring is in")
    func ringDay() throws {
        let hint = try Self.hint("days=9&ring=10")
        #expect(hint == .canFull(worn: .ring(day: 10, of: 21)))
        #expect(hint.hintKey == "garden.hint.ring_in")
        #expect(hint.action == .waterAll)
    }

    @Test("Wear only shows on a full can waiting to pour")
    func wearOnlyOnCanFull() throws {
        #expect(try Self.hint("days=9&water=poured&patch=3") == .allWatered)
        #expect(try Self.hint("days=0&ring=4") == .nothingPlanted(.seeds(5, daisy: 5), can: .empty))
        let sample = try Self.link("days=9&patch=3")
        let garden = sample.garden(today: Self.today)
        #expect(GardenHint(garden, rest: nil, wear: sample.wear, canIsLifted: true) == .holdOverPlant)
    }

    // MARK: - Every hint

    private struct Row {
        let query: String
        /// Today's rest when the link cannot say it: a plain day with nothing to take.
        var rest: GardenHint.Rest?
        var canIsLifted = false
        var shearsAreLifted = false
        var rainShelf: Int?
        var pourFirstPot = false
        let hint: GardenHint
        let status: String
        let detail: String
    }

    private static let rows: [Row] = [
        Row(query: "days=9", hint: .canFull(worn: nil), status: "garden.status.can_full", detail: "garden.hint.drag_to_pour"),
        Row(query: "days=9&patch=3", hint: .canFull(worn: .patch(day: 3, of: 7)), status: "garden.status.can_full", detail: "garden.hint.patch_on"),
        Row(query: "days=9&ring=10", hint: .canFull(worn: .ring(day: 10, of: 21)), status: "garden.status.can_full", detail: "garden.hint.ring_in"),
        Row(query: "days=9", canIsLifted: true, hint: .holdOverPlant, status: "garden.status.can_full", detail: "garden.hint.hold_over_plant"),
        Row(query: "days=9", pourFirstPot: true, hint: .plantsToGo(2), status: "garden.status.can_full", detail: "garden.hint.plants_to_go"),
        Row(query: "days=9", rainShelf: 0, hint: .raining(shelf: 2, of: 2), status: "garden.status.watering", detail: "garden.hint.shelf_of"),
        Row(query: "days=0&streak=86", hint: .nothingPlanted(.headStart(shelves: 5, days: 86), can: .empty), status: "garden.status.shelves_open", detail: "garden.hint.days_count"),
        Row(query: "days=1&bare=1", hint: .nothingPlanted(.canWaits, can: .full), status: "garden.status.nothing_to_water", detail: "garden.hint.plant_first"),
        Row(query: "days=0", hint: .nothingPlanted(.seeds(5, daisy: 5), can: .empty), status: "garden.status.have_seeds", detail: "garden.hint.daisy_costs"),
        Row(query: "days=0&break=3", hint: .nothingPlanted(.resting, can: .resting), status: "garden.status.resting", detail: "garden.hint.seeds_wait"),
        Row(query: "days=9&water=poured", hint: .allWatered, status: "garden.status.all_watered", detail: "garden.hint.fills_tomorrow"),
        Row(query: "days=9&rest=1", hint: .canEmpty, status: "garden.status.can_empty", detail: "garden.hint.pill_fills"),
        Row(query: "days=21&rest=3&break=3", hint: .resting(.breakDay(3, of: 7)), status: "garden.status.resting", detail: "garden.hint.break_day"),
        Row(query: "days=21&rest=1", rest: .day, hint: .resting(.day), status: "garden.status.resting", detail: "garden.hint.nothing_dries"),
        Row(query: "days=12&missed=1", hint: .onSale(.trouble(.dry(.thirsty, missedDays: 1), hasCan: true), missedDays: 1), status: "garden.condition.thirsty", detail: "garden.hint.missed_days"),
        Row(query: "days=12&missed=3", hint: .onSale(.trouble(.dry(.dried, missedDays: 3), hasCan: true), missedDays: 3), status: "garden.condition.dried", detail: "garden.hint.one_more"),
        Row(query: "days=12&missed=4", hint: .trouble(.dead(plants: 4), hasCan: true), status: "garden.status.no_water_helps", detail: "garden.hint.cut_at_soil"),
        Row(query: "days=12&missed=1&cans=1&seeds=3", hint: .covered(hasCan: true), status: "garden.status.watered", detail: "garden.hint.covered"),
        Row(query: "days=9&itself=1", hint: .itself(.watered(at: nil)), status: "garden.status.watered", detail: "garden.hint.with_your_pill"),
        Row(query: "days=9&rest=1&itself=1", hint: .itself(.notWatered), status: "garden.status.not_watered", detail: "garden.hint.pill_waters"),
        Row(query: "days=21&rest=3&break=3&itself=1", hint: .itself(.resting(.breakDay(3, of: 7))), status: "garden.status.resting", detail: "garden.hint.break_day"),
        Row(query: "days=21&rest=1&itself=1", rest: .day, hint: .itself(.resting(.day)), status: "garden.status.resting", detail: "garden.hint.nothing_dries"),
        Row(query: "days=9", shearsAreLifted: true, hint: .shears(.canFull(worn: nil), hasDeadPlant: false), status: "garden.tool.shears", detail: "garden.shears.hint"),
    ]

    @Test("Every hint the garden can show comes from a garden, one at a time, with its own words")
    func everyHint() throws {
        var shown: Set<HintName> = []
        for row in Self.rows {
            let sample = try Self.link(row.query)
            var garden = sample.garden(today: Self.today)
            if row.pourFirstPot { garden.pour(0) }
            let hint = GardenHint(garden, rest: row.rest ?? sample.rest, wear: sample.wear, canIsLifted: row.canIsLifted, shearsAreLifted: row.shearsAreLifted, rainShelf: row.rainShelf)
            #expect(hint == row.hint, "\(row.query)")
            #expect(hint.statusKey == row.status, "\(row.query)")
            #expect(hint.hintKey == row.detail, "\(row.query)")
            #expect(hint.statusKey.hasPrefix("garden.") && (hint.hintKey.hasPrefix("garden.hint.") || hint.hintKey.hasPrefix("garden.shears.")), "\(row.query)")
            shown.insert(Self.name(of: hint))
            if case .onSale(let base, _) = hint { shown.insert(Self.name(of: base)) }
        }
        #expect(shown == Set(HintName.allCases))
    }

    /// Every hint the row can show. Naming a hint has no default case, so a new hint fails to
    /// build until it has a name here, and then the test fails until a row shows it.
    private enum HintName: CaseIterable {
        case canFull, canFullPatch, canFullRing, holdOverPlant, plantsToGo, raining
        case headStart, canWaits, seeds, nothingPlantedResting
        case allWatered, canEmpty, restingBreakDay, restingDay, dry, dead
        case itselfWatered, itselfNotWatered, itselfBreakDay, itselfRestingDay
        case covered, onSale, shears
    }

    private static func name(of hint: GardenHint) -> HintName {
        switch hint {
        case .canFull(worn: nil): .canFull
        case .canFull(worn: .patch?): .canFullPatch
        case .canFull(worn: .ring?): .canFullRing
        case .holdOverPlant: .holdOverPlant
        case .plantsToGo: .plantsToGo
        case .raining: .raining
        case .nothingPlanted(.headStart, _): .headStart
        case .nothingPlanted(.canWaits, _): .canWaits
        case .nothingPlanted(.seeds, _): .seeds
        case .nothingPlanted(.resting, _): .nothingPlantedResting
        case .allWatered: .allWatered
        case .canEmpty: .canEmpty
        case .resting(.breakDay): .restingBreakDay
        case .resting(.day): .restingDay
        case .trouble(.dry, _): .dry
        case .trouble(.dead, _): .dead
        case .itself(.watered): .itselfWatered
        case .itself(.notWatered): .itselfNotWatered
        case .itself(.resting(.breakDay)): .itselfBreakDay
        case .itself(.resting(.day)): .itselfRestingDay
        case .covered: .covered
        case .onSale: .onSale
        case .shears: .shears
        }
    }
}
#endif
