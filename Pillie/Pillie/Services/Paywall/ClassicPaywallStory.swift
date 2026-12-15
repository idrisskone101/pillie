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
    /// Her garden, under the days left.
    let garden: PaywallGardenRecord?
    let plusList: ClassicPaywallPlusList
    let reviews: PaywallReviews?
}

enum ClassicPaywallTrialEndedBody: Equatable {
    case stats(
        dose: ClassicPaywallStatTile?,
        streak: ClassicPaywallStatTile?,
        plants: ClassicPaywallStatTile?
    )
    /// Her garden in the stat tiles' place.
    case garden(PaywallGardenRecord)
    case comparison(free: ClassicPaywallComparisonCard, plus: ClassicPaywallComparisonCard)
    /// Nothing on record: the Plus list alone.
    case plusListOnly
}

struct ClassicPaywallTrialEndedStory: Equatable {
    let title: String
    let subtitle: String
    let body: ClassicPaywallTrialEndedBody
    /// The handwritten line. The reviews take its place: with both, the buy
    /// button leaves the screen.
    let aside: String?
    let plusList: ClassicPaywallPlusList
    let reviews: PaywallReviews?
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

/// Real App Store reviews. They never name the reviewer.
struct PaywallReviews: Equatable {
    let header: String
    /// One review's stars and source, for VoiceOver.
    let cardSource: String
    let quotes: [String]
}

struct PaywallGardenRecord: Equatable {
    let count: String
    /// What `count` counts: "plants growing".
    let label: String
    let streak: String?
    let plants: [GardenPlant]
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
