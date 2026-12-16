import Testing

@testable import Pillie

/// The sample garden in front of the blocking step's two ways out: her picks' Continue, and
/// reminders only. When she asked for a garden, it leads the step instead.
struct BlockingRehearsalGardenTests {
    private func opened(
        demoSeen: Bool = false,
        hasSelection: Bool = false,
        isAuthorized: Bool = false,
        gardenOn: Bool = true,
        gardenSeen: Bool = false,
        gardenLeads: Bool = false
    ) -> (BlockingRehearsalState, [BlockingRehearsalEffect]) {
        var state = BlockingRehearsalState()
        var opening = BlockingRehearsalOpening(demoSeen: demoSeen, hasSelection: hasSelection, isAuthorized: isAuthorized)
        opening.gardenOn = gardenOn
        opening.gardenSeen = gardenSeen
        opening.gardenLeads = gardenLeads
        let effects = state.handle(.appeared(opening))
        return (state, effects)
    }

    /// Back on her picks with Screen Time allowed, as after the picker.
    private func onPicks(gardenOn: Bool = true, gardenSeen: Bool = false) -> BlockingRehearsalState {
        opened(demoSeen: true, hasSelection: true, isAuthorized: true, gardenOn: gardenOn, gardenSeen: gardenSeen).0
    }

    /// On the refused screen after Apple's "Don't Allow".
    private func refused(_ refusal: ScreenTimeRefusal = .notAllowed) -> BlockingRehearsalState {
        var (state, _) = opened(demoSeen: true)
        _ = state.handle(.chooseTapped)
        _ = state.handle(.authorizationResolved(.refused(refusal)))
        return state
    }

    @Test func `The ask asks Apple, with no garden in the way`() {
        var (state, _) = opened(demoSeen: true)
        #expect(state.stage == .ask)
        #expect(state.handle(.chooseTapped) == [.authorize])
        #expect(state.isRequesting)
    }

    @Test func `Picks' Continue opens the garden, whose button stays where Continue was`() {
        var state = onPicks()
        #expect(state.handle(.continueTapped) == [.report(.viewed(.garden))])
        #expect(state.stage == .garden)
        #expect(state.gardenFollowsPicks)
        #expect(!state.isRequesting)
    }

    @Test func `Start my garden after picks marks it seen, saves her picks and goes on`() {
        var state = onPicks()
        _ = state.handle(.continueTapped)
        #expect(state.handle(.gardenFinished) == [.persistGardenSeen, .saveAndContinue])
    }

    @Test func `Back from the garden returns to her picks, whose Continue opens it again`() {
        var state = onPicks()
        _ = state.handle(.continueTapped)
        #expect(state.handle(.gardenBackTapped) == [.report(.viewed(.picks))])
        #expect(state.stage == .picks)
        #expect(state.handle(.continueTapped) == [.report(.viewed(.garden))])
    }

    @Test func `Reminders only after a refusal opens the garden, and reports the choice only on the way out`() {
        var state = refused()
        #expect(state.handle(.remindersOnlyTapped) == [.report(.viewed(.garden))])
        #expect(state.stage == .garden)
        #expect(!state.gardenFollowsPicks)
        #expect(state.handle(.gardenFinished) == [
            .persistGardenSeen,
            .report(.choseRemindersOnly(on: .refused)),
            .useRemindersOnly,
        ])
    }

    @Test func `Back from the garden returns to the same refusal`() {
        var state = refused(.heldByAnotherApp)
        _ = state.handle(.remindersOnlyTapped)
        #expect(state.handle(.gardenBackTapped) == [.report(.viewed(.refused))])
        #expect(state.stage == .refused)
        #expect(state.refusal == .heldByAnotherApp)
    }

    @Test func `Reminders only from an allowed ask goes through the garden and back to the ask`() {
        var (state, _) = opened(demoSeen: true, isAuthorized: true)
        #expect(state.handle(.remindersOnlyTapped) == [.report(.viewed(.garden))])
        #expect(state.handle(.gardenBackTapped) == [.report(.viewed(.ask))])
        #expect(state.stage == .ask)
        _ = state.handle(.remindersOnlyTapped)
        #expect(state.handle(.gardenFinished) == [
            .persistGardenSeen,
            .report(.choseRemindersOnly(on: .ask)),
            .useRemindersOnly,
        ])
    }

    @Test func `A garden seen once, or switched off, is skipped`() {
        var seen = onPicks(gardenSeen: true)
        #expect(seen.handle(.continueTapped) == [.saveAndContinue])

        var off = onPicks(gardenOn: false)
        #expect(off.handle(.continueTapped) == [.saveAndContinue])

        var (seenRefused, _) = opened(demoSeen: true, gardenSeen: true)
        _ = seenRefused.handle(.chooseTapped)
        _ = seenRefused.handle(.authorizationResolved(.refused(.notAllowed)))
        #expect(seenRefused.handle(.remindersOnlyTapped) == [.report(.choseRemindersOnly(on: .refused)), .useRemindersOnly])
    }

    @Test func `Once she has started her garden, Back from picks' Continue leaves at once`() {
        var state = onPicks()
        _ = state.handle(.continueTapped)
        _ = state.handle(.gardenFinished)
        #expect(state.handle(.gardenBackTapped) == [.report(.viewed(.picks))])
        #expect(state.handle(.continueTapped) == [.saveAndContinue])
    }

    @Test func `Picks without Screen Time ask Apple before any garden`() {
        var (state, _) = opened(demoSeen: true, hasSelection: true, isAuthorized: false)
        #expect(state.handle(.continueTapped) == [.authorize])
    }

    @Test func `A relaunch never resumes on the garden`() {
        let (ask, askEffects) = opened(demoSeen: true)
        #expect(askEffects == [.report(.viewed(.ask))])
        #expect(ask.stage == .ask)

        let (picks, picksEffects) = opened(demoSeen: true, hasSelection: true, isAuthorized: true)
        #expect(picksEffects == [.report(.viewed(.picks))])
        #expect(picks.stage == .picks)
    }

    @Test func `Garden events do nothing anywhere else`() {
        var (state, _) = opened()
        #expect(state.handle(.gardenBackTapped) == [])
        #expect(state.handle(.gardenFinished) == [])
        #expect(state.stage == .reminder)

        var picks = onPicks()
        #expect(picks.handle(.gardenFinished) == [])
        #expect(picks.stage == .picks)
    }

    // MARK: - The garden leads

    @Test func `When she asked for a garden, it opens the step before the practice run`() {
        let (state, effects) = opened(gardenLeads: true)
        #expect(effects == [.report(.viewed(.garden))])
        #expect(state.stage == .garden)
        #expect(!state.gardenFollowsPicks)
    }

    @Test func `Start my garden from a leading garden marks it seen and opens the practice run`() {
        var (state, _) = opened(gardenLeads: true)
        #expect(state.handle(.gardenFinished) == [.persistGardenSeen, .report(.viewed(.reminder))])
        #expect(state.stage == .reminder)
    }

    @Test func `A leading garden opens onto her picks or the ask, and never plays twice`() {
        var (picks, _) = opened(demoSeen: true, hasSelection: true, isAuthorized: true, gardenLeads: true)
        #expect(picks.handle(.gardenFinished) == [.persistGardenSeen, .report(.viewed(.picks))])
        #expect(picks.handle(.continueTapped) == [.saveAndContinue])

        var (ask, _) = opened(demoSeen: true, gardenLeads: true)
        #expect(ask.handle(.gardenFinished) == [.persistGardenSeen, .report(.viewed(.ask))])
        #expect(ask.stage == .ask)
    }

    @Test func `Back from a leading garden leaves the step`() {
        var (state, _) = opened(gardenLeads: true)
        #expect(state.handle(.gardenBackTapped) == [.leaveBack])
    }

    @Test func `A garden already seen, or switched off, does not lead`() {
        let (seen, seenEffects) = opened(gardenSeen: true, gardenLeads: true)
        #expect(seenEffects == [.report(.viewed(.reminder))])
        #expect(seen.stage == .reminder)

        let (off, offEffects) = opened(gardenOn: false, gardenLeads: true)
        #expect(offEffects == [.report(.viewed(.reminder))])
        #expect(off.stage == .reminder)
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

    @Test func `The debug link opens the garden in front of the picks, on the seed or grown`() throws {
        var (garden, effects) = try seeded("stage=garden")
        #expect(effects == [.report(.viewed(.garden))])
        #expect(garden.stage == .garden)
        #expect(garden.gardenFollowsPicks)
        #expect(garden.handle(.gardenFinished) == [.persistGardenSeen, .saveAndContinue])
        #expect(BlockingRehearsalDebugSeed(link: "pillie://debug/plus-app-blocking-setup?stage=garden")?.opensGrown == false)

        let grown = try #require(BlockingRehearsalDebugSeed(link: "pillie://debug/plus-app-blocking-setup?garden=grown"))
        #expect(grown.stage == .garden)
        #expect(grown.opensGrown)
    }

    @Test func `Seeded picks draw the garden as still to come unless the link says it was seen`() throws {
        var (pending, _) = try seeded("selected=2")
        #expect(pending.handle(.continueTapped) == [.report(.viewed(.garden))])

        var (seen, _) = try seeded("selected=2&garden=seen")
        #expect(seen.handle(.continueTapped) == [.saveAndContinue])

        var (off, _) = try seeded("selected=2", gardenOn: false)
        #expect(off.handle(.continueTapped) == [.saveAndContinue])
    }
    #endif
}
