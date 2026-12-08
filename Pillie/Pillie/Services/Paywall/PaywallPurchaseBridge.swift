//
//  PaywallPurchaseBridge.swift
//  Pillie
//

import Foundation
import RevenueCat

enum PaywallPurchaseBridge {
    /// `sellsEarlyLifetime` is the legacy sunset's plans: Lifetime buys the
    /// `early_user` offering's package, Year and Month stay on the current one.
    static func package(
        for intent: PaywallPurchaseIntent,
        offerings: Offerings?,
        sellsEarlyLifetime: Bool = false
    ) -> Package? {
        if sellsEarlyLifetime, intent == .lifetime {
            return earlyLifetimePackage(in: offerings)
        }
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

    static func earlyLifetimePackage(in offerings: Offerings?) -> Package? {
        guard let offering = offerings?.offering(identifier: SubscriptionManager.earlyUserOfferingID) else {
            return nil
        }
        return PilliePlusPackageResolver.resolveEarlyLifetime(
            preferredPackage: offering.lifetime,
            availablePackages: offering.availablePackages,
            productIdentifier: \Package.storeProduct.productIdentifier
        )
    }
}
