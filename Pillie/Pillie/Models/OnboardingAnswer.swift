//
//  OnboardingAnswer.swift
//  Pillie
//
//  One answer to an onboarding question, as PostHog gets it: the question's
//  step and the answer's raw value, on the event and on the person. Every
//  answer is sent; only ATT gates tracking, and this is not tracking.
//

import Foundation

enum OnboardingAnswer: Equatable {
    case reason(OnboardingReason)
    /// Pick several. Sent in the question's order, comma separated.
    case pulls(Set<DistractionChoice>)
    case reminderReaction(ReminderReaction)
    case help(OnboardingHelp)

    var step: AnalyticsStep {
        switch self {
        case .reason: .reason
        case .pulls: .painPoints
        case .reminderReaction: .reminderReaction
        case .help: .helpPick
        }
    }

    var value: String {
        switch self {
        case .reason(let reason): reason.rawValue
        case .pulls(let picked): DistractionChoice.allCases.filter(picked.contains).map(\.rawValue).joined(separator: ",")
        case .reminderReaction(let reaction): reaction.rawValue
        case .help(let help): help.rawValue
        }
    }

    /// The person property that keeps her latest answer, so funnels can break down by it.
    var personProperty: String { "onboarding_\(step.rawValue)" }
}
