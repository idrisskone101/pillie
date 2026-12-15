//
//  PaywallConceptExperiment.swift
//  Pillie
//

import Foundation

enum PaywallConceptExperiment {
    static let name = "paywall_concept_v1"
    static let flagKey = "paywall-concept"

    /// No flag yet, an inactive flag, or an unknown variant gives the control
    /// paywall outside the test.
    static func assignment(flagValue: Any?) -> PaywallConceptAssignment {
        guard let variant = flagValue as? String,
              let concept = PaywallConcept(rawValue: variant)
        else { return .outsideTest }
        return PaywallConceptAssignment(concept: concept, isFromFlag: true)
    }
}

/// What the paywall_concept_v1 test adds to a hard-terms paywall board. Raw
/// values are the PostHog variant keys of the `paywall-concept` flag.
enum PaywallConcept: String {
    case control
    /// An App Store review above the plans.
    case reviews
}

struct PaywallConceptAssignment: Equatable {
    let concept: PaywallConcept
    /// The concept came from the experiment, so a viewed board counts as exposure.
    let isFromFlag: Bool

    static let outsideTest = PaywallConceptAssignment(concept: .control, isFromFlag: false)
}

/// Reads the concept for a paywall that is opening and reports its exposure.
enum PaywallConceptEnrollment {
    #if DEBUG
    /// QA pin from `?paywallConcept=` on a debug link. It stands in for the flag value.
    static let debugOverrideKey = "debug_paywall_concept"
    #endif

    static func current() -> PaywallConceptAssignment {
        let analytics = AnalyticsManager.shared
        guard analytics.isAnalyticsEnabled else { return .outsideTest }
        var flagValue = analytics.featureFlag(PaywallConceptExperiment.flagKey)
        #if DEBUG
        if let pinned = UserDefaults.standard.string(forKey: debugOverrideKey) {
            flagValue = pinned
        }
        #endif
        return PaywallConceptExperiment.assignment(flagValue: flagValue)
    }

    /// Call when a board with `takesConcept` is viewed, control included. Only
    /// an experiment arm is reported, so an install the flag never reached
    /// stays out of the test.
    static func expose(_ assignment: PaywallConceptAssignment) {
        guard assignment.isFromFlag else { return }
        let variant = assignment.concept.rawValue
        let arm: [String: AnalyticsPropertyValue] = ["exp_paywall_concept": .string(variant)]
        let analytics = AnalyticsManager.shared
        analytics.captureFeatureFlagCalled(
            PaywallConceptExperiment.flagKey,
            response: variant,
            personProperties: arm
        )
        analytics.registerSuperProperties(arm)
    }
}
