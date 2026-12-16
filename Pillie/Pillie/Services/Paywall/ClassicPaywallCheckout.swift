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
    let primaryLine: PrimaryLine
    let trailingPrice: String?
    let badge: String?
    let isSelected: Bool
    let accessibilityLabel: String

    enum PrimaryLine: Equatable {
        case note(String)
        /// The price she pays, so it reads as one.
        case price(String)

        var text: String {
            switch self {
            case .note(let text), .price(let text): text
            }
        }
    }
}

struct ClassicPaywallFooter: Equatable {
    let reassurance: String
    let restoreActionLabel: String
}
