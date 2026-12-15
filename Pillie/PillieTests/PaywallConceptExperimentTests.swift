//
//  PaywallConceptExperimentTests.swift
//  PillieTests
//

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

    @Test(arguments: [("control", PaywallConcept.control), ("reviews", .reviews)])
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
