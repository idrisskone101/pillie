//
//  PaywallConceptExperiment.swift
//  Pillie
//

import Foundation

enum PaywallConceptExperiment {
    static let name = "paywall_concept_v1"
    static let flag = ExperimentFlag(key: "paywall-concept", property: "exp_paywall_concept")

    /// No flag yet, an inactive flag, or an unknown variant gives the control
    /// paywall outside the test.
    static func assignment(flagValue: Any?) -> PaywallConceptAssignment {
        guard let variant = flagValue as? String,
              let concept = PaywallConcept(rawValue: variant)
        else { return .outsideTest }
        return PaywallConceptAssignment(concept: concept, isFromFlag: true)
    }
}

/// What the paywall_concept_v1 test changes on a hard-terms paywall board. Raw
/// values are the PostHog variant keys of the `paywall-concept` flag.
enum PaywallConcept: String {
    case control
    /// App Store reviews between the Plus rows and the plans.
    case reviews
    /// Her living plants and streak in one card: under the days left of a trial,
    /// and in place of the trial-ended stat tiles.
    case garden
    /// The yearly price split over the days of the year, on the Year row's badge.
    case priceByDay = "price_by_day"
    /// Lifetime as a third plan, when the offering has one.
    case lifetime
}

struct PaywallConceptAssignment: Equatable {
    let concept: PaywallConcept
    /// The concept came from the experiment, so a viewed board counts as exposure.
    let isFromFlag: Bool
    /// Who sees the board, set once one is offered.
    var audience: PaywallConceptAudience? = nil

    static let outsideTest = PaywallConceptAssignment(concept: .control, isFromFlag: false)

    /// What a paywall shows her. Where the concept cannot show, she gets the
    /// control paywall outside the test.
    func offered(in locale: Locale, garden: PaywallGardenSnapshot) -> PaywallConceptAssignment {
        let audience = PaywallConceptAudience(
            language: locale.language.languageCode?.identifier,
            hasLivingPlant: garden.growing != nil
        )
        let shows = switch concept {
        case .control, .priceByDay: true
        // In longer languages these push the buy button off the screen.
        case .reviews, .lifetime: audience.language == "en"
        case .garden: audience.hasLivingPlant
        }
        guard shows else { return .outsideTest }
        var offered = self
        offered.audience = audience
        return offered
    }
}

/// What decides whether an arm can show. Every arm reports it, control included,
/// so an arm can be read against the control users who could have seen it.
struct PaywallConceptAudience: Equatable {
    /// The language the paywall's copy is in.
    let language: String?
    let hasLivingPlant: Bool

    var properties: [String: AnalyticsPropertyValue] {
        var properties: [String: AnalyticsPropertyValue] = [
            "paywall_concept_has_living_plant": .bool(hasLivingPlant)
        ]
        properties["paywall_concept_language"] = language.map(AnalyticsPropertyValue.string)
        return properties
    }
}

/// Reads the concept for a paywall that is opening and reports its exposure.
enum PaywallConceptEnrollment {
    static func current() -> PaywallConceptAssignment {
        PaywallConceptExperiment.assignment(flagValue: PaywallConceptExperiment.flag.value())
    }

    /// Call when a board is viewed, with the assignment it carries.
    static func expose(_ assignment: PaywallConceptAssignment?, to analytics: AnalyticsManager = .shared) {
        guard let assignment, assignment.isFromFlag else { return }
        PaywallConceptExperiment.flag.expose(
            assignment.concept.rawValue,
            traits: assignment.audience?.properties ?? [:],
            to: analytics
        )
    }
}
