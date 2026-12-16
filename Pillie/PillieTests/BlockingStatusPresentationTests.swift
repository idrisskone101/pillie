//
//  BlockingStatusPresentationTests.swift
//  PillieTests
//

import XCTest

@testable import Pillie

final class BlockingStatusPresentationTests: XCTestCase {
    func testSettingsToggleStatusFollowsEnabledPreference() {
        let english = Locale(identifier: "en")

        XCTAssertEqual(
            SettingsPresentation.blockingToggleStatus(isEnabled: true, locale: english),
            "On"
        )
        XCTAssertEqual(
            SettingsPresentation.blockingToggleStatus(isEnabled: false, locale: english),
            "Off"
        )
    }

    // MARK: - Mapping from completion state

    func testActivatedUserShowsActivePresentation() {
        XCTAssertEqual(
            BlockingStatusPresentation.make(outcome: .protectionPlanActivated, isEntitled: true),
            .active
        )
    }

    func testReminderOnlyEntitledUserShowsIncompleteEntitledPresentation() {
        XCTAssertEqual(
            BlockingStatusPresentation.make(outcome: .reminderOnly, isEntitled: true),
            .incompleteEntitled
        )
    }

    func testReminderOnlyFreeUserShowsIncompleteFreePresentation() {
        XCTAssertEqual(
            BlockingStatusPresentation.make(outcome: .reminderOnly, isEntitled: false),
            .incompleteFree
        )
    }

    // MARK: - When to surface the enable-blocking-later prompt

    func testActivatedUserDoesNotSeeEnableBlockingPrompt() {
        XCTAssertFalse(BlockingStatusPresentation.active.showsEnableBlockingPrompt)
    }

    func testReminderOnlyUsersSeeEnableBlockingPrompt() {
        XCTAssertTrue(BlockingStatusPresentation.incompleteEntitled.showsEnableBlockingPrompt)
        XCTAssertTrue(BlockingStatusPresentation.incompleteFree.showsEnableBlockingPrompt)
    }

    // MARK: - Card content

    func testActivatedPresentationHasNoCardContent() {
        XCTAssertNil(BlockingStatusCardContent.make(for: .active))
    }

    func testEntitledIncompleteStripSaysNotSetUpAndOffersSetup() throws {
        let english = Locale(identifier: "en_US")
        let card = try XCTUnwrap(
            BlockingStatusCardContent.make(for: .incompleteEntitled, locale: english)
        )

        XCTAssertEqual(card.title, "App blocking isn’t set up")
        XCTAssertEqual(card.ctaTitle, "Set it up")
        XCTAssertFalse(card.isLocked)
    }

    func testPlusSetupHoldHidesOnlyTheEntitledSetupCard() throws {
        let english = Locale(identifier: "en_US")

        XCTAssertNil(BlockingStatusCardContent.make(
            for: .incompleteEntitled,
            heldForPlusSetup: true,
            locale: english
        ))
        XCTAssertNotNil(BlockingStatusCardContent.make(
            for: .incompleteFree,
            heldForPlusSetup: true,
            locale: english
        ))
    }

    func testFreeIncompleteStripSaysNotSetUpAndOffersPlus() throws {
        let english = Locale(identifier: "en_US")
        let card = try XCTUnwrap(
            BlockingStatusCardContent.make(for: .incompleteFree, locale: english)
        )

        XCTAssertEqual(card.title, "App blocking isn’t set up")
        XCTAssertEqual(card.ctaTitle, "Add app blocking")
        XCTAssertTrue(card.isLocked)
    }
}
