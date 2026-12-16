#if DEBUG
import Foundation
import Testing

@testable import Pillie

/// Watering by hand and Water all (ENG-288): the hint row in every tray state, and when the rain
/// reaches each shelf. Value types only, so `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenWateringTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let today = DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9)) ?? .distantPast, calendar: calendar)

    /// Today's pill taken, four shelves open and `plants` daisies in the lowest pots, none watered.
    private static func garden(plants: Int) -> Garden {
        var garden = Garden()
        garden.settle([GardenDay(day: today, kind: .onTrack, streak: 1)], today: today)
        garden.debugSet(seeds: 100)
        garden.debugOpen(shelves: 4)
        for pot in 0..<plants { garden.plant(.daisy, in: pot) }
        return garden
    }

    // MARK: - The hint row

    @Test("A full can in the tray: drag it to pour, or Water all")
    func canFull() {
        let hint = GardenHint(Self.garden(plants: 10), rest: nil)
        #expect(hint == .canFull(worn: nil))
        #expect(hint.statusKey == "garden.status.can_full")
        #expect(hint.hintKey == "garden.hint.drag_to_pour")
        #expect(hint.action == .waterAll)
        #expect(hint.action?.key == "garden.action.water_all")
        #expect(hint.can == .full)
    }

    @Test("The can lifted with water: hold it over a plant, and no button")
    func canLifted() {
        let hint = GardenHint(Self.garden(plants: 10), rest: nil, canIsLifted: true)
        #expect(hint == .holdOverPlant)
        #expect(hint.statusKey == "garden.status.can_full")
        #expect(hint.hintKey == "garden.hint.hold_over_plant")
        #expect(hint.action == nil)
        #expect(hint.can == .full)
    }

    @Test("Four of ten poured by hand: 6 plants still to go, and Water the rest")
    func plantsToGo() {
        var garden = Self.garden(plants: 10)
        for pot in 0..<4 { garden.pour(pot) }
        let hint = GardenHint(garden, rest: nil)
        #expect(garden.potsToWater == [4, 5, 6, 7, 8, 9])
        #expect(hint == .plantsToGo(6))
        #expect(hint.statusKey == "garden.status.can_full")
        #expect(hint.hintKey == "garden.hint.plants_to_go")
        #expect(hint.action == .waterRest)
        #expect(hint.action?.key == "garden.action.water_rest")
    }

    @Test("Rain on the second shelf from the bottom of four reads shelf 3 of 4, and the can is pouring")
    func raining() {
        let hint = GardenHint(Self.garden(plants: 10), rest: nil, rainShelf: 1)
        #expect(hint == .raining(shelf: 3, of: 4))
        #expect(hint.statusKey == "garden.status.watering")
        #expect(hint.hintKey == "garden.hint.shelf_of")
        #expect(hint.action == nil)
        #expect(hint.can == .pouring)
        #expect(GardenHint(Self.garden(plants: 10), rest: nil, rainShelf: 3) == .raining(shelf: 1, of: 4))
    }

    @Test("Every plant poured: all watered, the can reads tomorrow, no button")
    func allWatered() {
        var garden = Self.garden(plants: 10)
        garden.pourAll()
        let hint = GardenHint(garden, rest: nil)
        #expect(garden.water == .poured)
        #expect(hint == .allWatered)
        #expect(hint.action == nil)
        #expect(hint.can == .tomorrow)
    }

    @Test("A full can and nothing planted offers no button")
    func nothingToWater() {
        let hint = GardenHint(Self.garden(plants: 0), rest: nil)
        #expect(hint == .nothingPlanted(.canWaits, can: .full))
        #expect(hint.action == nil)
    }

    @Test("An empty can lifted anyway still reads Can’s empty")
    func emptyCanLifted() {
        var garden = Garden()
        garden.settle([GardenDay(day: Self.today, kind: .rest, streak: 0)], today: Self.today)
        let hint = GardenHint(garden, rest: nil, canIsLifted: true)
        #expect(hint == .canEmpty)
        #expect(hint.statusKey == "garden.status.can_empty")
        #expect(hint.hintKey == "garden.hint.pill_fills")
        #expect(hint.action == nil)
        #expect(hint.can == .empty)
    }

    @Test("Watering itself after the pill: watered at the time it was taken, and no can")
    func itselfWatered() {
        var garden = Self.garden(plants: 10)
        garden.setWatersItself(true)
        let taken = Date(timeIntervalSince1970: 1_796_000_000)
        let hint = GardenHint(garden, rest: nil, pillTakenAt: taken)
        #expect(hint == .itself(.watered(at: taken)))
        #expect(hint.statusKey == "garden.status.watered_at")
        #expect(hint.hintKey == "garden.hint.with_your_pill")
        #expect(hint.action == nil)
        #expect(hint.can == nil)
        #expect(GardenHint(garden, rest: nil).statusKey == "garden.status.watered")
    }

    @Test("Watering itself before the pill: not watered yet, or resting on a break day")
    func itselfNotWatered() {
        var garden = Garden()
        garden.settle([GardenDay(day: Self.today, kind: .rest, streak: 0)], today: Self.today)
        garden.plant(.daisy, in: 0)
        garden.setWatersItself(true)
        let waiting = GardenHint(garden, rest: nil)
        #expect(waiting == .itself(.notWatered))
        #expect(waiting.statusKey == "garden.status.not_watered")
        #expect(waiting.hintKey == "garden.hint.pill_waters")
        #expect(waiting.can == nil)
        let resting = GardenHint(garden, rest: .day)
        #expect(resting == .itself(.resting(.day)))
        #expect(resting.statusKey == "garden.status.resting")
        #expect(resting.hintKey == "garden.hint.nothing_dries")
        #expect(resting.can == nil)
    }

    @Test("Watering itself never shows rain or a lifted can")
    func itselfIgnoresTheScreen() {
        var garden = Self.garden(plants: 10)
        garden.setWatersItself(true)
        #expect(GardenHint(garden, rest: nil, canIsLifted: true, rainShelf: 2) == .itself(.watered(at: nil)))
    }

    // MARK: - The rain

    @Test("Four shelves: half a second each, top shelf first, over at two seconds")
    func rainOnFourShelves() {
        let rain = GardenRain(shelves: 4)
        #expect(rain.shelf(at: 0) == 3)
        #expect(rain.shelf(at: 0.1) == 3)
        #expect(rain.shelf(at: 0.6) == 2)
        #expect(rain.shelf(at: 1.1) == 1)
        #expect(rain.shelf(at: 1.9) == 0)
        #expect(rain.shelf(at: 2.0) == nil)
        #expect(rain.duration == 2.0)
    }

    @Test("One shelf rains for 0.6 s, and six share the two seconds")
    func rainOnOneOrSixShelves() {
        let one = GardenRain(shelves: 1)
        #expect(one.duration == 0.6)
        #expect(one.shelf(at: 0.59) == 0)
        #expect(one.shelf(at: 0.6) == nil)
        let six = GardenRain(shelves: 6)
        #expect(abs(six.duration - 2.0) < 1e-9)
        #expect(six.shelf(at: 0.3) == 5)
        #expect(six.shelf(at: 1.95) == 0)
    }

    @Test("Advancing the rain hands over each shelf once, in order, even across a long frame")
    func rainHandsOverEachShelf() {
        var rain = GardenRain(shelves: 4)
        #expect(rain.remaining == [3, 2, 1, 0])
        #expect(rain.advance(by: 0.4) == [])
        #expect(rain.advance(by: 0.2) == [3])
        #expect(rain.shelf == 2)
        #expect(rain.advance(by: 1.0) == [2, 1])
        #expect(rain.remaining == [0])
        #expect(rain.advance(by: 0.5) == [0])
        #expect(rain.shelf == nil)
        #expect(rain.advance(by: 0.5) == [])
    }

    @Test("Watering every pot the rain passed leaves the garden all watered")
    func rainWatersEveryPlant() {
        var garden = Self.garden(plants: 10)
        garden.pour(2)
        var rain = GardenRain(shelves: garden.shelves)
        var finished: [Int] = []
        while rain.shelf != nil { finished += rain.advance(by: 1.0 / 60) }
        #expect(finished == [3, 2, 1, 0])
        for shelf in finished {
            for pot in shelf * Garden.potsPerShelf..<(shelf + 1) * Garden.potsPerShelf { garden.pour(pot) }
        }
        #expect(garden.water == .poured)
        #expect(garden.plants[2]?.stage == .sprout)
        #expect(garden.plants[9]?.stage == .sprout)
    }

    // MARK: - The mark on each pot

    @Test("With water in the can a plant waits for it until it is poured, then has had it")
    func thirstFollowsTheCan() {
        var garden = Self.garden(plants: 2)
        #expect(garden.thirst(of: 0) == .waiting)
        #expect(garden.thirst(of: 1) == .waiting)
        garden.pour(0)
        #expect(garden.thirst(of: 0) == .watered)
        #expect(garden.thirst(of: 1) == .waiting)
    }

    @Test("An empty pot and an empty can have no mark")
    func nothingToMark() {
        #expect(Self.garden(plants: 2).thirst(of: 2) == nil)
        var garden = Garden()
        garden.debugSet(seeds: 100)
        #expect(garden.thirst(of: 0) == nil)
    }

    // MARK: - Which shelf a held can pours on

    @Test("A finger on a pot, on its plant or just under its board pours on that shelf, whatever hangs above")
    func canAimsAtTheShelfUnderTheFinger() {
        let layout = GardenLayout(width: 390, shelves: 4, hasLockedShelf: false, viewport: 600)
        for shelf in 0..<4 {
            let soil = layout.soilPoint(shelf * Garden.potsPerShelf + 2).y
            #expect(layout.shelf(pouredOnAt: soil) == shelf)
            #expect(layout.shelf(pouredOnAt: soil - 40) == shelf)
            #expect(layout.shelf(pouredOnAt: layout.surfaceY(shelf: shelf) + 20) == shelf)
        }
        #expect(layout.shelf(pouredOnAt: -50) == 3)
        #expect(layout.shelf(pouredOnAt: layout.height + 50) == 0)
    }
}
#endif
