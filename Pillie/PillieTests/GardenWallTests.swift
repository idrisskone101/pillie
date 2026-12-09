#if canImport(CoreGraphics)
import CoreGraphics
#endif
import Foundation
import Testing

@testable import Pillie

/// The wall's pure values: which hint line shows, and where the shelves sit and rest. Value types
/// only, so `scripts/garden-rules/run.sh` runs this file on Linux.
struct GardenWallTests {
    private static let calendar = Calendar(identifier: .gregorian)
    private static let today = DayStamp(calendar.date(from: DateComponents(year: 2026, month: 12, day: 9)) ?? .distantPast, calendar: calendar)

    private static func gardenAfterOnePill() -> Garden {
        var garden = Garden()
        garden.settle([GardenDay(day: today, kind: .onTrack, streak: 1)], today: today)
        return garden
    }

    // MARK: - The hint row

    @Test("A new garden before today's pill points at the seeds, with an empty can")
    func newGarden() {
        let hint = GardenHint(Garden(), rest: nil)
        #expect(hint == .nothingPlanted(.seeds(5, daisy: 5), can: .empty))
        #expect(hint.statusKey == "garden.status.have_seeds")
        #expect(hint.hintKey == "garden.hint.daisy_costs")
    }

    @Test("A new garden on a break day rests, and its seeds wait for water")
    func breakDay() {
        #expect(GardenHint(Garden(), rest: .day) == .nothingPlanted(.resting, can: .resting))
    }

    @Test("A full can and nothing planted points at the seeds")
    func fullCanNothingPlanted() {
        let hint = GardenHint(Self.gardenAfterOnePill(), rest: nil)
        #expect(hint == .nothingPlanted(.canWaits, can: .full))
        #expect(hint.hintKey == "garden.hint.plant_first")
    }

    @Test("A full can and a plant: drag it to pour")
    func fullCanWithPlant() {
        var garden = Self.gardenAfterOnePill()
        garden.plant(.daisy, in: 0)
        let hint = GardenHint(garden, rest: .day)
        #expect(hint == .canFull(worn: nil))
        #expect(hint.statusKey == "garden.status.can_full")
        #expect(hint.hintKey == "garden.hint.drag_to_pour")
    }

    @Test("Every plant watered: the can fills with tomorrow’s check-in")
    func allWatered() {
        var garden = Self.gardenAfterOnePill()
        garden.plant(.daisy, in: 0)
        garden.pourAll()
        let hint = GardenHint(garden, rest: nil)
        #expect(hint == .allWatered)
        #expect(hint.hintKey == "garden.hint.fills_tomorrow")
    }

    @Test("With the shears up beside a living plant the row says to cut at the soil, and the can still reads full")
    func shearsUp() {
        var garden = Self.gardenAfterOnePill()
        garden.plant(.daisy, in: 0)
        let hint = GardenHint(garden, rest: nil, shearsAreLifted: true)
        #expect(hint == .shears(.canFull(worn: nil), hasDeadPlant: false))
        #expect(hint.statusKey == "garden.tool.shears")
        #expect(hint.hintKey == "garden.shears.hint")
        #expect(hint.can == .full)
        #expect(hint.action == nil)
        #expect(GardenHint(garden, rest: nil).action == .waterAll)
    }

    // MARK: - The wall

    @Test("On a 390 pt phone a pot is 43 pt wide and a shelf 105 pt tall, five across")
    func boardSizes() {
        let layout = GardenLayout(width: 390, shelves: 1, hasLockedShelf: false, viewport: 600)
        #expect(layout.potSize.width == 43.125)
        #expect(layout.rowHeight == 105)
        #expect(layout.potFrame(0).midX == 51.75)
        #expect(layout.potFrame(4).midX == 338.25)
    }

    @Test("Four whole shelves fit on an iPhone 17 Pro, and past four the wall scrolls")
    func fourFit() {
        let four = GardenLayout(width: 402, shelves: 4, hasLockedShelf: false, viewport: 430)
        #expect(!four.scrolls)
        #expect(four.shelvesInView(atOffset: 0) == 0..<4)
        let six = GardenLayout(width: 402, shelves: 6, hasLockedShelf: false, viewport: 430)
        #expect(six.scrolls)
        #expect(six.shelvesInView(atOffset: six.maxOffset) == 0..<4)
        #expect(six.shelvesInView(atOffset: 0) == 2..<6)
    }

    @Test("Under the largest text a wall shorter than a shelf still shows one whole shelf")
    func shortWall() {
        let short = GardenLayout(width: 402, shelves: 3, hasLockedShelf: false, viewport: 70)
        #expect(short.rowHeight == 70)
        #expect(short.shelvesInView(atOffset: short.maxOffset) == 0..<1)
        #expect(short.shelvesInView(atOffset: short.restingOffset(near: 0)) == 2..<3)
        let room = GardenLayout(width: 402, shelves: 3, hasLockedShelf: false, viewport: 120)
        #expect(room.shelvesInView(atOffset: room.maxOffset) == 0..<1)
        #expect(room.rowHeight > 90)
    }

    @Test("The wall rests on whole shelves")
    func restsOnWholeShelves() {
        let six = GardenLayout(width: 390, shelves: 6, hasLockedShelf: false, viewport: 480)
        #expect(six.rowHeight == 105)
        #expect(six.height == 690)
        #expect(six.maxOffset == 210)
        #expect(six.restingOffset(near: 150) == 105)
        #expect(six.restingOffset(near: 190) == 210)
        #expect(six.restingOffset(near: 20) == 0)
        #expect(six.shelvesInView(atOffset: 105) == 1..<5)
    }

    @Test("A flick carries the wall no further than the next shelf from where the finger let go")
    func oneShelfASwipe() {
        let six = GardenLayout(width: 390, shelves: 6, hasLockedShelf: false, viewport: 480)
        #expect(six.stops == [0, 105, 210])
        #expect(six.restingOffset(near: -400, from: 210) == 105)
        #expect(six.restingOffset(near: -400, from: 190) == 105)
        #expect(six.restingOffset(near: -400, from: 100) == 0)
        #expect(six.restingOffset(near: 900, from: 20) == 105)
        #expect(six.restingOffset(near: 200, from: 195) == 210)
        #expect(six.restingOffset(near: 900, from: 240) == 210)
        let four = GardenLayout(width: 402, shelves: 4, hasLockedShelf: false, viewport: 430)
        #expect(four.restingOffset(near: 300, from: 0) == 0)
    }

    @Test("A shelf fades in as it slides into view, and the wall keeps its shelves past either end")
    func shelvesFadeWithTheScroll() {
        let six = GardenLayout(width: 390, shelves: 6, hasLockedShelf: false, viewport: 480)
        #expect((0..<6).map { six.presence(of: $0, atOffset: 210) } == [1, 1, 1, 1, 0, 0])
        #expect((0..<6).map { six.presence(of: $0, atOffset: 105) } == [0, 1, 1, 1, 1, 0])
        #expect((0..<6).map { six.presence(of: $0, atOffset: 0) } == [0, 0, 1, 1, 1, 1])
        #expect((0..<6).map { six.presence(of: $0, atOffset: 157.5) } == [0.5, 1, 1, 1, 0.5, 0])
        #expect((0..<6).map { six.presence(of: $0, atOffset: 260) } == [1, 1, 1, 1, 0, 0])
        #expect((0..<6).map { six.presence(of: $0, atOffset: -40) } == [0, 0, 1, 1, 1, 1])
        let five = GardenLayout(width: 390, shelves: 5, hasLockedShelf: true, viewport: 480)
        #expect(five.stops.count == 3)
        #expect((0..<5).map { five.presence(of: $0, atOffset: 0) } == [0, 0, 1, 1, 1])
    }

    @Test("The next shelf's outline sits above the top shelf, or in a pin when four fill the wall")
    func lockPlace() {
        #expect(GardenLayout(width: 390, shelves: 1, hasLockedShelf: true, viewport: 480).lockPlace == .row)
        #expect(GardenLayout(width: 390, shelves: 4, hasLockedShelf: true, viewport: 450).lockPlace == .pin)
        #expect(GardenLayout(width: 390, shelves: 5, hasLockedShelf: true, viewport: 480).lockPlace == .row)
        #expect(GardenLayout(width: 390, shelves: 6, hasLockedShelf: false, viewport: 480).lockPlace == .none)
    }
}
