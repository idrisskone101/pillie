//
//  PaywallConceptExperimentTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

@MainActor
struct PaywallConceptExperimentTests {
    /// A PostHog flag value, kept `Sendable` for test arguments.
    enum FlagValue: Sendable {
        case missing
        case bool(Bool)
        case string(String)

        var raw: Any? {
            switch self {
            case .missing: nil
            case .bool(let value): value
            case .string(let value): value
            }
        }
    }

    @Test(arguments: [
        ("control", PaywallConcept.control),
        ("reviews", .reviews),
        ("garden", .garden),
        ("price_by_day", .priceByDay),
        ("lifetime", .lifetime),
    ])
    func `A known variant is the assignment`(variant: String, concept: PaywallConcept) {
        #expect(
            PaywallConceptExperiment.assignment(flagValue: variant)
                == PaywallConceptAssignment(concept: concept, isFromFlag: true)
        )
    }

    @Test(arguments: [FlagValue.missing, .bool(false), .bool(true), .string("timeline"), .string("")])
    func `Anything else is the control paywall outside the test`(flagValue: FlagValue) {
        #expect(
            PaywallConceptExperiment.assignment(flagValue: flagValue.raw)
                == PaywallConceptAssignment(concept: .control, isFromFlag: false)
        )
    }
}

/// Exposure, read off the analytics client itself.
@MainActor
struct PaywallConceptExposureTests {
    // Process-lifetime retention: see keptObjects on ProductAnalyticsTelemetryPaywallTests.
    private static var kept: [AnyObject] = []

    private let client = ProductAnalyticsSpy()
    private let analytics: AnalyticsManager

    init() throws {
        let defaults = try #require(UserDefaults(suiteName: "PaywallConceptExposureTests"))
        analytics = AnalyticsManager(
            defaults: defaults,
            client: client,
            infoDictionary: [
                "PostHogProjectToken": "test-token",
                "PostHogHost": "https://us.i.posthog.com",
            ]
        )
        Self.kept += [defaults, analytics]
        analytics.configure()
    }

    @Test(arguments: ["control", "reviews", "garden", "price_by_day", "lifetime"])
    func `An arm from the flag reports itself`(variant: String) {
        PaywallConceptEnrollment.expose(
            PaywallConceptExperiment.assignment(flagValue: variant), to: analytics
        )
        let exposures = client.events.filter { $0.name == "$feature_flag_called" }
        #expect(exposures.count == 1)
        #expect(exposures.first?.properties["$feature_flag"] == .string("paywall-concept"))
        #expect(exposures.first?.properties["$feature_flag_response"] == .string(variant))
        #expect(exposures.first?.personProperties == ["exp_paywall_concept": .string(variant)])
        #expect(client.superProperties["exp_paywall_concept"] == .string(variant))
    }

    @Test func `An install the flag never reached reports nothing`() {
        PaywallConceptEnrollment.expose(.outsideTest, to: analytics)
        PaywallConceptEnrollment.expose(nil, to: analytics)
        #expect(!client.events.contains { $0.name == "$feature_flag_called" })
        #expect(client.superProperties["exp_paywall_concept"] == nil)
    }
}
