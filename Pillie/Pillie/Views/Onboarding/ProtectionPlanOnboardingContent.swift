//
//  ProtectionPlanOnboardingContent.swift
//  Pillie
//
//  Static, testable copy for the Protection Plan Onboarding screens, mirroring the
//  Superdesign drafts referenced in issues #73–#78. Keeping copy in value types lets
//  content tests assert the privacy boundary and CTA labels without driving the
//  SwiftUI views.
//

import SwiftUI

/// Shared demo clock for the welcome card and the daily-flow diagram.
/// Most people take the pill at night, so both screens show 9:00 PM.
private enum OnboardingDemoClock {
    static let hour = 21
    static let fallback = "21:00"

    static func formatted(locale: Locale) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.locale = locale
        return calendar.date(
            from: DateComponents(year: 2001, month: 1, day: 1, hour: hour, minute: 0)
        )?.formatted(Date.FormatStyle().hour().minute().locale(locale)) ?? fallback
    }
}

/// Copy for the Protection Plan Welcome screen.
struct ProtectionPlanWelcomeContent {
    /// Accessibility description of the hero "moment" panel.
    let eyebrow: String
    let reminderTitle: String
    let reminderSubtitle: String
    let appsTitle: String
    let appsAvailableDetail: String
    let appsLockedDetail: String
    let title: String
    let subtitle: String
    let primaryCTA: String

    var visibleCopy: [String] {
        [
            eyebrow,
            reminderTitle,
            reminderSubtitle,
            appsTitle,
            appsAvailableDetail,
            appsLockedDetail,
            title,
            subtitle,
            primaryCTA,
        ]
    }

    static var `default`: ProtectionPlanWelcomeContent { localized() }

    static func localized(locale: Locale = PillieLocalization.appLocale) -> ProtectionPlanWelcomeContent {
        let sampleTime = OnboardingDemoClock.formatted(locale: locale)

        return ProtectionPlanWelcomeContent(
            eyebrow: PillieLocalization.string("onboarding.welcome.eyebrow", locale: locale),
            reminderTitle: PillieLocalization.string(
                "onboarding.welcome.demo.reminder_title",
                locale: locale
            ),
            reminderSubtitle: PillieLocalization.formatted(
                "onboarding.welcome.demo.reminder_time",
                locale: locale,
                arguments: sampleTime
            ),
            appsTitle: PillieLocalization.string(
                "onboarding.welcome.demo.apps_title",
                locale: locale
            ),
            appsAvailableDetail: PillieLocalization.string(
                "onboarding.welcome.demo.apps_open",
                locale: locale
            ),
            appsLockedDetail: PillieLocalization.string(
                "onboarding.welcome.demo.apps_locked",
                locale: locale
            ),
            title: PillieLocalization.string("onboarding.welcome.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.welcome.subtitle", locale: locale),
            primaryCTA: PillieLocalization.string("global.action.get_started", locale: locale)
        )
    }
}

/// Copy for the Reminder Time screen (issue #77, Superdesign draft ec61e147). Picks
/// the Due Action Time through the existing production reminder model, kept lean —
/// the screen leads with the picker and a single method-aware line.
struct ProtectionPlanReminderTimeContent {
    let title: String
    let subtitle: String
    /// Eyebrow above the time wheel, naming the Due Action Time concept once rather
    /// than repeating it in a separate helper line.
    let pickerLabel: String
    let primaryCTA: String

    var visibleCopy: [String] {
        [title, subtitle, pickerLabel, primaryCTA]
    }

    static var `default`: ProtectionPlanReminderTimeContent { localized() }

    static func localized(locale: Locale = PillieLocalization.appLocale) -> ProtectionPlanReminderTimeContent {
        ProtectionPlanReminderTimeContent(
            title: PillieLocalization.string("onboarding.reminder_time.title", locale: locale),
            subtitle: PillieLocalization.string("onboarding.reminder_time.subtitle", locale: locale),
            pickerLabel: PillieLocalization.string("onboarding.plan.schedule", locale: locale),
            primaryCTA: PillieLocalization.string("onboarding.permission.cta", locale: locale)
        )
    }
}

/// Static labels for the Personalized Diagnosis / Draft Pill Protection Plan reveal
/// (issue #78, Superdesign draft 48637486). The *dynamic*, personalized values
/// (Primary Distraction, Due Action Time, method-aware lead line) come from
/// `ProtectionPlanDiagnosis`; this struct holds only the surrounding static chrome.
/// Deliberately carries no scores, stats, or medical framing — the reveal must read
/// as a personalized plan, not a clinical readout.
struct ProtectionPlanDiagnosisContent {
    private let locale: Locale
    /// Step label above the headline, e.g. "FINAL STEP".
    let eyebrow: String
    /// Headline shown during the analyzing beat (present-progressive).
    let analyzingTitle: String
    /// Sub-line shown while the scan plays.
    let analyzingSubtitle: String
    /// Header above the plan's strategy points.
    let strategyHeader: String
    let protectedAppsHeader: String
    /// Handwritten accent under the plan ("you're all set!").
    let handNote: String
    let primaryCTA: String

    var visibleCopy: [String] {
        [eyebrow, analyzingTitle, analyzingSubtitle, strategyHeader, protectedAppsHeader, handNote, primaryCTA]
    }

    func analyzingAccessibilityLabel(signals: [String]) -> String {
        PillieLocalization.formatted(
            "onboarding.plan.detected_accessibility",
            locale: locale,
            arguments: analyzingTitle, signals.joined(separator: ", ")
        )
    }

    static var `default`: ProtectionPlanDiagnosisContent { localized() }

    static func localized(locale: Locale = PillieLocalization.appLocale) -> ProtectionPlanDiagnosisContent {
        ProtectionPlanDiagnosisContent(
            locale: locale,
            eyebrow: PillieLocalization.string("onboarding.welcome.next_action", locale: locale),
            analyzingTitle: PillieLocalization.string("onboarding.plan.title", locale: locale),
            analyzingSubtitle: PillieLocalization.string("onboarding.plan.subtitle", locale: locale),
            strategyHeader: PillieLocalization.string("onboarding.plan.support", locale: locale),
            protectedAppsHeader: PillieLocalization.string(
                "onboarding.plan.protected_apps_header",
                locale: locale
            ),
            handNote: PillieLocalization.string(
                "onboarding.plan.ready_accent",
                locale: locale
            ),
            primaryCTA: PillieLocalization.string("global.action.continue", locale: locale)
        )
    }
}

/// Copy for the Mechanism Proof (issue #78, Superdesign drafts c3e8eb96 / 6f6cedb8 /
/// f1c2c9b9). Shows the three-step loop — reminder rings, distracting apps lock, mark
/// taken to unlock — replayably and with a readable static state. Method-aware so a
/// Patch or Ring user never sees pill wording. The Superdesign drafts' "98% of users"
/// stat and medical-adherence framing are intentionally dropped: the acceptance
/// criteria forbid fake stats and medical-risk claims.
struct ProtectionPlanMechanismProofContent {
    struct Step: Identifiable, Equatable {
        /// The loop phase label, e.g. "TRIGGER".
        let phase: String
        let title: String
        let detail: String
        let icon: PillieIcon.Glyph

        // Stable identity — each step has a distinct phase.
        var id: String { phase }
    }

    let eyebrow: String
    let headline: String
    /// Beat 1: the reminder fires.
    let trigger: Step
    /// Beat 2: the chosen apps are locked.
    let enforce: Step
    /// Beat 3: checking in unlocks them.
    let release: Step
    /// Badge shown over a sealed app tile.
    let lockedLabel: String
    /// Primary action that unlocks the demo (method-aware, past tense).
    let markTakenCTA: String
    /// Restarts the loop so the proof is replayable.
    let replayCTA: String
    /// Advances to the paywall.
    let continueCTA: String
    let footer: String
    let unlockedConfirmation: String
    let replayAccessibilityHint: String
    /// A single readable line describing the whole loop for VoiceOver / Reduce Motion.
    let accessibilitySummary: String

    /// The three beats in loop order.
    var steps: [Step] { [trigger, enforce, release] }

    var visibleCopy: [String] {
        [eyebrow, headline]
            + steps.flatMap { [$0.phase, $0.title, $0.detail] }
            + [
                lockedLabel,
                markTakenCTA,
                replayCTA,
                continueCTA,
                footer,
                unlockedConfirmation,
                replayAccessibilityHint,
                accessibilitySummary,
            ]
    }

    init(method: ContraceptiveMethod, locale: Locale = PillieLocalization.appLocale) {
        func localized(_ key: String) -> String {
            PillieLocalization.string(key, locale: locale)
        }

        eyebrow = localized("onboarding.mechanism.eyebrow")
        headline = localized("onboarding.mechanism.headline")
        trigger = Step(
            phase: localized("onboarding.mechanism.trigger.phase"),
            title: localized("onboarding.mechanism.trigger.title"),
            detail: localized("onboarding.mechanism.trigger.detail"),
            icon: .bell
        )
        enforce = Step(
            phase: localized("onboarding.mechanism.enforce.phase"),
            title: localized("onboarding.mechanism.enforce.title"),
            detail: localized("onboarding.mechanism.enforce.detail"),
            icon: .lock
        )
        release = Step(
            phase: localized("onboarding.mechanism.release.phase"),
            title: localized("onboarding.mechanism.release.title"),
            detail: localized("onboarding.mechanism.release.detail"),
            icon: .sealCheck
        )
        lockedLabel = localized("onboarding.mechanism.locked")
        markTakenCTA = localized(Self.markTakenKey(for: method))
        replayCTA = localized("onboarding.mechanism.replay")
        continueCTA = localized("onboarding.mechanism.continue")
        footer = localized("onboarding.mechanism.footer")
        unlockedConfirmation = localized("onboarding.mechanism.unlocked")
        replayAccessibilityHint = localized("onboarding.mechanism.replay_hint")
        accessibilitySummary = localized("onboarding.mechanism.accessibility_summary")
    }

    private static func markTakenKey(for method: ContraceptiveMethod) -> String {
        switch method {
        case .pill: return "onboarding.mechanism.mark.pill"
        case .patch: return "onboarding.mechanism.mark.patch"
        case .ring: return "onboarding.mechanism.mark.ring"
        }
    }
}
