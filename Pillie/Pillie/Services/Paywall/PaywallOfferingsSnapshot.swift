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
    let annualDailyDisplay: String?
    let monthlyDisplay: String
    let lifetimeDisplay: String?
    let currencyCode: String?

    /// Lifetime stays in App Store Connect and the RevenueCat offering. Only
    /// the `lifetime` arm of paywall_concept_v1 sells it.
    static func parse(_ offering: Offering?, sellsLifetime: Bool) -> PaywallOfferingsSnapshot? {
        guard let offering, let annualPackage = PilliePlusPackageResolver.resolve(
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
        let lifetimePackage = !sellsLifetime ? nil : PilliePlusPackageResolver.resolve(
            plan: .lifetime,
            preferredPackage: offering.lifetime,
            availablePackages: offering.availablePackages,
            productIdentifier: \Package.storeProduct.productIdentifier
        )

        let comparison = PaywallPriceComparison(
            annualPrice: annualProduct.price, monthlyPrice: monthlyProduct.price
        )

        return PaywallOfferingsSnapshot(
            annualPrice: annualProduct.price,
            monthlyPrice: monthlyProduct.price,
            lifetimePrice: lifetimePackage?.storeProduct.price,
            annualDisplay: annualProduct.localizedPriceString,
            annualDailyDisplay: annualProduct.priceFormatter.flatMap(comparison.dailyEquivalentString),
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
            annualDailyDisplay: annualDailyDisplay,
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
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "en_US")
        return PaywallOfferingsSnapshot(
            annualPrice: annual,
            monthlyPrice: monthly,
            lifetimePrice: lifetime,
            annualDisplay: annualDisplay,
            annualDailyDisplay: PaywallPriceComparison(annualPrice: annual, monthlyPrice: monthly)
                .dailyEquivalentString(using: formatter),
            monthlyDisplay: monthlyDisplay,
            lifetimeDisplay: lifetimeDisplay,
            currencyCode: "USD"
        )
    }
}
