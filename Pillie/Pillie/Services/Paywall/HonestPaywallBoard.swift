//
//  HonestPaywallBoard.swift
//  Pillie
//

import Foundation

struct HonestPaywallBoard: Equatable {
    let moment: HonestPaywallMoment
    let layout: HonestPaywallLayout

    var chrome: HonestPaywallChrome { moment.chrome }
    var ctaVerb: PaywallCTAVerb { moment.ctaVerb }

    var isTrialEnd: Bool {
        switch moment {
        case .trialEnded, .legacySunset(.ended): true
        case .duringTrial, .settingsFree, .legacySunset(.free): false
        }
    }

    /// The legacy sunset's plans and wall keep the classic layout for every
    /// paywall_design_v1 arm and are no experiment exposure.
    var joinsDesignExperiment: Bool {
        if case .legacySunset = moment { return false }
        return true
    }
}

/// What the board renders, by paywall_design_v1 arm.
enum HonestPaywallLayout: Equatable {
    case s3(HonestPaywallStory)
    case classic(ClassicPaywallStory)
}

enum HonestPaywallMoment: Equatable {
    case duringTrial
    case trialEnded(TrialEndAccessTerms)
    case settingsFree
    /// A grandfathered install's 7 free days (the plans, with Close) or the
    /// wall after them (no Close, like the hard trial-end wall).
    case legacySunset(LegacySunset.Phase)

    var chrome: HonestPaywallChrome {
        switch self {
        case .duringTrial, .settingsFree, .legacySunset(.free):
            HonestPaywallChrome(
                showsClose: true,
                allowsInteractiveDismiss: true,
                showsContinueFree: false
            )
        case .trialEnded(.legacy):
            HonestPaywallChrome(
                showsClose: true,
                allowsInteractiveDismiss: true,
                showsContinueFree: true
            )
        case .trialEnded(.hardPaywall), .legacySunset(.ended):
            HonestPaywallChrome(
                showsClose: false,
                allowsInteractiveDismiss: false,
                showsContinueFree: false
            )
        }
    }

    var ctaVerb: PaywallCTAVerb {
        switch self {
        case .duringTrial, .trialEnded: .keep
        case .settingsFree: .get
        case .legacySunset(.free): .keepReminders
        case .legacySunset(.ended): .getRemindersBack
        }
    }
}

struct HonestPaywallChrome: Equatable {
    let showsClose: Bool
    let allowsInteractiveDismiss: Bool
    let showsContinueFree: Bool
}

enum PaywallCTAVerb: Equatable {
    case keep
    case get
    /// The legacy sunset's plans: "Keep my reminders".
    case keepReminders
    /// The legacy sunset's wall: "Get my reminders back".
    case getRemindersBack
}

struct HonestPaywallStory: Equatable {
    let title: String
    let subtitle: String
    let review: PaywallReview
}

struct PaywallReview: Equatable {
    let quote: String
    let source: String
}
