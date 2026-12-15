//
//  PaywallOfferingsSnapshotTests.swift
//  PillieTests
//

import Foundation
import RevenueCat
import Testing

@testable import Pillie

@MainActor
struct PaywallOfferingsSnapshotTests {
    @Test func `Lifetime is read only when the paywall sells it`() {
        let offering = offering([annual, monthly, lifetime])
        let hidden = PaywallOfferingsSnapshot.parse(offering, sellsLifetime: false)
        #expect(hidden?.annualDisplay == "$29.99")
        #expect(hidden?.lifetimeDisplay == nil)
        #expect(PaywallOfferingsSnapshot.parse(offering, sellsLifetime: true)?.lifetimeDisplay == "$69.99")
    }

    @Test func `An offering without Lifetime reads the same either way`() {
        let offering = offering([annual, monthly])
        let sells = PaywallOfferingsSnapshot.parse(offering, sellsLifetime: true)
        #expect(sells != nil)
        #expect(sells == PaywallOfferingsSnapshot.parse(offering, sellsLifetime: false))
    }

    private var annual: Package { package(.annual, "29.99", .autoRenewableSubscription) }
    private var monthly: Package { package(.monthly, "4.99", .autoRenewableSubscription) }
    private var lifetime: Package { package(.lifetime, "69.99", .nonConsumable) }

    private func package(_ type: PackageType, _ price: String, _ productType: StoreProduct.ProductType) -> Package {
        Package(
            identifier: "\(type.rawValue)",
            packageType: type,
            storeProduct: TestStoreProduct(
                localizedTitle: "Pillie Plus",
                price: Decimal(string: price)!,
                currencyCode: "USD",
                localizedPriceString: "$" + price,
                productIdentifier: "test.\(type.rawValue)",
                productType: productType,
                localizedDescription: "",
                locale: Locale(identifier: "en_US")
            ).toStoreProduct(),
            offeringIdentifier: "default",
            webCheckoutUrl: nil
        )
    }

    private func offering(_ packages: [Package]) -> Offering {
        Offering(identifier: "default", serverDescription: "", availablePackages: packages, webCheckoutUrl: nil)
    }
}
