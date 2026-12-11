import Foundation
import Testing

@testable import Pillie

struct GardenDemoTests {
    // MARK: The screens

    @Test func `Show me plays the garden, and it ends grown`() {
        var state = GardenDemoState()
        #expect(state.phase == .seed)
        #expect(state.handle(.showMeTapped(calm: false)) == [.play])
        #expect(state.phase == .playing)
        #expect(state.handle(.playFinished) == [])
        #expect(state.phase == .grown)
    }

    @Test func `Skip jumps to the grown wall`() {
        var state = GardenDemoState()
        _ = state.handle(.showMeTapped(calm: false))
        #expect(state.handle(.skipTapped) == [.jumpToEnd])
        #expect(state.phase == .grown)
        #expect(state.handle(.playFinished) == [])
    }

    @Test func `Under Reduce Motion Show me cross-fades straight to the grown wall in 160 ms`() {
        var state = GardenDemoState()
        #expect(state.handle(.showMeTapped(calm: true)) == [.crossFadeToEnd])
        #expect(state.phase == .grown)
        #expect(GardenDemoTiming.calmCrossFade == 0.16)
    }

    @Test func `An event on the wrong screen changes nothing`() {
        var seed = GardenDemoState()
        #expect(seed.handle(.skipTapped) == [])
        #expect(seed.handle(.playFinished) == [])
        #expect(seed.phase == .seed)

        var grown = GardenDemoState(opensGrown: true)
        #expect(grown.phase == .grown)
        #expect(grown.handle(.showMeTapped(calm: false)) == [])
        #expect(grown.handle(.skipTapped) == [])
        #expect(grown.phase == .grown)
    }

    // MARK: The sample, day by day

    @Test func `Her check-in plants a seed in the first pot, and it sprouts on day 1`() {
        let dayZero = GardenDemoSample.garden(on: 0)
        #expect(dayZero.shelves == 1)
        #expect(dayZero.plants.count == 1)
        #expect(dayZero.plants[0]?.kind == .daffodil)
        #expect(dayZero.plants[0]?.stage == .planted)

        let dayOne = GardenDemoSample.garden(on: 1)
        #expect(dayOne.shelves == 1)
        #expect(dayOne.plants.count == 1)
        #expect(dayOne.plants[0]?.stage == .sprout)
    }

    @Test func `Shelves open on the streak days of the garden's own rules`() {
        #expect(GardenDemoSample.shelvesOpen(on: 6) == 1)
        #expect(GardenDemoSample.shelvesOpen(on: 7) == 2)
        #expect(GardenDemoSample.shelvesOpen(on: 13) == 2)
        #expect(GardenDemoSample.shelvesOpen(on: 14) == 3)
        #expect(GardenDemoSample.shelvesOpen(on: 29) == 3)
        #expect(GardenDemoSample.shelvesOpen(on: 30) == 4)
        #expect(GardenDemoSample.shelvesOpen(on: 60) == 4)
    }

    @Test func `On day 24 three shelves are open and eleven plants are in`() {
        let garden = GardenDemoSample.garden(on: 24)
        #expect(garden.shelves == 3)
        #expect(Set(garden.plants.keys) == [0, 1, 2, 3, 4, 5, 6, 7, 8, 10, 11])
        #expect(garden.plants[0]?.stage == .grown)
        #expect(garden.plants[4]?.stage == .grown)
        #expect(garden.plants[8]?.kind == .poppy)
        #expect(garden.plants[8]?.stage == .sprout)
        #expect(garden.plants[13] == nil)
    }

    @Test func `Day 60 is the grown wall: 18 grown plants on four shelves`() {
        let garden = GardenDemoSample.garden(on: 60)
        #expect(garden == GardenDemoSample.grown)
        #expect(garden.shelves == 4)
        #expect(garden.plants.count == 18)
        #expect(GardenDemoSample.plantCount == 18)
        #expect(garden.plants[1]?.kind == .sunflower)
        #expect(garden.plants.values.allSatisfy { $0.stage == .grown })
        #expect(garden.plants[15] == nil)
        #expect(garden.plants[19] == nil)
    }

    @Test func `The wall is done growing by day 46, so it is still when the count ends`() {
        #expect(GardenDemoSample.garden(on: 45) != GardenDemoSample.grown)
        #expect(GardenDemoSample.garden(on: 46) == GardenDemoSample.grown)
    }

    @Test func `The seed screen's rest day shows her seed alone, in its first leaves`() {
        let garden = GardenDemoSample.garden(on: GardenDemoSample.firstLeaves)
        #expect(garden.plants.count == 1)
        #expect(garden.plants[0]?.stage == .leaves)
    }

    @Test func `No planting goes in before its shelf opens`() {
        for planting in GardenDemoSample.plantings {
            let shelf = planting.pot / Garden.potsPerShelf
            #expect(GardenDemoSample.shelvesOpen(on: planting.day) > shelf, "pot \(planting.pot) on day \(planting.day)")
        }
    }
}
