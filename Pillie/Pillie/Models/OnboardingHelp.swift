//
//  OnboardingHelp.swift
//  Pillie
//
//  The Pillie feature she wants most: the last onboarding question. It picks
//  the line that leads her plan and whether the sample garden comes before
//  the blocking practice run. Raw values are persisted and sent to PostHog,
//  so cases are only appended.
//

import Foundation

enum OnboardingHelp: String, CaseIterable, Hashable, Identifiable {
    case keepRinging
    case pauseApps
    case streak
    case garden
    case remindersOnly

    var id: String { rawValue }

    /// The sample garden plays before the blocking practice run.
    var leadsWithGarden: Bool { self == .garden }

    func localizedTitle(locale: Locale = PillieLocalization.appLocale) -> String {
        let key = switch self {
        case .keepRinging: "onboarding.questions.help.keep_ringing"
        case .pauseApps: "onboarding.questions.help.pause_apps"
        case .streak: "onboarding.questions.help.streak"
        case .garden: "onboarding.questions.help.garden"
        case .remindersOnly: "onboarding.questions.help.reminders_only"
        }
        return PillieLocalization.string(key, locale: locale)
    }

    /// The first line of her plan. Pausing apps leads with the plan's own app line.
    func planLead(locale: Locale = PillieLocalization.appLocale) -> String {
        let key = switch self {
        case .keepRinging: "onboarding.plan.lead.keep_ringing"
        case .pauseApps: "onboarding.blocking_setup.subtitle"
        case .streak: "onboarding.plan.lead.streak"
        case .garden: "onboarding.plan.lead.garden"
        case .remindersOnly: "onboarding.plan.lead.reminders_only"
        }
        return PillieLocalization.string(key, locale: locale)
    }
}
