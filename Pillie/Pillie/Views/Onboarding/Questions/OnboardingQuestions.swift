//
//  OnboardingQuestions.swift
//  Pillie
//
//  The seven onboarding questions, each built from the string catalog for one
//  locale. Their order lives in `OnboardingFlow.displayOrder`.
//

import Foundation

extension OnboardingQuestion where ID == MissFrequency {
    static func missFrequency(locale: Locale = PillieLocalization.appLocale) -> Self {
        func choice(_ id: MissFrequency, _ key: String) -> OnboardingChoice<MissFrequency> {
            OnboardingChoice(
                id: id,
                title: PillieLocalization.string("onboarding.frequency.\(key).title", locale: locale),
                subtitle: PillieLocalization.string("onboarding.frequency.\(key).subtitle", locale: locale)
            )
        }
        return OnboardingQuestion(
            key: "missFrequency",
            title: PillieLocalization.string("onboarding.frequency.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.frequency.subtitle", locale: locale),
            choices: [
                choice(.rarely, "rarely"),
                choice(.sometimes, "sometimes"),
                choice(.often, "often"),
                choice(.almostDaily, "daily"),
            ]
        )
    }
}

extension OnboardingQuestion where ID == DistractionChoice {
    static func painPoints(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "painPoints",
            title: PillieLocalization.string("onboarding.personalise.pain.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.personalise.pain.subtitle", locale: locale),
            choices: DistractionChoice.allCases.map {
                OnboardingChoice(id: $0, title: $0.localizedTitle(locale: locale))
            },
            answering: .pickSeveral(
                continueTitle: PillieLocalization.string("global.action.continue", locale: locale)
            ),
            footer: PillieLocalization.string("onboarding.personalise.distraction.subtitle", locale: locale)
        )
    }
}

extension OnboardingQuestion where ID == MissFeeling {
    static func missFeeling(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "missFeeling",
            title: PillieLocalization.string("onboarding.miss_feeling.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.miss_feeling.subtitle", locale: locale),
            choices: MissFeeling.allCases.map {
                OnboardingChoice(id: $0, title: $0.localizedTitle(locale: locale))
            }
        )
    }
}

extension OnboardingQuestion where ID == DelayConsequence {
    static func goal(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "goal",
            title: PillieLocalization.string("onboarding.personalise.outcome.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.personalise.outcome.subtitle", locale: locale),
            choices: DelayConsequence.allCases.map {
                OnboardingChoice(id: $0, title: $0.localizedDesiredOutcomeTitle(locale: locale))
            }
        )
    }
}

extension OnboardingQuestion where ID == ContraceptiveMethod {
    static func method(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "method",
            title: PillieLocalization.string("onboarding.method.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.method.subtitle", locale: locale),
            choices: ContraceptiveMethod.allCases.map {
                OnboardingChoice(
                    id: $0,
                    title: $0.localizedTitle(locale: locale),
                    subtitle: $0.localizedRoutineDescriptor(locale: locale),
                    icon: .init(imageName: $0.iconImageName, size: $0.iconImageSize)
                )
            }
        )
    }
}

extension OnboardingQuestion where ID == RiskWindow {
    static func riskWindow(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "riskWindow",
            title: PillieLocalization.string("onboarding.risk_window.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.risk_window.subtitle", locale: locale),
            choices: RiskWindow.allCases.map {
                OnboardingChoice(id: $0, title: $0.localizedTitle(locale: locale))
            }
        )
    }
}

extension OnboardingQuestion where ID == AcquisitionSource {
    static func acquisitionSource(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "acquisitionSource",
            title: PillieLocalization.string("onboarding.acquisition.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.acquisition.subtitle", locale: locale),
            choices: AcquisitionSource.allCases.map {
                OnboardingChoice(id: $0, title: $0.localizedTitle(locale: locale))
            },
            skipTitle: PillieLocalization.string("global.action.not_now", locale: locale)
        )
    }
}
