//
//  ExperimentFlag.swift
//  Pillie
//

import Foundation

/// The PostHog flag behind one experiment: reads this install's value and
/// reports its exposure.
struct ExperimentFlag {
    let key: String
    /// The event and person property that carries the arm, `exp_<experiment>`.
    let property: String

    #if DEBUG
    /// QA pin from a debug link. It stands in for the flag value.
    var debugPinKey: String { "debug_" + key.replacingOccurrences(of: "-", with: "_") }
    #endif

    func value() -> Any? {
        let analytics = AnalyticsManager.shared
        guard analytics.isAnalyticsEnabled else { return nil }
        #if DEBUG
        if let pinned = UserDefaults.standard.string(forKey: debugPinKey) { return pinned }
        #endif
        return analytics.featureFlag(key)
    }

    /// Call when the experiment's surface shows, control included, and only
    /// for an arm the flag gave: an install it never reached stays out of the test.
    /// `traits` go on the exposure and, like the arm, on every event after it.
    func expose(
        _ variant: String,
        traits: [String: AnalyticsPropertyValue] = [:],
        to analytics: AnalyticsManager = .shared
    ) {
        let arm: [String: AnalyticsPropertyValue] = [property: .string(variant)]
        analytics.captureFeatureFlagCalled(key, response: variant, personProperties: arm, traits: traits)
        analytics.registerSuperProperties(arm.merging(traits) { $1 })
    }
}
