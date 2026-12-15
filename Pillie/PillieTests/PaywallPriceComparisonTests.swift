//
//  PaywallPriceComparisonTests.swift
//  PillieTests
//

import XCTest
@testable import Pillie

final class PaywallPriceComparisonTests: XCTestCase {
    func testMonthlyEquivalentIsTheAnnualPriceSpreadAcrossTwelveMonths() {
        let comparison = PaywallPriceComparison(annualPrice: 49.99, monthlyPrice: 9.99)
        // 49.99 / 12 = 4.16583...
        XCTAssertEqual(
            (comparison.monthlyEquivalent as NSDecimalNumber).doubleValue,
            4.1658,
            accuracy: 0.0005
        )
    }

    func testMonthsFreeIsDerivedFromRealPricesNotHardcoded() {
        // Reverse Trial pricing (issue #162): $29.99/yr vs $4.99/mo — the annual price
        // buys ~6 months of monthly, so the honest anchor is "6 months free", computed
        // from the live prices rather than copied from a mock.
        let comparison = PaywallPriceComparison(annualPrice: 29.99, monthlyPrice: 4.99)
        XCTAssertEqual(comparison.monthsFree, 6)
    }

    func testMonthsFreeTracksWhateverPricesTheStoreReturns() {
        // The classic 10x-monthly annual yields the classic "2 months free".
        let comparison = PaywallPriceComparison(annualPrice: 49.90, monthlyPrice: 4.99)
        XCTAssertEqual(comparison.monthsFree, 2)
    }

    func testMonthsFreeIsNilWhenThereIsNoTruthfulSavingToClaim() {
        // An annual plan that costs a full year of monthly (or more) gives nothing free.
        XCTAssertNil(PaywallPriceComparison(annualPrice: 120, monthlyPrice: 9.99).monthsFree)

        // Degenerate / missing prices cannot produce a claim.
        XCTAssertNil(PaywallPriceComparison(annualPrice: 29.99, monthlyPrice: 0).monthsFree)
        XCTAssertNil(PaywallPriceComparison(annualPrice: 0, monthlyPrice: 4.99).monthsFree)
    }

    func testSavingsPercentMatchesAnnualVsTwelveMonths() {
        let comparison = PaywallPriceComparison(annualPrice: 39.99, monthlyPrice: 4.99)
        XCTAssertEqual(comparison.savingsPercent, 33)
    }

    func testMonthlyEquivalentStringUsesTheProvidedCurrencyFormatter() {
        let comparison = PaywallPriceComparison(annualPrice: 49.99, monthlyPrice: 9.99)
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: "en_US")
        XCTAssertEqual(comparison.monthlyEquivalentString(using: formatter), "$4.17")
    }

    func testDailyEquivalentStringRoundsUpToTheCurrencysSmallestUnit() throws {
        for (annual, currency, locale, expected) in [
            ("29.99", "USD", "en_US", "9¢"),
            ("39.99", "USD", "en_US", "11¢"),
            ("365", "USD", "en_US", "$1.00"),
            ("365.01", "USD", "en_US", "$1.01"),
            ("29.99", "GBP", "en_GB", "£0.09"),
            ("4500", "JPY", "ja_JP", "¥13"),
            ("0.01", "USD", "en_US", "1¢"),
        ] {
            let comparison = PaywallPriceComparison(
                annualPrice: try XCTUnwrap(Decimal(string: annual)), monthlyPrice: 4.99
            )
            let daily = comparison.dailyEquivalentString(using: formatter(currency, locale))
            // Japanese sets the full-width yen sign.
            XCTAssertEqual(daily?.replacingOccurrences(of: "\u{FFE5}", with: "¥"), expected, "\(annual) \(currency)")
        }
    }

    func testDailyEquivalentStringIsNilWithoutAPrice() {
        let comparison = PaywallPriceComparison(annualPrice: 0, monthlyPrice: 4.99)
        XCTAssertNil(comparison.dailyEquivalentString(using: formatter("USD", "en_US")))
    }

    private func formatter(_ currency: String, _ locale: String) -> NumberFormatter {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = Locale(identifier: locale)
        formatter.currencyCode = currency
        return formatter
    }
}
