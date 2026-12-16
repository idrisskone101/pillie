//
//  OnboardingAnswerTests.swift
//  PillieTests
//
//  What PostHog gets for each onboarding answer: the question's step, the
//  answer's raw value, and the same value `$set` on the person. Value types only.
//

import Testing

@testable import Pillie

struct OnboardingAnswerTests {
    @Test func `Each answer names its question's step and its raw value`() {
        #expect(OnboardingAnswer.reason(.oldApp).step == .reason)
        #expect(OnboardingAnswer.reason(.oldApp).value == "oldApp")
        #expect(OnboardingAnswer.reminderReaction(.noReminder).step == .reminderReaction)
        #expect(OnboardingAnswer.reminderReaction(.noReminder).value == "noReminder")
        #expect(OnboardingAnswer.help(.keepRinging).step == .helpPick)
        #expect(OnboardingAnswer.help(.keepRinging).value == "keepRinging")
        #expect(OnboardingAnswer.pulls([.busy]).step == .painPoints)
    }

    @Test func `Her pulls are sent in the question's order, whatever order she tapped them`() {
        #expect(OnboardingAnswer.pulls([.forget, .tiktok, .messages]).value == "tiktok,messages,forget")
        #expect(OnboardingAnswer.pulls([.snooze]).value == "snooze")
    }

    @Test func `The person property is named after the question's step`() {
        #expect(OnboardingAnswer.reason(.forget).personProperty == "onboarding_reason")
        #expect(OnboardingAnswer.pulls([.youtube]).personProperty == "onboarding_pain_points")
        #expect(OnboardingAnswer.reminderReaction(.swipe).personProperty == "onboarding_reminder_reaction")
        #expect(OnboardingAnswer.help(.garden).personProperty == "onboarding_help_pick")
    }

    @Test func `The answer rides the event and the person`() {
        let payload = AnalyticsPayload(
            .source(.onboarding),
            .isPlus(false),
            .onboardingAnswer(.pulls([.instagram, .tiktok]))
        )

        #expect(payload.properties == [
            "source": .string("onboarding"),
            "is_plus": .bool(false),
            "step": .string("pain_points"),
            "answer": .string("tiktok,instagram"),
        ])
        #expect(payload.personProperties == ["onboarding_pain_points": .string("tiktok,instagram")])
    }

    @Test func `No answer writes nothing on the event or the person`() {
        let payload = AnalyticsPayload(.onboardingAnswer(nil))

        #expect(payload.properties.isEmpty)
        #expect(payload.personProperties.isEmpty)
    }
}
