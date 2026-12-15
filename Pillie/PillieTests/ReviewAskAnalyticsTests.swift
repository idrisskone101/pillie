//
//  ReviewAskAnalyticsTests.swift
//  PillieTests
//
//  The review ask's two events (ADR 0010): which moment asked, and where Rate Pillie was
//  tapped. Nothing else rides them.
//

import Foundation
import Testing

@testable import Pillie

struct ReviewAskAnalyticsTests {
    @Test func `the events keep their names`() {
        #expect(AnalyticsEvent.reviewRequested.rawValue == "review_requested")
        #expect(AnalyticsEvent.ratePillieTapped.rawValue == "rate_pillie_tapped")
    }

    @Test func `the old card's events are gone`() {
        let names = Set(AnalyticsEvent.allCases.map(\.rawValue))
        #expect(names.contains { $0.hasPrefix("review_prompt_") } == false)
    }

    @Test(arguments: ReviewAsk.Moment.allCases)
    func `a review request carries its moment`(moment: ReviewAsk.Moment) {
        let properties = AnalyticsPayload(.isPlus(true), .reviewMoment(moment)).properties
        #expect(Set(properties.keys) == ["is_plus", "moment"])
        #expect(properties["moment"] == .string(moment.rawValue))
    }

    @Test func `moments read as their analytics names`() {
        #expect(ReviewAsk.Moment.allCases.map(\.rawValue) == ["gift_claimed", "early_streak", "first_seed"])
    }

    @Test func `Rate Pillie carries where it was tapped`() {
        #expect(AnalyticsPayload(.source(.settings)).properties["source"] == .string("settings"))
        #expect(AnalyticsPayload(.source(.whatsNew)).properties["source"] == .string("whats_new"))
    }
}
