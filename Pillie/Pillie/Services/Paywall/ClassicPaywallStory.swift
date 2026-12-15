//
//  ClassicPaywallStory.swift
//  Pillie
//
//  What a paywall board says above its plans.
//

import Foundation

enum ClassicPaywallStory: Equatable {
    case duringTrial(ClassicPaywallTrialActiveStory)
    case trialEnded(ClassicPaywallTrialEndedStory)
    case settingsFree(ClassicPaywallSettingsStory)
}

struct ClassicPaywallTrialActiveStory: Equatable {
    let title: String
    let subtitle: String
    let daysRemaining: Int
    let daysStampText: String
    let plusList: ClassicPaywallPlusList
    let review: PaywallReview?
}

enum ClassicPaywallTrialEndedBody: Equatable {
    case stats(
        dose: ClassicPaywallStatTile?,
        streak: ClassicPaywallStatTile?,
        plants: ClassicPaywallStatTile?,
        lossLine: String
    )
    case comparison(free: ClassicPaywallComparisonCard, plus: ClassicPaywallComparisonCard)
    /// Nothing on record: a handwritten line under the Plus list.
    case aside(String)
}

struct ClassicPaywallTrialEndedStory: Equatable {
    let title: String
    let subtitle: String
    let body: ClassicPaywallTrialEndedBody
    let plusList: ClassicPaywallPlusList
    let review: PaywallReview?
}

struct ClassicPaywallSettingsStory: Equatable {
    let title: String
    let subtitle: String
    let freeCard: ClassicPaywallComparisonCard
    let plusCard: ClassicPaywallComparisonCard
    let plusList: ClassicPaywallPlusList
}

/// How a board says what Plus includes. Every board carries exactly one
/// (App Store guideline 3.1.2(c)).
enum ClassicPaywallPlusList: Equatable {
    case highlights([PlusHighlightRow])
    /// The full "Included in Plus" list. Legacy terms keep free daily
    /// reminders, so the highlight rows would be untrue there.
    case included
}

/// A real App Store review. It never names the reviewer.
struct PaywallReview: Equatable {
    let quote: String
    let source: String
}

struct ClassicPaywallStatTile: Equatable {
    let label: String
    let value: String
    let background: ClassicPaywallTileBackground
}

enum ClassicPaywallTileBackground: Equatable {
    case lavender
    case coralSoft
    case ink
}

struct ClassicPaywallComparisonCard: Equatable {
    let tierLabel: String
    let bullets: [String]
    let background: ClassicPaywallTileBackground
}
