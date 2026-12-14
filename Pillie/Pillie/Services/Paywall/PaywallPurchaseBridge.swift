//
//  PaywallPurchaseBridge.swift
//  Pillie
//

import Foundation
import RevenueCat

enum PaywallPurchaseBridge {
    static func package(
        for intent: PaywallPurchaseIntent,
        offerings: Offerings?
    ) -> Package? {
        guard let offering = offerings?.current else { return nil }
        let plan = intent.pilliePlusPlan
        let preferredPackage = switch plan {
        case .annual: offering.annual
        case .monthly: offering.monthly
        case .lifetime: offering.lifetime
        }
        return PilliePlusPackageResolver.resolve(
            plan: plan,
            preferredPackage: preferredPackage,
            availablePackages: offering.availablePackages,
            productIdentifier: \Package.storeProduct.productIdentifier
        )
    }
}

extension PaywallPurchaseBridge {
    /// The custom RevenueCat package each offering uses for its extend plan.
    static let extendPackageIdentifier = "extend"

    /// The extend plan of the offering this person was assigned, and nothing
    /// else (ENG-325). Each `price_test_v2` arm carries its own `extend`
    /// package at its own price, so no other offering is ever read: a lookup
    /// across offerings would sell one arm's price to the other. A package
    /// that holds anything but a known extend annual fails safe to no card.
    static func extendPackage(current: Offering?) -> Package? {
        guard let package = current?.package(identifier: extendPackageIdentifier),
              SubscriptionManager.extendAnnualProductIDs.contains(package.storeProduct.productIdentifier)
        else { return nil }
        return package
    }
}
