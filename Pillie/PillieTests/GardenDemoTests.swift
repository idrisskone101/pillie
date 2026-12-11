import Foundation
import Testing

@testable import Pillie

struct GardenDemoTests {
    private func fire(_ state: inout GardenDemoState) -> [GardenDemoEffect] {
        guard let timer = state.timer else { return [] }
        return state.handle(.timerFired(timer))
    }

    // MARK: The hint

    @Test func `The sunflower first asks once the wall has settled and paused`() {
        var state = GardenDemoState()
        #expect(state.phase == .wall)
        #expect(state.timer == .ask(1))
        #expect(GardenDemoTimer.ask(1).duration(calm: false) == 0.5 + 0.15 + 2.5)
        #expect(state.ring == nil)

        #expect(fire(&state) == [.lean])
        #expect(state.ring == .bloom(ask: 1))
        #expect(state.timer == .askEnds(1))
        #expect(GardenDemoTimer.askEnds(1).duration(calm: false) == 1.4)
    }

    @Test func `It asks three times, four seconds apart, then rests`() {
        var state = GardenDemoState()
        var leans = 0
        for _ in 0..<20 {
            leans += fire(&state).filter { $0 == .lean }.count
        }
        #expect(leans == 3)
        #expect(state.hint == .resting)
        #expect(state.timer == nil)
        #expect(state.ring == nil)
        #expect(GardenDemoTimer.ask(2).duration(calm: false) == 4.0)
    }

    @Test func `Touching a plant while the ring shows closes it and ends the asking`() {
        var state = GardenDemoState()
        _ = fire(&state)
        #expect(state.handle(.plantTouched) == [.closeRing])
        #expect(state.hint == .touched)
        #expect(state.ring == nil)
        #expect(state.handle(.plantTouched) == [])
    }

    @Test func `Touched but still on the wall, one shelf rings once and the chip says to tap it`() {
        var state = GardenDemoState()
        _ = state.handle(.plantTouched)
        #expect(state.chip == .sample)
        #expect(state.timer == .shelfAsk)
        #expect(GardenDemoTimer.shelfAsk.duration(calm: false) == 1.5)

        _ = fire(&state)
        #expect(state.ring == .shelf)
        #expect(state.chip == .shelf)
        #expect(GardenDemoTimer.shelfRingEnds.duration(calm: false) == 0.4)

        _ = fire(&state)
        #expect(state.ring == nil)
        #expect(state.chip == .shelf)
        #expect(state.timer == nil)
    }

    @Test func `With the shelf hint off, a touch ends the hints and the chip stays`() {
        var state = GardenDemoState(asksForAShelf: false)
        _ = state.handle(.plantTouched)
        #expect(state.timer == nil)
        #expect(state.ring == nil)
        #expect(state.chip == .sample)
    }

    @Test func `Stepping closer ends every hint, and stepping back keeps them ended`() {
        var state = GardenDemoState()
        _ = fire(&state)
        _ = state.handle(.steppedCloser)
        #expect(state.phase == .near)
        #expect(state.ring == nil)
        #expect(state.timer == nil)

        _ = state.handle(.steppedBack)
        #expect(state.phase == .wall)
        #expect(state.hint == .done)
        #expect(state.timer == nil)
        #expect(state.chip == .sample)
    }

    @Test func `Under VoiceOver nothing asks`() {
        let state = GardenDemoState(hints: false)
        #expect(state.hint == .done)
        #expect(state.timer == nil)
        #expect(state.ring == nil)
    }

    // MARK: Show me mine

    @Test func `Show me mine rewinds, from the wall or up close, and lands on her shelf`() {
        for closer in [false, true] {
            var state = GardenDemoState()
            if closer { _ = state.handle(.steppedCloser) }
            #expect(state.handle(.showMineTapped) == [.rewind])
            #expect(state.phase == .rewinding)
            #expect(state.takesTouch == false)
            #expect(state.timer == .rewound)

            _ = fire(&state)
            #expect(state.phase == .yours)
            #expect(state.chip == nil)
            #expect(state.timer == nil)
            #expect(state.handle(.showMineTapped) == [])
        }
    }

    @Test func `A finger during the rewind changes nothing`() {
        var state = GardenDemoState()
        _ = state.handle(.showMineTapped)
        #expect(state.handle(.plantTouched) == [])
        #expect(state.handle(.steppedCloser) == [])
        #expect(state.phase == .rewinding)
    }

    @Test func `A stale timer does nothing`() {
        var state = GardenDemoState()
        #expect(state.handle(.timerFired(.rewound)) == [])
        #expect(state.handle(.timerFired(.ask(2))) == [])
        #expect(state.phase == .wall)
        #expect(state.hint == .waiting(asked: 0))
    }

    @Test func `The debug link can open straight on her shelf`() {
        let state = GardenDemoState(opensOnYours: true)
        #expect(state.phase == .yours)
        #expect(state.timer == nil)
        #expect(state.chip == nil)
    }

    // MARK: The sample

    @Test func `The sample is 60 days of check-ins on four shelves, the sunflower grown on the bottom one`() {
        let garden = GardenDemoSample.garden
        #expect(garden.shelves == 4)
        #expect(garden.plants.count == 18)
        #expect(GardenDemoSample.kindCount == 72)
        #expect(garden.plants[1]?.kind == .sunflower)
        #expect(garden.plants[1]?.stage == .grown)
        #expect(garden.plants[16]?.stage == .sprout)
        #expect(garden.plants[15] == nil)
        #expect(garden.plants.keys.filter { $0 < 10 }.allSatisfy { garden.plants[$0]?.stage == .grown })
    }

    @Test func `Her shelf is the same wall with nothing planted`() {
        let yours = GardenDemoSample.yours
        #expect(yours.shelves == 4)
        #expect(yours.plants.isEmpty)
    }

    @Test func `The rewind starts on the top shelf and leaves every pot empty`() {
        let start = GardenDemoRewind.garden(at: 0)
        #expect(start.plants[16]?.stage == .planted)
        #expect(start.plants[18]?.stage == .sprout)
        #expect(start.plants[1]?.stage == .grown)

        let topEmptied = GardenDemoRewind.garden(at: 0.72)
        #expect(topEmptied.plants.keys.filter { $0 >= 15 }.isEmpty)
        #expect(topEmptied.plants[1]?.stage == .sprout)

        #expect(GardenDemoRewind.garden(at: 2).plants.isEmpty)
    }

    @Test func `The upper shelves fade once the second shelf has emptied, and the rewind ends after`() {
        #expect(abs(GardenDemoRewind.upperShelvesFade - 1.2) < 0.000_001)
        #expect(abs(GardenDemoRewind.total(calm: false) - 1.6) < 0.000_001)
        #expect(GardenDemoRewind.total(calm: true) == 0.16)
    }
}
