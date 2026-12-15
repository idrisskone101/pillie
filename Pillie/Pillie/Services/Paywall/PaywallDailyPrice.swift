//
//  PaywallDailyPrice.swift
//  Pillie
//

import Foundation

enum PaywallDailyPrice {
    /// The yearly price split over 365 days, rounded up to the currency's
    /// smallest unit so it never reads cheaper than it is: "9¢", "€0.09", "¥11".
    /// `formatter` is the store product's own. Nil without a price.
    static func display(annualPrice: Decimal, currencyCode: String?, formatter: NumberFormatter?) -> String? {
        guard annualPrice > 0, let formatter else { return nil }
        var exact = annualPrice / 365
        var daily = Decimal()
        NSDecimalRound(&daily, &exact, formatter.maximumFractionDigits, .up)
        if currencyCode == "USD", daily < 1 {
            return "\(daily * 100)¢"
        }
        return formatter.string(from: daily as NSDecimalNumber)
    }
}
