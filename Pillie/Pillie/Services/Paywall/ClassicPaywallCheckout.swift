//
//  ClassicPaywallCheckout.swift
//  Pillie
//

import Foundation

/// The paywall's stacked plan tiles, CTA and footer.
struct ClassicPaywallCheckout: Equatable {
    let selectedIntent: PaywallPurchaseIntent
    let tiles: [ClassicPaywallStackTile]
    let primaryCTA: String
    let isPurchaseEnabled: Bool
    let footer: ClassicPaywallFooter
}

struct ClassicPaywallStackTile: Equatable {
    let intent: PaywallPurchaseIntent
    let title: String
    let primaryLine: String
    /// `primaryLine` is the price she pays, so it reads as one.
    let primaryLineIsPrice: Bool
    let trailingPrice: String?
    let badge: String?
    let isSelected: Bool
    let accessibilityLabel: String
}

struct ClassicPaywallFooter: Equatable {
    let reassurance: String
    let restoreActionLabel: String
}
