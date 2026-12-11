import Testing

@testable import Pillie

/// The sample garden between the ask and Apple's prompt.
struct BlockingRehearsalGardenTests {
    private func opened(
        demoSeen: Bool = false,
        hasSelection: Bool = false,
        isAuthorized: Bool = false,
        gardenOn: Bool = true,
        gardenSeen: Bool = false
    ) -> (BlockingRehearsalState, [BlockingRehearsalEffect]) {
        var state = BlockingRehearsalState()
        var opening = BlockingRehearsalOpening(demoSeen: demoSeen, hasSelection: hasSelection, isAuthorized: isAuthorized)
        opening.gardenOn = gardenOn
        opening.gardenSeen = gardenSeen
        let effects = state.handle(.appeared(opening))
        return (state, effects)
    }

    private func atAsk(gardenOn: Bool = true, gardenSeen: Bool = false) -> BlockingRehearsalState {
        var (state, _) = opened(gardenOn: gardenOn, gardenSeen: gardenSeen)
        _ = state.handle(.beatControlTapped)
        _ = state.handle(.timerFired(.appPressed))
        _ = state.handle(.beatControlTapped)
        _ = state.handle(.timerFired(.coralSpreads))
        _ = state.handle(.shaken)
        _ = state.handle(.shakeClipFinished)
        _ = state.handle(.timerFired(.settleAfterPop))
        return state
    }

    private func inGarden() -> BlockingRehearsalState {
        var state = atAsk()
        _ = state.handle(.chooseTapped)
        return state
    }

    @Test func `The ask's button opens the garden instead of asking Apple`() {
        var state = atAsk()
        #expect(state.stage == .ask)
        #expect(state.gardenPending)
        #expect(state.handle(.chooseTapped) == [.report(.viewed(.garden))])
        #expect(state.stage == .garden)
        #expect(!state.isRequesting)
    }

    @Test func `Back from the garden returns to the ask, whose button opens the garden again`() {
        var state = inGarden()
        #expect(state.handle(.gardenBackTapped) == [.report(.viewed(.ask))])
        #expect(state.stage == .ask)
        #expect(state.handle(.chooseTapped) == [.report(.viewed(.garden))])
        #expect(state.stage == .garden)
    }

    @Test func `Start my garden marks it seen and asks Apple once`() {
        var state = inGarden()
        #expect(state.handle(.gardenFinished) == [.persistGardenSeen, .authorize])
        #expect(state.stage == .garden)
        #expect(state.isRequesting)
        #expect(!state.gardenPending)
        #expect(state.handle(.gardenFinished) == [])
        #expect(state.handle(.gardenBackTapped) == [])
    }

    @Test func `A grant leaves the garden for the ask under the picker`() {
        var state = inGarden()
        _ = state.handle(.gardenFinished)
        #expect(state.handle(.authorizationResolved(.granted)) == [.report(.viewed(.ask)), .presentPicker])
        #expect(state.stage == .ask)
        #expect(!state.isRequesting)
        #expect(state.handle(.chooseTapped) == [.authorize])
    }

    @Test func `Don't Allow from the garden shows the refused state`() {
        var state = inGarden()
        _ = state.handle(.gardenFinished)
        #expect(state.handle(.authorizationResolved(.refused(.notAllowed))) == [.report(.viewed(.refused))])
        #expect(state.stage == .refused)
        #expect(state.refusal == .notAllowed)
    }

    @Test func `A garden seen once, or switched off, is skipped`() {
        var seen = atAsk(gardenSeen: true)
        #expect(!seen.gardenPending)
        #expect(seen.handle(.chooseTapped) == [.authorize])

        var off = atAsk(gardenOn: false)
        #expect(!off.gardenPending)
        #expect(off.handle(.chooseTapped) == [.authorize])
    }

    @Test func `Picks already made skip the garden`() {
        var (state, effects) = opened(demoSeen: true, hasSelection: true)
        #expect(effects == [.report(.viewed(.picks))])
        #expect(!state.gardenPending)
        _ = state.handle(.selectionChanged(hasSelection: false))
        #expect(state.stage == .ask)
        #expect(state.handle(.chooseTapped) == [.authorize])
    }

    @Test func `A relaunch on the way to Apple's prompt resumes on the wall`() {
        let (state, effects) = opened(demoSeen: true)
        #expect(effects == [.report(.viewed(.garden))])
        #expect(state.stage == .garden)

        let (after, afterEffects) = opened(demoSeen: true, gardenSeen: true)
        #expect(afterEffects == [.report(.viewed(.ask))])
        #expect(after.stage == .ask)
    }

    @Test func `Garden events do nothing anywhere else`() {
        var (state, _) = opened()
        #expect(state.handle(.gardenBackTapped) == [])
        #expect(state.handle(.gardenFinished) == [])
        #expect(state.stage == .reminder)

        var ask = atAsk()
        #expect(ask.handle(.gardenFinished) == [])
        #expect(ask.stage == .ask)
    }

    @Test func `The garden is reported as its own analytics step`() {
        #expect(BlockingRehearsalStage.garden.analyticsStep == .rehearsalGarden)
        #expect(AnalyticsStep.rehearsalGarden.rawValue == "rehearsal_garden")
    }

    #if DEBUG
    private func seeded(_ query: String, gardenOn: Bool = true) throws -> (BlockingRehearsalState, [BlockingRehearsalEffect]) {
        var opening = BlockingRehearsalOpening(demoSeen: true, hasSelection: false, isAuthorized: true)
        opening.gardenOn = gardenOn
        opening.gardenSeen = true
        opening.debugSeed = try #require(BlockingRehearsalDebugSeed(link: "pillie://debug/plus-app-blocking-setup?\(query)"))
        var state = BlockingRehearsalState()
        let effects = state.handle(.appeared(opening))
        return (state, effects)
    }

    @Test func `The debug link opens the garden, on the wall or on her shelf`() throws {
        let (wall, effects) = try seeded("stage=garden")
        #expect(effects == [.report(.viewed(.garden))])
        #expect(wall.stage == .garden)
        #expect(BlockingRehearsalDebugSeed(link: "pillie://debug/plus-app-blocking-setup?stage=garden")?.opensOnYours == false)

        let yours = try #require(BlockingRehearsalDebugSeed(link: "pillie://debug/plus-app-blocking-setup?garden=yours"))
        #expect(yours.stage == .garden)
        #expect(yours.opensOnYours)
    }

    @Test func `A seeded ask draws the garden as still to come unless the link says it was seen`() throws {
        var (pending, _) = try seeded("stage=ask")
        #expect(pending.handle(.chooseTapped) == [.report(.viewed(.garden))])

        var (seen, _) = try seeded("stage=ask&garden=seen")
        #expect(seen.handle(.chooseTapped) == [.authorize])

        var (off, _) = try seeded("stage=ask", gardenOn: false)
        #expect(off.handle(.chooseTapped) == [.authorize])
    }
    #endif
}
