//
//  PaywallOfferingsSnapshot.swift
//  Pillie
//

import Foundation
import RevenueCat

struct PaywallOfferingsSnapshot: Equatable {
    let annualPrice: Decimal
    let monthlyPrice: Decimal
    let lifetimePrice: Decimal?
    let annualDisplay: String
    let monthlyDisplay: String
    let lifetimeDisplay: String?
    let currencyCode: String?

    /// Lifetime stays in App Store Connect and the RevenueCat offering so it can
    /// be tested again, but neither paywall design sells it for now.
    static let sellsLifetime = false

    /// `earlyLifetime` reads Lifetime from the `early_user` offering for the
    /// legacy sunset's plans, and only there. Without that package the row is
    /// gone, whatever `sellsLifetime` says.
    static func parse(_ offerings: Offerings?, earlyLifetime: Bool = false) -> PaywallOfferingsSnapshot? {
        guard let offering = offerings?.current else { return nil }

        guard let annualPackage = PilliePlusPackageResolver.resolve(
            plan: .annual,
            preferredPackage: offering.annual,
            availablePackages: offering.availablePackages,
            productIdentifier: \Package.storeProduct.productIdentifier
        ),
        let monthlyPackage = PilliePlusPackageResolver.resolve(
            plan: .monthly,
            preferredPackage: offering.monthly,
            availablePackages: offering.availablePackages,
            productIdentifier: \Package.storeProduct.productIdentifier
        ) else {
            return nil
        }

        let annualProduct = annualPackage.storeProduct
        let monthlyProduct = monthlyPackage.storeProduct
        let lifetimePackage = if earlyLifetime {
            PaywallPurchaseBridge.earlyLifetimePackage(in: offerings)
        } else if sellsLifetime {
            PilliePlusPackageResolver.resolve(
                plan: .lifetime,
                preferredPackage: offering.lifetime,
                availablePackages: offering.availablePackages,
                productIdentifier: \Package.storeProduct.productIdentifier
            )
        } else {
            Package?.none
        }

        return PaywallOfferingsSnapshot(
            annualPrice: annualProduct.price,
            monthlyPrice: monthlyProduct.price,
            lifetimePrice: lifetimePackage?.storeProduct.price,
            annualDisplay: annualProduct.localizedPriceString,
            monthlyDisplay: monthlyProduct.localizedPriceString,
            lifetimeDisplay: lifetimePackage?.storeProduct.localizedPriceString,
            currencyCode: annualProduct.currencyCode
        )
    }

    #if DEBUG
    func withLifetimeDisplay(_ display: String) -> PaywallOfferingsSnapshot {
        PaywallOfferingsSnapshot(
            annualPrice: annualPrice,
            monthlyPrice: monthlyPrice,
            lifetimePrice: lifetimePrice,
            annualDisplay: annualDisplay,
            monthlyDisplay: monthlyDisplay,
            lifetimeDisplay: display,
            currencyCode: currencyCode
        )
    }
    #endif

    static func fixture(
        annualDisplay: String,
        monthlyDisplay: String,
        lifetimeDisplay: String?,
        annual: Decimal,
        monthly: Decimal,
        lifetime: Decimal?
    ) -> PaywallOfferingsSnapshot {
        PaywallOfferingsSnapshot(
            annualPrice: annual,
            monthlyPrice: monthly,
            lifetimePrice: lifetime,
            annualDisplay: annualDisplay,
            monthlyDisplay: monthlyDisplay,
            lifetimeDisplay: lifetimeDisplay,
            currencyCode: "USD"
        )
    }
}
