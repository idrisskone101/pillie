//
//  ClassicPaywallCheckoutBuilder.swift
//  Pillie
//
//  Most of its copy lives under `paywall.classic.` in Commerce.xcstrings.
//

import Foundation

enum ClassicPaywallCheckoutBuilder {
    static func build(
        verb: PaywallCTAVerb,
        offerings: PaywallOfferingsSnapshot?,
        selection: PaywallPurchaseIntent,
        concept: PaywallConcept = .control,
        locale: Locale
    ) -> ClassicPaywallCheckout {
        guard let offerings else {
            return placeholder(selection: selection, locale: locale)
        }

        var offers: [ClassicTileContent] = [
            year(offerings, concept: concept, locale: locale),
            ClassicTileContent(
                intent: .subscribe(.month),
                title: commerce("paywall.stack.month.title", locale),
                primaryLine: commerce("paywall.classic.paywall.stack.month.primary_line", locale),
                trailingPrice: offerings.monthlyDisplay,
                ctaPrice: offerings.monthlyDisplay
            )
        ]
        if let lifetimeDisplay = offerings.lifetimeDisplay {
            offers.append(ClassicTileContent(
                intent: .lifetime,
                title: commerce("paywall.stack.lifetime.title", locale),
                primaryLine: commerce("paywall.classic.paywall.stack.lifetime.primary_line", locale),
                trailingPrice: lifetimeDisplay,
                ctaPrice: lifetimeDisplay
            ))
        }

        // A lifetime selection can outlive offerings that stop exposing it.
        let selected = offers.first { $0.intent == selection } ?? offers[0]

        return ClassicPaywallCheckout(
            selectedIntent: selected.intent,
            tiles: offers.map { $0.tile(isSelected: $0.intent == selected.intent) },
            primaryCTA: PillieLocalization.formatted(
                ctaKey(verb: verb, intent: selected.intent),
                table: "Commerce",
                locale: locale,
                arguments: selected.ctaPrice
            ),
            isPurchaseEnabled: true,
            footer: footer(for: selected.intent, locale: locale)
        )
    }

    private static func year(
        _ offerings: PaywallOfferingsSnapshot,
        concept: PaywallConcept,
        locale: Locale
    ) -> ClassicTileContent {
        func formatted(_ key: String, _ arguments: CVarArg...) -> String {
            String(format: commerce(key, locale), locale: locale, arguments: arguments)
        }

        // App Store guideline 3.1.2: the yearly price leads, and the price of a
        // day in the badge is the row's only worked-out price.
        if concept == .priceByDay, let daily = offerings.annualDailyDisplay {
            return ClassicTileContent(
                intent: .subscribe(.year),
                title: commerce("paywall.stack.year.title", locale),
                primaryLine: formatted("paywall.classic.paywall.stack.year.billed_line", offerings.annualDisplay),
                primaryLineIsPrice: true,
                trailingPrice: nil,
                badge: formatted("paywall.classic.paywall.stack.year.per_day_badge", daily),
                ctaPrice: offerings.annualDisplay
            )
        }

        let comparison = PaywallPriceComparison(
            annualPrice: offerings.annualPrice,
            monthlyPrice: offerings.monthlyPrice
        )
        return ClassicTileContent(
            intent: .subscribe(.year),
            title: commerce("paywall.stack.year.title", locale),
            primaryLine: formatted(
                "paywall.classic.paywall.stack.year.primary_line",
                monthlyEquivalentDisplay(
                    comparison: comparison,
                    currencyCode: offerings.currencyCode,
                    locale: locale
                ) ?? "-",
                offerings.annualDisplay
            ),
            trailingPrice: nil,
            badge: comparison.savingsPercent.map { formatted("paywall.stack.save_badge", Int64($0)) },
            ctaPrice: offerings.annualDisplay
        )
    }

    private static func placeholder(
        selection: PaywallPurchaseIntent,
        locale: Locale
    ) -> ClassicPaywallCheckout {
        let dash = "-"
        let offers = [
            ClassicTileContent(
                intent: .subscribe(.year),
                title: commerce("paywall.stack.year.title", locale),
                primaryLine: dash,
                trailingPrice: nil,
                ctaPrice: dash,
                accessibilityLabel: dash
            ),
            ClassicTileContent(
                intent: .subscribe(.month),
                title: commerce("paywall.stack.month.title", locale),
                primaryLine: commerce("paywall.classic.paywall.stack.month.primary_line", locale),
                trailingPrice: dash,
                ctaPrice: dash,
                accessibilityLabel: dash
            )
        ]
        let selected = offers.first { $0.intent == selection }?.intent ?? .subscribe(.year)
        return ClassicPaywallCheckout(
            selectedIntent: selected,
            tiles: offers.map { $0.tile(isSelected: $0.intent == selected) },
            primaryCTA: "",
            isPurchaseEnabled: false,
            footer: footer(for: selected, locale: locale)
        )
    }

    private static func footer(
        for intent: PaywallPurchaseIntent,
        locale: Locale
    ) -> ClassicPaywallFooter {
        let reassuranceKey = switch intent {
        case .subscribe: "paywall.classic.paywall.stack.footer.cancel_anytime"
        case .lifetime: "paywall.stack.footer.one_payment"
        }
        return ClassicPaywallFooter(
            reassurance: commerce(reassuranceKey, locale),
            restoreActionLabel: commerce("paywall.action.restore", locale)
        )
    }

    private static func ctaKey(
        verb: PaywallCTAVerb,
        intent: PaywallPurchaseIntent
    ) -> String {
        switch (verb, intent) {
        case (.keep, .subscribe(.year)): "paywall.classic.paywall.cta.keep_plus.billed_yearly"
        case (.keep, .subscribe(.month)): "paywall.classic.paywall.cta.keep_plus.billed_monthly"
        case (.keep, .lifetime): "paywall.classic.paywall.cta.keep_plus.once"
        case (.get, .subscribe(.year)): "paywall.classic.paywall.cta.get_plus.billed_yearly"
        case (.get, .subscribe(.month)): "paywall.classic.paywall.cta.get_plus.billed_monthly"
        case (.get, .lifetime): "paywall.classic.paywall.cta.get_plus.once"
        }
    }

    private static func commerce(_ key: String, _ locale: Locale) -> String {
        PillieLocalization.string(key, table: "Commerce", locale: locale)
    }

    private static func monthlyEquivalentDisplay(
        comparison: PaywallPriceComparison,
        currencyCode: String?,
        locale: Locale
    ) -> String? {
        let formatter = NumberFormatter()
        formatter.numberStyle = .currency
        formatter.locale = locale
        if let currencyCode {
            formatter.currencyCode = currencyCode
        }
        guard let value = comparison.monthlyEquivalentString(using: formatter) else {
            return nil
        }
        return PillieLocalization.formatted(
            "paywall.classic.paywall.stack.monthly_equivalent",
            table: "Commerce",
            locale: locale,
            arguments: value
        )
    }
}

private struct ClassicTileContent {
    let intent: PaywallPurchaseIntent
    let title: String
    let primaryLine: String
    var primaryLineIsPrice = false
    let trailingPrice: String?
    var badge: String?
    let ctaPrice: String
    var accessibilityLabel: String?

    func tile(isSelected: Bool) -> ClassicPaywallStackTile {
        ClassicPaywallStackTile(
            intent: intent,
            title: title,
            primaryLine: primaryLine,
            primaryLineIsPrice: primaryLineIsPrice,
            trailingPrice: trailingPrice,
            badge: badge,
            isSelected: isSelected,
            accessibilityLabel: accessibilityLabel
                ?? [title, primaryLine, badge ?? trailingPrice]
                    .compactMap { $0 }
                    .joined(separator: ", ")
        )
    }
}
