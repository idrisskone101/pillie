//
//  EarlyGiftPresentation.swift
//  Pillie
//
//  Copy for the early gift screen, its thank-you and the Home row. Value
//  types, so the words and the mode are tested without a view.
//

import Foundation

/// The gift screen. `offer` can be put off with Later; `required` is the
/// wall after the 30 days and offers Restore purchases instead.
struct EarlyGiftContent: Equatable {
    enum Mode: Equatable {
        case offer
        case required

        init(_ phase: EarlyGift.Phase) {
            switch phase {
            case .waiting: self = .offer
            case .required: self = .required
            }
        }
    }

    /// Set once the gift, shown over Home on its own, has been closed.
    static let offerShownStorageKey = "earlyGiftOfferShown"

    let mode: Mode
    let handwritten: String
    let title: String
    let body: String
    /// Shown in small caps by style.
    let ticketLabel: String
    let ticketName: String
    let ticketBadge: String
    let rows: [String]
    let note: String
    let claimAction: String
    let laterAction: String
    let restoreAction: String

    static func make(mode: Mode, locale: Locale = PillieLocalization.appLocale) -> EarlyGiftContent {
        func commerce(_ key: String) -> String {
            PillieLocalization.string(key, table: "Commerce", locale: locale)
        }
        return EarlyGiftContent(
            mode: mode,
            handwritten: commerce("early_gift.handwritten"),
            title: commerce("early_gift.title"),
            body: commerce("early_gift.body"),
            ticketLabel: commerce("early_gift.ticket.label"),
            ticketName: commerce("early_gift.ticket.name"),
            ticketBadge: commerce("early_gift.ticket.badge"),
            rows: [
                commerce("early_gift.row.everything"),
                commerce("early_gift.row.never_charged"),
                commerce("early_gift.row.no_subscription"),
            ],
            note: commerce("early_gift.note"),
            claimAction: commerce("early_gift.claim"),
            laterAction: commerce("early_gift.later"),
            restoreAction: commerce("paywall.action.restore")
        )
    }

    /// When Apple's in-app sheet stands in for the App Store link, the code
    /// may have to be typed.
    static func typedCodeLine(_ code: EarlyGiftCode, locale: Locale = PillieLocalization.appLocale) -> String {
        PillieLocalization.formatted("early_gift.code_line", table: "Commerce", locale: locale, arguments: code.rawValue)
    }

    /// Once, over Home, the first time a waiting gift meets a non-Plus user.
    static func isOfferDue(phase: EarlyGift.Phase?, hasPlusAccess: Bool, alreadyShown: Bool) -> Bool {
        guard case .waiting = phase else { return false }
        return !hasPlusAccess && !alreadyShown
    }
}

struct EarlyGiftThanksContent: Equatable {
    let handwritten: String
    let title: String
    let body: String
    let status: String
    let action: String

    static func make(locale: Locale = PillieLocalization.appLocale) -> EarlyGiftThanksContent {
        func commerce(_ key: String) -> String {
            PillieLocalization.string(key, table: "Commerce", locale: locale)
        }
        return EarlyGiftThanksContent(
            handwritten: commerce("early_gift.thanks.handwritten"),
            title: commerce("early_gift.thanks.title"),
            body: commerce("early_gift.thanks.body"),
            status: commerce("early_gift.thanks.status"),
            action: commerce("early_gift.thanks.done")
        )
    }
}

/// The gift waiting in Home's strip slot. No countdown: it is a gift.
struct EarlyGiftHomeContent: Equatable {
    let title: String
    let line: String
    let actionTitle: String

    /// Nil outside the waiting days; after them the gift screen is the wall.
    static func make(phase: EarlyGift.Phase?, locale: Locale = PillieLocalization.appLocale) -> EarlyGiftHomeContent? {
        guard case .waiting = phase else { return nil }
        func commerce(_ key: String) -> String {
            PillieLocalization.string(key, table: "Commerce", locale: locale)
        }
        return EarlyGiftHomeContent(
            title: commerce("early_gift.home.title"),
            line: commerce("early_gift.home.line"),
            actionTitle: commerce("early_gift.home.open")
        )
    }
}
