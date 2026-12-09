//
//  EarlyGiftClaim.swift
//  Pillie
//

import Foundation

/// One claim of the gift, from "Claim my gift" to the thank-you. Redemption
/// happens in Apple's UI, so the app only learns the outcome from the
/// `pillie_plus` entitlement.
enum EarlyGiftClaim: Equatable {
    case idle
    /// Apple's sheet or the App Store has the code.
    case redeeming
    /// `pillie_plus` turned active: the thank-you shows.
    case claimed

    enum Event: Equatable {
        case claimTapped
        /// Back from Apple's redemption with the entitlement refreshed.
        case redemptionEnded(entitled: Bool)
        /// RevenueCat reported `pillie_plus` active, whenever that happens.
        case entitlementActivated
    }

    func next(_ event: Event) -> EarlyGiftClaim {
        switch (self, event) {
        case (.claimed, _): .claimed
        case (_, .entitlementActivated): .claimed
        case (.idle, .claimTapped): .redeeming
        case (.redeeming, .redemptionEnded(let entitled)): entitled ? .claimed : .idle
        case (.redeeming, .claimTapped), (.idle, .redemptionEnded): self
        }
    }
}
