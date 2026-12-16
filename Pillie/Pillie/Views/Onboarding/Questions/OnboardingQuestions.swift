//
//  OnboardingQuestions.swift
//  Pillie
//
//  The onboarding questions, each built from the string catalog for one
//  locale. Their order lives in `OnboardingFlow.displayOrder`.
//

import Foundation

extension OnboardingQuestion where ID == OnboardingReason {
    static func reason(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "reason",
            title: PillieLocalization.string("onboarding.questions.why.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.questions.why.subtitle", locale: locale),
            choices: OnboardingReason.allCases.map {
                OnboardingChoice(id: $0, title: $0.localizedTitle(locale: locale))
            }
        )
    }
}

extension OnboardingQuestion where ID == DistractionChoice {
    static func painPoints(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "painPoints",
            title: PillieLocalization.string("onboarding.personalise.pain.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.personalise.pain.subtitle", locale: locale),
            choices: DistractionChoice.allCases.filter { !$0.isOther }.map {
                OnboardingChoice(id: $0, title: $0.localizedQuestionTitle(locale: locale))
            },
            answering: .pickSeveral(
                continueTitle: PillieLocalization.string("global.action.continue", locale: locale)
            )
        )
    }
}

extension OnboardingQuestion where ID == ReminderReaction {
    static func reminderReaction(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "reminderReaction",
            title: PillieLocalization.string("onboarding.questions.reaction.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.questions.reaction.subtitle", locale: locale),
            choices: ReminderReaction.allCases.map {
                OnboardingChoice(id: $0, title: $0.localizedTitle(locale: locale))
            }
        )
    }
}

extension OnboardingQuestion where ID == OnboardingHelp {
    static func helpPick(locale: Locale = PillieLocalization.appLocale) -> Self {
        OnboardingQuestion(
            key: "helpPick",
            title: PillieLocalization.string("onboarding.questions.help.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.questions.help.subtitle", locale: locale),
            choices: OnboardingHelp.allCases.map {
                OnboardingChoice(id: $0, title: $0.localizedTitle(locale: locale))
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
                    subtitle: $0.localizedCardDetail(locale: locale),
                    icon: .init(imageName: $0.iconImageName, size: $0.iconImageSize)
                )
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
