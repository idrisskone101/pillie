//
//  PaywallEntryPoint.swift
//  Pillie
//

import Foundation

enum PaywallEntryPoint: Equatable {
    case trialStatus
    case settingsSubscription
    case homeBlockingCard
    case protectionOffCard
    case plusUpsell
    case trialEndAutoPresent
    /// The legacy sunset's plans: its notice, Home strip and chip.
    case legacySunset
}

extension AnalyticsPaywallSurface {
    var paywallEntry: PaywallEntryPoint {
        switch self {
        case .trialStatus: .trialStatus
        case .settingsSubscription: .settingsSubscription
        case .homeBlockingCard: .homeBlockingCard
        case .protectionOffCard: .protectionOffCard
        case .plusUpsell: .plusUpsell
        case .trialEnd: .trialEndAutoPresent
        case .legacySunset: .legacySunset
        // Onboarding verification restores only; it never opens a board, and the
        // gate it guards resolves into the trial-end wall.
        case .onboardingVerification: .trialEndAutoPresent
        }
    }
}
