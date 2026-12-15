//
//  PaywallPriceComparison.swift
//  Pillie
//
//  Pure, testable derivation of the annual-vs-monthly comparison shown on the
//  paywall. Both the "$X/mo" equivalent and the "N months free" badge are computed from
//  the real StoreKit / RevenueCat prices, so the paywall never shows a hardcoded or
//  inflated saving (issue #79: no fake stats). A value type with no SwiftUI or
//  RevenueCat dependency, so the math is unit-tested without any host / main-actor
//  deinit hazard — the view feeds it the live package prices.
//

import Foundation

struct PaywallPriceComparison: Equatable {
    let annualPrice: Decimal
    let monthlyPrice: Decimal

    /// The annual price spread evenly across twelve months.
    var monthlyEquivalent: Decimal {
        annualPrice / 12
    }

    /// The annual price spread evenly across 365 days.
    var dailyEquivalent: Decimal {
        annualPrice / 365
    }

    /// How many months of the monthly plan the annual buyer effectively gets free —
    /// "pay for N, get 12" math against the real prices (issue #162's annual anchor).
    /// `nil` when there is no honest saving to show: non-positive prices, or an annual
    /// plan that costs a full year of monthly or more.
    var monthsFree: Int? {
        guard monthlyPrice > 0, annualPrice > 0 else { return nil }
        let annual = (annualPrice as NSDecimalNumber).doubleValue
        let monthly = (monthlyPrice as NSDecimalNumber).doubleValue
        let paidMonths = Int((annual / monthly).rounded())
        let free = 12 - paidMonths
        return free > 0 ? free : nil
    }

    /// Annual-vs-twelve-months savings as a whole percent for the Paper SAVE badge.
    /// `nil` when there is no honest saving to show.
    var savingsPercent: Int? {
        guard monthlyPrice > 0, annualPrice > 0 else { return nil }
        let annual = (annualPrice as NSDecimalNumber).doubleValue
        let monthly = (monthlyPrice as NSDecimalNumber).doubleValue
        let fullYearMonthly = monthly * 12
        guard fullYearMonthly > annual else { return nil }
        let percent = Int(((1 - annual / fullYearMonthly) * 100).rounded())
        return percent > 0 ? percent : nil
    }

    /// The "$X/mo" string for the annual plan's monthly equivalent, formatted with the
    /// store-provided currency formatter so it matches the user's locale and currency.
    func monthlyEquivalentString(using formatter: NumberFormatter) -> String? {
        formatter.string(from: monthlyEquivalent as NSDecimalNumber)
    }

    /// The price of a day, rounded up to the currency's smallest unit so it never
    /// reads cheaper than it is: "9¢", "€0.09", "¥11". `nil` without a price.
    func dailyEquivalentString(using formatter: NumberFormatter) -> String? {
        guard annualPrice > 0 else { return nil }
        var exact = dailyEquivalent
        var daily = Decimal()
        NSDecimalRound(&daily, &exact, formatter.maximumFractionDigits, .up)
        if formatter.currencyCode == "USD", daily < 1 {
            return "\(daily * 100)¢"
        }
        return formatter.string(from: daily as NSDecimalNumber)
    }
}
