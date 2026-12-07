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
        var selection = OnboardingChoiceSelection<MissFrequency>(picksSeveral: false)

        #expect(selection.tap(.often) == .answered(.often))
        #expect(selection.picked == [.often])
        #expect(selection.answer == .often)
        #expect(selection.stepsBack(.rarely))
        #expect(!selection.stepsBack(.often))
    }

    @Test func tapsDuringTheHoldAreIgnored() {
        var selection = OnboardingChoiceSelection<MissFrequency>(picksSeveral: false)
        _ = selection.tap(.often)

        #expect(selection.tap(.rarely) == .ignored)
        #expect(selection.tap(.often) == .ignored)
        #expect(selection.picked == [.often])
        #expect(selection.answer == .often)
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

    @Test func missFrequencyKeepsItsFourLabelsOverTheStoredBuckets() {
        let question = OnboardingQuestion.missFrequency(locale: english)
        #expect(question.title == "How often do you miss your pill?")
        #expect(question.subtitle == "This helps Pillie decide how firm your reminders should be.")
        #expect(question.answering == .tapAndGo)
        #expect(question.choices.map(\.id) == [.rarely, .sometimes, .often, .almostDaily])
        #expect(question.choices.map(\.title) == ["Rarely", "A few times a month", "Weekly", "Several times a week"])
        #expect(question.choices.allSatisfy { $0.subtitle?.isEmpty == false })
    }

    @Test func painPointsPicksSeveralWithItsHelperAndContinue() {
        let question = OnboardingQuestion.painPoints(locale: english)
        #expect(question.title == "What’s in the way?")
        #expect(question.answering == .pickSeveral(continueTitle: "Continue"))
        #expect(question.footer == "Pick the kinds of apps, or specific ones, that usually pull you away.")
        #expect(question.choices.map(\.id) == DistractionChoice.allCases)
        #expect(question.choices.first?.title == "TikTok")
    }

    @Test func goalAsksWhatWouldHelpMostWithTheSixOutcomes() {
        let question = OnboardingQuestion.goal(locale: english)
        #expect(question.title == "What would help most?")
        #expect(question.subtitle == "Choose what you want from Pillie.")
        #expect(question.answering == .tapAndGo)
        #expect(question.choices.map(\.title) == [
            "Less stress", "Fewer interruptions", "More reassurance",
            "Peace of mind", "Confidence it’s done", "A simpler routine",
        ])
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

    @Test func riskWindowIsItsOwnTapAndGoQuestion() {
        let question = OnboardingQuestion.riskWindow(locale: english)
        #expect(question.title == "How soon do you usually take it after the reminder?")
        #expect(question.subtitle == "Just a rough sense. You can change this later.")
        #expect(question.choices.map(\.title) == [
            "Right after the reminder", "A few minutes later", "Later in the day", "It varies",
        ])
        #expect(question.choices.allSatisfy { $0.subtitle == nil })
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

    @Test func missFeelingReassuresWithMildAnswersFirst() {
        let question = OnboardingQuestion.missFeeling(locale: english)
        #expect(question.title == "What’s it like when you remember late?")
        #expect(question.subtitle == "It happens. There’s no wrong answer.")
        #expect(question.answering == .tapAndGo)
        #expect(question.choices.map(\.id) == MissFeeling.allCases)
        #expect(question.choices.map(\.title) == [
            "I don’t think about it much", "Mostly annoying", "A bit stressful",
            "I double-check", "It stays on my mind", "I worry for a while",
        ])
        for line in question.visibleCopy {
            let lowered = line.lowercased()
            #expect(!["risk", "pregnan", "protect", "fail", "pack"].contains { lowered.contains($0) }, "\(line)")
        }
    }

    @Test(arguments: AppLanguage.allCases.filter { $0 != .system })
    func missFeelingIsTranslatedInEveryAppLanguage(_ language: AppLanguage) {
        let copy = OnboardingQuestion.missFeeling(locale: language.resolvedLocale).visibleCopy
        #expect(copy.count == 8)
        #expect(copy.allSatisfy { !$0.hasPrefix("onboarding.") }, "\(language.rawValue): \(copy)")
        if language != .english {
            #expect(copy != OnboardingQuestion.missFeeling(locale: Locale(identifier: "en")).visibleCopy)
        }
    }

    // MARK: - Card size

    @Test func cardSizePicksTheRightCaseForEachQuestion() {
        #expect(OnboardingCardSize(question: OnboardingQuestion.method(locale: english)) == .illustrated)
        #expect(OnboardingCardSize(question: OnboardingQuestion.missFrequency(locale: english)) == .detailed)
        #expect(OnboardingCardSize(question: OnboardingQuestion.goal(locale: english)) == .plain)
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
        let copy = OnboardingQuestion.missFrequency(locale: english).visibleCopy
            + OnboardingQuestion.painPoints(locale: english).visibleCopy
            + OnboardingQuestion.goal(locale: english).visibleCopy
            + OnboardingQuestion.method(locale: english).visibleCopy
            + OnboardingQuestion.riskWindow(locale: english).visibleCopy
            + OnboardingQuestion.acquisitionSource(locale: english).visibleCopy
        for line in copy {
            #expect(!banned.contains { line.lowercased().contains($0) }, "\(line)")
        }
    }
}
