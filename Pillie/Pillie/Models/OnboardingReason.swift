//
//  OnboardingReason.swift
//  Pillie
//
//  Why she came to Pillie: the first onboarding question, one tap.
//  Raw values are persisted and sent to PostHog, so cases are only appended.
//

import Foundation

enum OnboardingReason: String, CaseIterable, Hashable, Identifiable {
    case forget
    case routine
    case doubleCheck
    case new
    case oldApp

    var id: String { rawValue }

    func localizedTitle(locale: Locale = PillieLocalization.appLocale) -> String {
        let key = switch self {
        case .forget: "onboarding.questions.why.forget"
        case .routine: "onboarding.questions.why.routine"
        case .doubleCheck: "onboarding.questions.why.double_check"
        case .new: "onboarding.questions.why.new"
        case .oldApp: "onboarding.questions.why.old_app"
        }
        return PillieLocalization.string(key, locale: locale)
    }
}
