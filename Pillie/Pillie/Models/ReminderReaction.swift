//
//  ReminderReaction.swift
//  Pillie
//
//  What she does when her reminder rings: the third onboarding question.
//  Raw values are persisted and sent to PostHog, so cases are only appended.
//

import Foundation

enum ReminderReaction: String, CaseIterable, Hashable, Identifiable {
    case rightAway
    case swipe
    case later
    case unnoticed
    case noReminder

    var id: String { rawValue }

    func localizedTitle(locale: Locale = PillieLocalization.appLocale) -> String {
        let key = switch self {
        case .rightAway: "onboarding.questions.reaction.right_away"
        case .swipe: "onboarding.questions.reaction.swipe"
        case .later: "onboarding.questions.reaction.later"
        case .unnoticed: "onboarding.questions.reaction.unnoticed"
        case .noReminder: "onboarding.questions.reaction.none"
        }
        return PillieLocalization.string(key, locale: locale)
    }
}
