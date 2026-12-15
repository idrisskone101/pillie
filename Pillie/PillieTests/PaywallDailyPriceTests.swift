//
//  PaywallDailyPriceTests.swift
//  PillieTests
//

import Foundation
import Testing

@testable import Pillie

struct PaywallDailyPriceTests {
    /// 365 days in, and the result is never below the true price of a day.
    @Test(arguments: [
        ("29.99", "USD", "en_US", "9¢"),
        ("39.99", "USD", "en_US", "11¢"),
        ("365", "USD", "en_US", "$1.00"),
        ("365.01", "USD", "en_US", "$1.01"),
        ("29.99", "GBP", "en_GB", "£0.09"),
        ("4500", "JPY", "ja_JP", "¥13"),
        ("0.01", "USD", "en_US", "1¢"),
    ])
    func `A yearly price becomes the price of a day`(annual: String, currency: String, locale: String, expected: String) throws {
        let price = try #require(Decimal(string: annual))
        let display = PaywallDailyPrice.display(
            annualPrice: price, currencyCode: currency, formatter: formatter(currency, locale)
        )
        // Japanese sets the full-width yen sign.
        #expect(display?.replacingOccurrences(of: "\u{FFE5}", with: "¥") == expected)
    }

    @Test func `No price or no formatter gives nothing`() {
        #expect(PaywallDailyPrice.display(annualPrice: 0, currencyCode: "USD", formatter: formatter("USD", "en_US")) == nil)
        #expect(PaywallDailyPrice.display(annualPrice: 29.99, currencyCode: "USD", formatter: nil) == nil)
    }

    private func formatter(_ currency: String, _ locale: String) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: locale)
        formatter.currencyCode = currency
        return formatter
    }
}
