//
//  PaywallReviewPreview.swift
//  Pillie
//

import Foundation

/// The paywalls `pillie://review/paywalls` lists for App Review: every arm of the
/// paywall_concept_v1 test and the free week card at both tested prices. The App Review notes
/// name these rows.
enum PaywallReviewPreview: String, CaseIterable, Identifiable {
    case control
    case reviews
    case garden
    case priceByDay
    case lifetime
    case freeWeek
    case freeWeekV2

    var id: String { rawValue }

    /// Read by App Review only, so English only.
    var title: String {
        switch self {
        case .control: "Paywall A: standard"
        case .reviews: "Paywall B: App Store reviews"
        case .garden: "Paywall C: your garden"
        case .priceByDay: "Paywall D: price by the day"
        case .lifetime: "Paywall E: lifetime plan"
        case .freeWeek: "7 more days free, first price"
        case .freeWeekV2: "7 more days free, second price"
        }
    }

    var concept: PaywallConcept {
        switch self {
        case .control, .freeWeek, .freeWeekV2: .control
        case .reviews: .reviews
        case .garden: .garden
        case .priceByDay: .priceByDay
        case .lifetime: .lifetime
        }
    }

    /// The yearly plan the free week card sells. Nil on a row that only shows a paywall.
    var extendProductID: String? {
        switch self {
        case .freeWeek: "com.idrisskone.pillie.plus.annual.extend"
        case .freeWeekV2: "com.idrisskone.pillie.plus.annual.extend.v2"
        case .control, .reviews, .garden, .priceByDay, .lifetime: nil
        }
    }

    /// The trial-ended wall as someone sees it the day after a 14-day trial, from the same
    /// resolver as the real one. The arm is not from the flag, so it never counts as exposure.
    func board(now: Date, calendar: Calendar) -> HonestPaywallBoard? {
        HonestPaywallBoardResolver.resolve(
            access: PlusAccessState(
                hasEntitlement: false,
                trialGrantDate: calendar.date(byAdding: .day, value: -15, to: now)
            ),
            entry: .trialEndAutoPresent,
            trialStats: Self.stats,
            garden: PaywallGardenSnapshot(
                garden: GardenDemoSample.garden(on: Self.streak),
                streak: Self.streak,
                switchIsOn: true
            ),
            assignment: PaywallConceptAssignment(concept: concept, isFromFlag: false),
            method: .pill,
            calendar: calendar,
            now: now,
            locale: Self.locale,
            hardPaywallEnabled: true,
            termsCohort: .postCutover
        )
    }

    /// The reviews and lifetime arms only run in English.
    static let locale = Locale(identifier: "en_US")

    private static let streak = 14

    static let stats = TrialEndOwnStats(
        blocksIntercepted: nil,
        dosesTaken: 14,
        dosesDue: 14,
        currentStreak: streak
    )
}
