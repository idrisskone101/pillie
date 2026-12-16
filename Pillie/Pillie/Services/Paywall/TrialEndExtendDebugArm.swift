//
//  TrialEndExtendDebugArm.swift
//  Pillie
//

#if DEBUG
import Foundation
import RevenueCat

/// `pillie://debug/trial-end-extend?arm=default|v2` (ENG-325). The RevenueCat
/// Test Store offering has no `extend` package, so the trial-end wall reads
/// this offering in its place: the arm's own `extend` package, at that arm's
/// App Store US price with a one-week free intro. It goes through the same
/// `PaywallPurchaseBridge.extendPackage(current:)` lookup as a real offering.
enum TrialEndExtendDebugArm: String {
    case control = "default"
    case priceTestV2 = "v2"

    init?(productID: String) {
        switch productID {
        case "com.idrisskone.pillie.plus.annual.extend": self = .control
        case "com.idrisskone.pillie.plus.annual.extend.v2": self = .priceTestV2
        default: return nil
        }
    }

    var offering: Offering {
        let offeringID: String
        let productID: String
        let price: Decimal
        let display: String
        switch self {
        case .control:
            offeringID = "default"
            productID = "com.idrisskone.pillie.plus.annual.extend"
            price = Decimal(string: "29.99")!
            display = "$29.99"
        case .priceTestV2:
            offeringID = "price_test_v2"
            productID = "com.idrisskone.pillie.plus.annual.extend.v2"
            price = Decimal(string: "39.99")!
            display = "$39.99"
        }
        let product = TestStoreProduct(
            localizedTitle: "Pillie Plus",
            price: price,
            currencyCode: "USD",
            localizedPriceString: display,
            productIdentifier: productID,
            productType: .autoRenewableSubscription,
            localizedDescription: "Yearly, 1 week free",
            subscriptionPeriod: SubscriptionPeriod(value: 1, unit: .year),
            introductoryDiscount: TestStoreProductDiscount(
                identifier: "free_week",
                price: 0,
                localizedPriceString: "$0.00",
                paymentMode: .freeTrial,
                subscriptionPeriod: SubscriptionPeriod(value: 1, unit: .week),
                numberOfPeriods: 1,
                type: .introductory
            ),
            locale: Locale(identifier: "en_US")
        ).toStoreProduct()
        let package = Package(
            identifier: PaywallPurchaseBridge.extendPackageIdentifier,
            packageType: .custom,
            storeProduct: product,
            offeringIdentifier: offeringID,
            webCheckoutUrl: nil
        )
        return Offering(
            identifier: offeringID,
            serverDescription: offeringID,
            availablePackages: [package],
            webCheckoutUrl: nil
        )
    }
}
#endif
