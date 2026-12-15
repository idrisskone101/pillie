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

    static let outsideTest = PaywallConceptAssignment(concept: .control, isFromFlag: false)

    /// What a paywall shows her. Where the concept cannot show, she gets the
    /// control paywall outside the test.
    func offered(in locale: Locale, garden: PaywallGardenSnapshot) -> PaywallConceptAssignment {
        let shows = switch concept {
        case .control, .priceByDay: true
        // In longer languages these push the buy button off the screen.
        case .reviews, .lifetime: locale.language.languageCode == .english
        case .garden: garden.growing != nil
        }
        return shows ? self : .outsideTest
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
        PaywallConceptExperiment.flag.expose(assignment.concept.rawValue, to: analytics)
    }
}
