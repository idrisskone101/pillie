//
//  HonestPaywallDebugKeys.swift
//  Pillie
//

import Foundation

#if DEBUG
extension HonestPaywallScreen {
    /// `1` or a `PaywallSuccessReceipt.debugSample` kind: the paywall plays its
    /// success screen once the entrance settles.
    static let debugSuccessStateKey = "trialEndPaywallDebugSuccessState"
    /// The RevenueCat Test Store offering has no lifetime package; this price
    /// stands in for one so simulator QA can see the Lifetime tile.
    static let debugLifetimeDisplayKey = "honestPaywallDebugLifetimeDisplay"
    /// The Test Store sells Year and Month at $0.99. This shows the App Store's
    /// US prices instead, for screenshots that go to App Review.
    static let debugUSStorePricesKey = "honestPaywallDebugUSStorePrices"
    /// `cancel` or `restore`: the next trial-end paywall rises into the
    /// extend offer as if that had just happened (ENG-172).
    static let debugExtendTriggerKey = "honestPaywallDebugExtendTrigger"
    /// `default` or `v2`: the extend card reads that arm's fixture offering in
    /// place of the Test Store one (`TrialEndExtendDebugArm`, ENG-325).
    static let debugExtendArmKey = "honestPaywallDebugExtendArm"
}
#endif
