//
//  HonestPaywallBoard.swift
//  Pillie
//

import Foundation

struct HonestPaywallBoard: Equatable {
    let moment: HonestPaywallMoment
    let story: ClassicPaywallStory
    /// The paywall_concept_v1 arm this board shows. Nil on a board the test leaves alone.
    var exposure: PaywallConceptAssignment? = nil

    var chrome: HonestPaywallChrome { moment.chrome }
    var ctaVerb: PaywallCTAVerb { moment.ctaVerb }
    /// The assignment to report with these prices. The `lifetime` arm is the
    /// control paywall until an offering brings a Lifetime plan.
    func exposure(with offerings: PaywallOfferingsSnapshot?) -> PaywallConceptAssignment? {
        concept == .lifetime && offerings?.lifetimeDisplay == nil ? nil : exposure
    }

    var concept: PaywallConcept { exposure?.concept ?? .control }

    var isTrialEnd: Bool {
        switch moment {
        case .trialEnded: true
        case .duringTrial, .settingsFree: false
        }
    }
}

enum HonestPaywallMoment: Equatable {
    case duringTrial
    case trialEnded(TrialEndAccessTerms)
    case settingsFree

    var chrome: HonestPaywallChrome {
        switch self {
        case .duringTrial, .settingsFree:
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
        case .trialEnded(.hardPaywall):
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
        }
    }
}

struct HonestPaywallChrome: Equatable {
    let showsClose: Bool
    let allowsInteractiveDismiss: Bool
    let showsContinueFree: Bool

    /// Plus can turn on without this screen's own purchase or restore: Ask to Buy approved
    /// later, a resubscribe in the App Store, Family Sharing, a stale launch state corrected.
    /// A wall with no way out then has to show its own, or a paying user stays behind it.
    func letsOutOnPlus(hasEntitlement: Bool, isBusy: Bool, showsSuccess: Bool) -> Bool {
        hasEntitlement && !showsClose && !isBusy && !showsSuccess
    }
}

enum PaywallCTAVerb: Equatable {
    case keep
    case get
}
