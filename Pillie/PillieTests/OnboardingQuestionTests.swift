//
//  OnboardingQuestionTests.swift
//  PillieTests
//
//  The onboarding questions as data, and what a tap on a card does. Value types
//  only, so nothing here hosts a view.
//

import Foundation
import Testing

@testable import Pillie

struct OnboardingQuestionTests {
    private let english = Locale(identifier: "en")

    // MARK: - Tap and go

    @Test func aTapAndGoTapPicksTheCardAndAnswersWithIt() {
        var selection = OnboardingChoiceSelection<OnboardingReason>(picksSeveral: false)

        #expect(selection.tap(.forget) == .answered(.forget))
        #expect(selection.picked == [.forget])
        #expect(selection.answer == .forget)
        #expect(selection.stepsBack(.routine))
        #expect(!selection.stepsBack(.forget))
    }

    @Test func tapsDuringTheHoldAreIgnored() {
        var selection = OnboardingChoiceSelection<OnboardingReason>(picksSeveral: false)
        _ = selection.tap(.forget)

        #expect(selection.tap(.routine) == .ignored)
        #expect(selection.tap(.forget) == .ignored)
        #expect(selection.picked == [.forget])
        #expect(selection.answer == .forget)
    }

    @Test func comingBackShowsTheEarlierPickAndAnyTapAnswersAgain() {
        let returning = OnboardingChoiceSelection<ContraceptiveMethod>(picksSeveral: false, picked: [.patch])
        #expect(returning.picked == [.patch])
        #expect(returning.answer == nil)
        #expect(!returning.stepsBack(.pill))

        var sameCard = returning
        #expect(sameCard.tap(.patch) == .answered(.patch))

        var otherCard = returning
        #expect(otherCard.tap(.ring) == .answered(.ring))
        #expect(otherCard.picked == [.ring])
    }

    // MARK: - Pick several

    @Test func pickSeveralTogglesCardsAndContinuesOnceAnythingIsPicked() {
        var selection = OnboardingChoiceSelection<DistractionChoice>(picksSeveral: true)
        #expect(!selection.canContinue)

        #expect(selection.tap(.instagram) == .toggled)
        #expect(selection.tap(.snooze) == .toggled)
        #expect(selection.picked == [.instagram, .snooze])
        #expect(selection.canContinue)
        #expect(selection.answer == nil)
        #expect(!selection.stepsBack(.tiktok))

        #expect(selection.tap(.instagram) == .toggled)
        #expect(selection.picked == [.snooze])
    }

    @Test func pickSeveralRestoresTheCommittedAnswer() {
        let selection = OnboardingChoiceSelection<DistractionChoice>(picksSeveral: true, picked: [.busy, .other])
        #expect(selection.picked == [.busy, .other])
        #expect(selection.canContinue)
    }

    // MARK: - The questions

    @Test func reasonAsksWhySheCameWithOneTap() {
        let question = OnboardingQuestion.reason(locale: english)
        #expect(question.key == "reason")
        #expect(question.title == PillieLocalization.string("onboarding.questions.why.title", locale: english))
        #expect(question.subtitle == PillieLocalization.string("onboarding.questions.why.subtitle", locale: english))
        #expect(question.answering == .tapAndGo)
        #expect(question.choices.map(\.id) == [.forget, .routine, .doubleCheck, .new, .oldApp])
        #expect(question.choices.map(\.title) == [
            "onboarding.questions.why.forget",
            "onboarding.questions.why.routine",
            "onboarding.questions.why.double_check",
            "onboarding.questions.why.new",
            "onboarding.questions.why.old_app",
        ].map { PillieLocalization.string($0, locale: english) })
        #expect(question.choices.map { question.cardIdentifier($0.id) } == [
            "reason.forget", "reason.routine", "reason.doubleCheck", "reason.new", "reason.oldApp",
        ])
    }

    @Test func painPointsPicksSeveralAppsWithoutOtherAndCallsMessagesTheGroupChat() {
        let question = OnboardingQuestion.painPoints(locale: english)
        #expect(question.key == "painPoints")
        #expect(question.title == PillieLocalization.string("onboarding.personalise.pain.title", locale: english))
        #expect(question.answering == .pickSeveral(continueTitle: "Continue"))
        #expect(question.footer == nil)
        #expect(question.choices.map(\.id) == [.tiktok, .instagram, .youtube, .messages, .snooze, .busy, .forget])
        #expect(!question.choices.contains { $0.id == .other })

        let messages = question.choices.first { $0.id == .messages }
        #expect(messages?.title == PillieLocalization.string("onboarding.personalise.choice.group_chat", locale: english))
        #expect(messages?.title != DistractionChoice.messages.localizedTitle(locale: english))
        #expect(question.choices.first?.title == "TikTok")
    }

    @Test func reminderReactionAsksWhatSheDoesWhenItRings() {
        let question = OnboardingQuestion.reminderReaction(locale: english)
        #expect(question.key == "reminderReaction")
        #expect(question.title == PillieLocalization.string("onboarding.questions.reaction.title", locale: english))
        #expect(question.answering == .tapAndGo)
        #expect(question.choices.map(\.id) == [.rightAway, .swipe, .later, .unnoticed, .noReminder])
        #expect(question.choices.map(\.title) == [
            "onboarding.questions.reaction.right_away",
            "onboarding.questions.reaction.swipe",
            "onboarding.questions.reaction.later",
            "onboarding.questions.reaction.unnoticed",
            "onboarding.questions.reaction.none",
        ].map { PillieLocalization.string($0, locale: english) })
    }

    @Test func helpPickOffersEveryWayPillieHelps() {
        let question = OnboardingQuestion.helpPick(locale: english)
        #expect(question.key == "helpPick")
        #expect(question.title == PillieLocalization.string("onboarding.questions.help.title", locale: english))
        #expect(question.answering == .tapAndGo)
        #expect(question.choices.map(\.id) == [.keepRinging, .pauseApps, .streak, .garden, .remindersOnly])
        #expect(question.choices.map(\.title) == [
            "onboarding.questions.help.keep_ringing",
            "onboarding.questions.help.pause_apps",
            "onboarding.questions.help.streak",
            "onboarding.questions.help.garden",
            "onboarding.questions.help.reminders_only",
        ].map { PillieLocalization.string($0, locale: english) })
    }

    @Test func onlyTheGardenPickLeadsWithTheGarden() {
        #expect(OnboardingHelp.allCases.filter(\.leadsWithGarden) == [.garden])
    }

    @Test func methodOffersEveryMethodWithItsIconAndDescriptor() {
        let question = OnboardingQuestion.method(locale: english)
        #expect(question.title == "Pick your method.")
        #expect(question.choices.map(\.id) == [.pill, .patch, .ring])
        #expect(question.choices.map(\.icon?.imageName) == ["MethodIconPill", "MethodIconPatch", "MethodIconRing"])
        #expect(question.choices.map(\.subtitle) == [
            "One a day", "Weekly changes", "Three weeks in, one week out",
        ])
    }

    @Test func acquisitionSourceKeepsNotNowAndItsCardIdentifiers() {
        let question = OnboardingQuestion.acquisitionSource(locale: english)
        #expect(question.title == "Where did you find Pillie?")
        #expect(question.skipTitle == "Not now")
        #expect(question.answering == .tapAndGo)
        #expect(question.choices.map { question.cardIdentifier($0.id) } == [
            "acquisitionSource.tiktok",
            "acquisitionSource.instagram",
            "acquisitionSource.appStoreSearch",
            "acquisitionSource.reddit",
            "acquisitionSource.other",
        ])
    }

    /// Every line of the four new questions, as she reads them in one language.
    private static func newQuestionsCopy(_ locale: Locale) -> [String] {
        OnboardingQuestion.reason(locale: locale).visibleCopy
            + OnboardingQuestion.painPoints(locale: locale).visibleCopy
            + OnboardingQuestion.reminderReaction(locale: locale).visibleCopy
            + OnboardingQuestion.helpPick(locale: locale).visibleCopy
    }

    @Test(arguments: AppLanguage.allCases.filter { $0 != .system })
    func theNewQuestionsAreTranslatedInEveryAppLanguage(_ language: AppLanguage) {
        let copy = Self.newQuestionsCopy(language.resolvedLocale)
        #expect(copy.allSatisfy { !$0.hasPrefix("onboarding.") && !$0.hasPrefix("global.") }, "\(language.rawValue): \(copy)")
        if language != .english {
            #expect(copy != Self.newQuestionsCopy(Locale(identifier: "en")))
        }
    }

    // MARK: - Card size

    @Test func cardSizePicksTheRightCaseForEachQuestion() {
        #expect(OnboardingCardSize(question: OnboardingQuestion.method(locale: english)) == .illustrated)
        #expect(OnboardingCardSize(question: OnboardingQuestion.reason(locale: english)) == .plain)
        #expect(OnboardingCardSize(question: OnboardingQuestion.reminderReaction(locale: english)) == .plain)
        #expect(OnboardingCardSize(question: OnboardingQuestion.helpPick(locale: english)) == .plain)
        #expect(OnboardingCardSize(question: OnboardingQuestion.painPoints(locale: english)) == .compact)
    }

    @Test func compactStaysFixedAtFiftySix() {
        #expect(OnboardingCardSize.compact.maxHeight(in: 500) == 56)
        #expect(OnboardingCardSize.compact.maxHeight(in: 900) == 56)
    }

    @Test func plainScalesThenClampsBetweenFiftyEightAndSeventyTwo() {
        #expect(OnboardingCardSize.plain.maxHeight(in: 500) == 58)
        #expect(OnboardingCardSize.plain.maxHeight(in: 700) == 66.5)
        #expect(OnboardingCardSize.plain.maxHeight(in: 900) == 72)
    }

    @Test func detailedScalesThenClampsBetweenSeventyTwoAndEightyEight() {
        #expect(OnboardingCardSize.detailed.maxHeight(in: 500) == 72)
        #expect(OnboardingCardSize.detailed.maxHeight(in: 700) == 80.5)
        #expect(OnboardingCardSize.detailed.maxHeight(in: 900) == 88)
    }

    @Test func illustratedScalesThenClampsBetweenNinetyTwoAndOneTwenty() {
        #expect(OnboardingCardSize.illustrated.maxHeight(in: 500) == 92)
        #expect(OnboardingCardSize.illustrated.maxHeight(in: 700) == 108.5)
        #expect(OnboardingCardSize.illustrated.maxHeight(in: 900) == 120)
    }

    @Test func iconTileSideIsTwentyFourLessThanTheIllustratedCap() {
        #expect(OnboardingCardSize.illustrated.iconTileSide(in: 700) == 84.5)
    }

    @Test func noQuestionMakesMedicalOrStatClaims() {
        let banned = ["doctor", "prescri", "diagnos", "guarantee", "clinically", "% of users", "fda", "%"]
        let copy = Self.newQuestionsCopy(english)
            + OnboardingQuestion.method(locale: english).visibleCopy
            + OnboardingQuestion.acquisitionSource(locale: english).visibleCopy
        for line in copy {
            #expect(!banned.contains { line.lowercased().contains($0) }, "\(line)")
        }
    }
}
