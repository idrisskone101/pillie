//
//  ProtectionPlanQuestionAnswersTests.swift
//  PillieTests
//
//  Covers the onboarding question answers: the Distraction Choice model plus the
//  committed reason, pulls, reminder reaction and help answers on the Protection
//  Plan Onboarding value core — selection semantics, persistence, and
//  back-navigation restore. Value types only, so there is no main-actor
//  `@Observable` deinit hazard in the test host.
//

import XCTest

@testable import Pillie

final class ProtectionPlanQuestionAnswersTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "ProtectionPlanQuestionAnswersTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    // MARK: - DistractionChoice (multi-select answer)

    func testDistractionChoiceExposesEveryDesignOptionIncludingOther() {
        // Matches the Superdesign "Distraction Choices" draft: concrete apps,
        // behaviours, then a trailing Other catch-all.
        let titles = DistractionChoice.allCases.map(\.title)
        XCTAssertEqual(
            titles,
            [
                "TikTok", "Instagram", "YouTube", "Messages",
                "I swipe reminders away", "My days are all over the place", "It just slips my mind", "Other"
            ]
        )
        XCTAssertTrue(DistractionChoice.allCases.contains(.other))
    }

    func testDistractionChoiceOtherIsTheTrailingCatchAll() {
        XCTAssertTrue(DistractionChoice.other.isOther)
        XCTAssertEqual(DistractionChoice.allCases.last, .other)
        XCTAssertEqual(DistractionChoice.allCases.filter(\.isOther), [.other])
    }

    func testDistractionChoiceRawValuesRoundTripForPersistence() {
        XCTAssertEqual(DistractionChoice.tiktok.rawValue, "tiktok")
        XCTAssertEqual(DistractionChoice.other.rawValue, "other")
        for choice in DistractionChoice.allCases {
            XCTAssertEqual(DistractionChoice(rawValue: choice.rawValue), choice)
        }
    }

    func testDistractionChoiceEveryOptionHasARowSymbol() {
        for choice in DistractionChoice.allCases {
            XCTAssertFalse(choice.symbolName.isEmpty, "\(choice) needs a row icon.")
        }
    }

    // MARK: - Committed answers on the state core

    func testNewStateHasNoCommittedAnswers() {
        let state = ProtectionPlanOnboardingState()
        XCTAssertNil(state.reason)
        XCTAssertTrue(state.distractionChoices.isEmpty)
        XCTAssertNil(state.reminderReaction)
        XCTAssertNil(state.help)
    }

    func testRecordingDistractionChoicesCommitsTheMultiSelectAnswer() {
        var state = ProtectionPlanOnboardingState()
        state.recordDistractionChoices([.tiktok, .forget, .other])
        XCTAssertEqual(state.distractionChoices, [.tiktok, .forget, .other])
    }

    func testRecordingDistractionChoicesReplacesThePreviousSelection() {
        var state = ProtectionPlanOnboardingState()
        state.recordDistractionChoices([.tiktok, .instagram])
        state.recordDistractionChoices([.messages])
        XCTAssertEqual(state.distractionChoices, [.messages])
    }

    func testRecordingASingleSelectAnswerKeepsTheLatestPick() {
        var state = ProtectionPlanOnboardingState()
        state.recordReason(.forget)
        state.recordReason(.oldApp)
        state.recordReminderReaction(.swipe)
        state.recordReminderReaction(.later)
        state.recordHelp(.streak)
        state.recordHelp(.garden)

        XCTAssertEqual(state.reason, .oldApp)
        XCTAssertEqual(state.reminderReaction, .later)
        XCTAssertEqual(state.help, .garden)
    }

    // MARK: - Persistence / interruption

    func testCommittedQuestionAnswersSurviveAppInterruption() {
        var state = ProtectionPlanOnboardingState()
        state.recordReason(.doubleCheck)
        state.recordDistractionChoices([.youtube, .busy])
        state.recordReminderReaction(.unnoticed)
        state.recordHelp(.pauseApps)
        ProtectionPlanOnboardingStore.save(state, to: defaults)

        let resumed = ProtectionPlanOnboardingStore.load(from: defaults)
        XCTAssertEqual(resumed.reason, .doubleCheck)
        XCTAssertEqual(resumed.distractionChoices, [.youtube, .busy])
        XCTAssertEqual(resumed.reminderReaction, .unnoticed)
        XCTAssertEqual(resumed.help, .pauseApps)
    }

    func testAnswersArePersistedAsTheirRawValuesUnderStableKeys() {
        ProtectionPlanOnboardingStore.save(
            ProtectionPlanOnboardingState(reason: .new, reminderReaction: .noReminder, help: .keepRinging),
            to: defaults
        )

        XCTAssertEqual(defaults.string(forKey: "protectionPlanOnboardingReason"), "new")
        XCTAssertEqual(defaults.string(forKey: "protectionPlanOnboardingReminderReaction"), "noReminder")
        XCTAssertEqual(defaults.string(forKey: "protectionPlanOnboardingHelp"), "keepRinging")
    }

    func testClearingAnAnswerRemovesItsPersistedValue() {
        var state = ProtectionPlanOnboardingState(reason: .routine, reminderReaction: .rightAway, help: .remindersOnly)
        ProtectionPlanOnboardingStore.save(state, to: defaults)
        state.recordReason(nil)
        state.recordReminderReaction(nil)
        state.recordHelp(nil)
        ProtectionPlanOnboardingStore.save(state, to: defaults)

        XCTAssertNil(defaults.object(forKey: ProtectionPlanOnboardingStore.Keys.reason))
        XCTAssertNil(defaults.object(forKey: ProtectionPlanOnboardingStore.Keys.reminderReaction))
        XCTAssertNil(defaults.object(forKey: ProtectionPlanOnboardingStore.Keys.help))
        let loaded = ProtectionPlanOnboardingStore.load(from: defaults)
        XCTAssertNil(loaded.reason)
        XCTAssertNil(loaded.reminderReaction)
        XCTAssertNil(loaded.help)
    }

    func testUnknownPersistedAnswersLoadAsUnanswered() {
        defaults.set("bored", forKey: ProtectionPlanOnboardingStore.Keys.reason)
        defaults.set("panicked", forKey: ProtectionPlanOnboardingStore.Keys.reminderReaction)
        defaults.set("confetti", forKey: ProtectionPlanOnboardingStore.Keys.help)

        let loaded = ProtectionPlanOnboardingStore.load(from: defaults)
        XCTAssertNil(loaded.reason)
        XCTAssertNil(loaded.reminderReaction)
        XCTAssertNil(loaded.help)
    }

    func testFreshDefaultsLoadWithNoCommittedQuestionAnswers() {
        let loaded = ProtectionPlanOnboardingStore.load(from: defaults)
        XCTAssertNil(loaded.reason)
        XCTAssertTrue(loaded.distractionChoices.isEmpty)
        XCTAssertNil(loaded.reminderReaction)
        XCTAssertNil(loaded.help)
    }

    // MARK: - Back navigation restores committed answers

    func testCommittedAnswersAreRestoredWhenSteppingBackAndForward() {
        // Mirrors the user committing Distraction Choices, moving on, then going
        // back: the committed answers must still be there to re-seed the screen.
        var state = ProtectionPlanOnboardingState(currentStep: .distractionChoices)
        state.recordDistractionChoices([.instagram, .snooze])
        state.advance()
        state.recordHelp(.streak)

        state.goBack() // back to distractionChoices
        XCTAssertEqual(state.currentStep, .distractionChoices)
        XCTAssertEqual(state.distractionChoices, [.instagram, .snooze])
        XCTAssertEqual(state.help, .streak, "Stepping back must not erase a committed answer.")
    }
}
