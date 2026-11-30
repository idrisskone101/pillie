//
//  TrialEndPaywallTelemetryTests.swift
//  PillieTests
//
//  The Trial-End Paywall's funnel events (issue #169 / ADR 0007):
//  `paywall_viewed` with `source: trial_end` plus the cohort property, and the
//  purchase/restore funnel attributed to the same source. Client-level spy so
//  the exact wire payload (names + coarse values, nothing else) is pinned.
//

import XCTest

@testable import Pillie

final class TrialEndPaywallTelemetryTests: XCTestCase {
    private static var keptObjects: [AnyObject] = []

    func testTrialEndPaywallViewedCarriesTrialEndSourceAndCohort() {
        let (telemetry, client) = makeTelemetry(name: "viewed")

        telemetry.trialEndPaywallViewed(cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndPaywallViewed(cohort: .reminderOnly, terms: .legacy)

        XCTAssertEqual(client.events.map(\.name), ["paywall_viewed", "paywall_viewed"])
        XCTAssertEqual(client.events[0].properties["source"], .string("trial_end"))
        XCTAssertEqual(client.events[0].properties["surface"], .string("trial_end"))
        XCTAssertEqual(client.events[0].properties["cohort"], .string("blocker_configured"))
        XCTAssertEqual(client.events[1].properties["cohort"], .string("reminder_only"))
        XCTAssertEqual(
            client.events[0].properties["trial_terms_cohort"],
            .string("post_cutover")
        )
        XCTAssertEqual(
            client.events[1].properties["trial_terms_cohort"],
            .string("pre_cutover")
        )
        XCTAssertEqual(
            client.events[0].properties["paywall_variant"],
            .string("blocker_configured")
        )
        XCTAssertEqual(client.events[1].properties["paywall_variant"], .string("reminder_only"))
        // Only approved coarse values: source, surface, legacy cohort, terms cohort,
        // explicit variant alias, and is_plus.
        XCTAssertEqual(client.events[0].properties.count, 6)
    }

    func testKillSwitchRollbackKeepsPostCutoverCohortAndLegacyVariantKey() {
        let (telemetry, client) = makeTelemetry(name: "kill-switch-cohort")

        telemetry.trialEndPaywallViewed(
            cohort: .blockerConfigured,
            terms: .legacy,
            termsCohort: .postCutover
        )

        XCTAssertEqual(client.events[0].properties["cohort"], .string("blocker_configured"))
        XCTAssertEqual(
            client.events[0].properties["trial_terms_cohort"],
            .string("post_cutover")
        )
    }

    func testTrialEndPurchaseFunnelIsAttributedToTrialEndSource() {
        let (telemetry, client) = makeTelemetry(name: "funnel")

        telemetry.trialEndPlanSelected(plan: .annual, cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndPurchaseStarted(plan: .annual, cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndPurchaseCompleted(plan: .annual, cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndPurchaseFailed(plan: .monthly, cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndPurchaseCancelled(plan: .monthly, cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndRestoreStarted(cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndRestoreFinished(.restored, cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndRestoreFinished(.noActivePurchase, cohort: .blockerConfigured, terms: .hardPaywall)
        telemetry.trialEndContinueFreeSelected(cohort: .reminderOnly, terms: .legacy)

        XCTAssertEqual(client.events.map(\.name), [
            "paywall_plan_selected",
            "purchase_started",
            "purchase_completed",
            "purchase_failed",
            "purchase_cancelled",
            "restore_started",
            "restore_succeeded",
            "restore_completed",
            "continue_free_selected",
        ])
        for event in client.events {
            XCTAssertEqual(event.properties["source"], .string("trial_end"), event.name)
            XCTAssertEqual(event.properties["surface"], .string("trial_end"), event.name)
        }
        for event in client.events.dropLast() {
            XCTAssertEqual(
                event.properties["cohort"], .string("blocker_configured"), event.name)
            XCTAssertEqual(
                event.properties["trial_terms_cohort"],
                .string("post_cutover"),
                event.name
            )
            XCTAssertEqual(
                event.properties["paywall_variant"],
                .string("blocker_configured"),
                event.name
            )
        }
        XCTAssertEqual(client.events.last?.properties["cohort"], .string("reminder_only"))
        XCTAssertEqual(
            client.events.last?.properties["trial_terms_cohort"],
            .string("pre_cutover")
        )
        XCTAssertEqual(client.events[2].properties["plan"], .string("annual"))
        XCTAssertEqual(client.events[2].properties["result"], .string("completed"))
    }

    private func makeTelemetry(
        name: String
    ) -> (ProductAnalyticsTelemetry, TrialEndAnalyticsClientSpy) {
        let client = TrialEndAnalyticsClientSpy()
        let defaultsName = "TrialEndPaywallTelemetryTests.\(name)"
        UserDefaults().removePersistentDomain(forName: defaultsName)
        let defaults = UserDefaults(suiteName: defaultsName)!
        let analytics = AnalyticsManager(
            defaults: defaults,
            client: client,
            infoDictionary: [
                "PostHogProjectToken": "test-token",
                "PostHogHost": "https://us.i.posthog.com",
            ]
        )
        Self.keptObjects.append(defaults)
        Self.keptObjects.append(client)
        Self.keptObjects.append(analytics)
        analytics.configure()
        return (ProductAnalyticsTelemetry(analytics: analytics, isPlus: { false }), client)
    }
}

private final class TrialEndAnalyticsClientSpy: ProductAnalyticsClient {
    struct Event: Equatable {
        let name: String
        let properties: [String: AnalyticsPropertyValue]
    }

    private(set) var events: [Event] = []

    func configure(_ configuration: ProductAnalyticsConfiguration) {}

    func capture(
        event: String,
        properties: [String: AnalyticsPropertyValue],
        personProperties: [String: AnalyticsPropertyValue]
    ) {
        events.append(Event(name: event, properties: properties))
    }

    func distinctId() -> String? { nil }

    func flush() {}
}
