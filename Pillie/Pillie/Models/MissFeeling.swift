//
//  MissFeeling.swift
//  Pillie
//
//  How remembering late feels. A committed onboarding answer, single-select,
//  ordered mild first. Personalization only: it does not change the plan.
//  Raw values are persisted, so cases must only ever be appended.
//

import Foundation

enum MissFeeling: String, CaseIterable, Hashable, Identifiable {
    case notMuch
    case annoying
    case stressful
    case doubleCheck
    case onMyMind
    case worry

    var id: String { rawValue }

    func localizedTitle(locale: Locale = PillieLocalization.appLocale) -> String {
        let key = switch self {
        case .notMuch: "onboarding.miss_feeling.not_much"
        case .annoying: "onboarding.miss_feeling.annoying"
        case .stressful: "onboarding.miss_feeling.stressful"
        case .doubleCheck: "onboarding.miss_feeling.double_check"
        case .onMyMind: "onboarding.miss_feeling.on_my_mind"
        case .worry: "onboarding.miss_feeling.worry"
        }
        return PillieLocalization.string(key, locale: locale)
    }
}
