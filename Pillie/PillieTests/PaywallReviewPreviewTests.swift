//
//  PaywallReviewPreviewTests.swift
//  PillieTests
//

import Foundation
import StoreKit
import Testing

@testable import Pillie

struct PaywallReviewPreviewTests {
    private let now = Date(timeIntervalSince1970: 1_797_400_000)

    private func board(_ preview: PaywallReviewPreview) -> HonestPaywallBoard? {
        preview.board(now: now, calendar: Calendar(identifier: .gregorian))
    }

    @Test(arguments: PaywallReviewPreview.allCases)
    func everyRowOpensTheHardTrialEndWallWithItsOwnArm(_ preview: PaywallReviewPreview) {
        let board = board(preview)
        #expect(board?.moment == .trialEnded(.hardPaywall))
        #expect(board?.concept == preview.concept)
    }

    @Test(arguments: PaywallReviewPreview.allCases)
    func noRowCountsAsExposure(_ preview: PaywallReviewPreview) {
        #expect(board(preview)?.exposure?.isFromFlag == false)
    }

    @Test func everyArmOfTheTestHasARow() {
        let concepts = Set(PaywallReviewPreview.allCases.map(\.concept.rawValue))
        #expect(concepts == ["control", "reviews", "garden", "price_by_day", "lifetime"])
    }

    @Test func theFreeWeekRowsCoverEveryExtendPlan() {
        let products = Set(PaywallReviewPreview.allCases.compactMap(\.extendProductID))
        #expect(products == SubscriptionManager.extendAnnualProductIDs)
    }

    @Test func theLinkIsClosedOnlyOnTheAppStore() {
        #expect(!PaywallReviewAccess.isOpen(in: .production))
        #expect(PaywallReviewAccess.isOpen(in: .sandbox))
        #expect(PaywallReviewAccess.isOpen(in: .xcode))
    }
}
