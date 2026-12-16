//
//  ProtectionPlanCalibrationAnswersTests.swift
//  PillieTests
//
//  Covers the second plan-question slice (#76): the Draft Blocked App Choice
//  answer model, plus the committed-answer behavior of the Protection Plan
//  Onboarding value core for that answer — selection semantics,
//  persistence, and back-navigation restore. Value types only, so there is no
//  main-actor `@Observable` deinit hazard in the test host.
//

import XCTest

@testable import Pillie

final class ProtectionPlanCalibrationAnswersTests: XCTestCase {
    private var defaults: UserDefaults!
    private var suiteName: String!

    override func setUp() {
        super.setUp()
        suiteName = "ProtectionPlanCalibrationAnswersTests-\(UUID().uuidString)"
        defaults = UserDefaults(suiteName: suiteName)!
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suiteName)
        defaults = nil
        suiteName = nil
        super.tearDown()
    }

    // MARK: - DraftBlockedAppChoice (multi-select, grouped answer)

    func testDraftBlockedAppsExposeGroupedCategoriesThenAppsThenOther() {
        // Grouped: broad distraction categories, then specific apps, then the Other
        // catch-all (Superdesign "Draft Blocked Apps" + chip-interaction drafts).
        XCTAssertEqual(
            DraftBlockedAppChoice.categories.map(\.title),
            ["Short videos", "Social feeds", "Messages", "Games"]
        )
        XCTAssertEqual(
            DraftBlockedAppChoice.apps.map(\.title),
            ["TikTok", "Instagram", "YouTube", "X", "Snapchat"]
        )
        XCTAssertTrue(DraftBlockedAppChoice.allCases.contains(.other))
    }

    func testDraftBlockedAppsGroupsArePartitionedAndComplete() {
        // Every case belongs to exactly one rendered group, and the grouped accessors
        // plus Other cover every case with no overlap.
        let grouped = DraftBlockedAppChoice.categories
            + DraftBlockedAppChoice.apps
            + [.other]
        XCTAssertEqual(Set(grouped), Set(DraftBlockedAppChoice.allCases))
        XCTAssertEqual(grouped.count, DraftBlockedAppChoice.allCases.count, "Groups must not overlap.")

        for category in DraftBlockedAppChoice.categories {
            XCTAssertEqual(category.group, .category)
        }
        for app in DraftBlockedAppChoice.apps {
            XCTAssertEqual(app.group, .app)
        }
        XCTAssertEqual(DraftBlockedAppChoice.other.group, .other)
    }

    func testDraftBlockedAppsOtherIsTheTrailingCatchAll() {
        XCTAssertTrue(DraftBlockedAppChoice.other.isOther)
        XCTAssertEqual(DraftBlockedAppChoice.allCases.last, .other)
        XCTAssertEqual(DraftBlockedAppChoice.allCases.filter(\.isOther), [.other])
    }

    func testDraftBlockedAppsRawValuesRoundTripForPersistence() {
        XCTAssertEqual(DraftBlockedAppChoice.tiktok.rawValue, "tiktok")
        XCTAssertEqual(DraftBlockedAppChoice.shortVideos.rawValue, "shortVideos")
        for choice in DraftBlockedAppChoice.allCases {
            XCTAssertEqual(DraftBlockedAppChoice(rawValue: choice.rawValue), choice)
        }
    }

    // MARK: - Committed answers on the state core

    func testNewStateHasNoCommittedCalibrationAnswers() {
        let state = ProtectionPlanOnboardingState()
        XCTAssertTrue(state.draftBlockedApps.isEmpty)
    }

    func testRecordingDraftBlockedAppsCommitsTheMultiSelectAnswer() {
        var state = ProtectionPlanOnboardingState()
        state.recordDraftBlockedApps([.shortVideos, .tiktok, .other])
        XCTAssertEqual(state.draftBlockedApps, [.shortVideos, .tiktok, .other])
    }

    func testRecordingDraftBlockedAppsReplacesThePreviousSelection() {
        var state = ProtectionPlanOnboardingState()
        state.recordDraftBlockedApps([.tiktok, .instagram])
        state.recordDraftBlockedApps([.games])
        XCTAssertEqual(state.draftBlockedApps, [.games])
    }

    // MARK: - Persistence / interruption

    func testCommittedCalibrationAnswersSurviveAppInterruption() {
        var state = ProtectionPlanOnboardingState()
        state.recordDraftBlockedApps([.socialFeeds, .snapchat, .other])
        ProtectionPlanOnboardingStore.save(state, to: defaults)

        let resumed = ProtectionPlanOnboardingStore.load(from: defaults)
        XCTAssertEqual(resumed.draftBlockedApps, [.socialFeeds, .snapchat, .other])
    }

    func testFreshDefaultsLoadWithNoCalibrationAnswers() {
        let loaded = ProtectionPlanOnboardingStore.load(from: defaults)
        XCTAssertTrue(loaded.draftBlockedApps.isEmpty)
    }

    // MARK: - Back navigation restores committed answers

    func testCalibrationAnswersAreRestoredWhenSteppingBackAndForward() {
        // The user commits Draft Blocked Apps, then steps back: the committed answer
        // must still be there to re-seed the screen.
        var state = ProtectionPlanOnboardingState(currentStep: .draftBlockedApps)
        state.recordDraftBlockedApps([.instagram, .games])

        state.goBack()
        XCTAssertEqual(state.currentStep, .riskWindow)
        state.advance()
        XCTAssertEqual(state.currentStep, .draftBlockedApps)
        XCTAssertEqual(state.draftBlockedApps, [.instagram, .games], "Stepping back must not erase a committed answer.")
    }
}
