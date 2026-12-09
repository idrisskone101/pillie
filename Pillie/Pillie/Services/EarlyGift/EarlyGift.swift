//
//  EarlyGift.swift
//  Pillie
//
//  ADR 0008, 2026-12-08: a grandfathered (pre-cutover) install that does not
//  pay is gifted lifetime Pillie Plus through an App Store offer code. It
//  keeps its free terms for 30 days from its first launch of version 3; after
//  that the gift screen is its wall. Claiming stays free either way.
//

import Foundation

struct EarlyGift: Equatable, Sendable {
    static let waitingDays = 30

    /// The first v3 launch that handed out the gift. Keychain-backed, so a
    /// reinstall cannot restart the 30 days.
    let startedAt: Date

    enum Phase: Equatable {
        /// Free terms still hold. `daysLeft` is 30 on the start day and 0 on
        /// the last waiting day.
        case waiting(daysLeft: Int)
        /// The gift screen is the wall until the gift is claimed.
        case required
    }

    /// Start of the last waiting day: the start day plus 30.
    func lastWaitingDay(calendar: Calendar) -> Date {
        day(offset: Self.waitingDays, calendar: calendar)
    }

    /// Local midnight after the last waiting day: free reminders stop here.
    func requiredAt(calendar: Calendar) -> Date {
        day(offset: Self.waitingDays + 1, calendar: calendar)
    }

    func phase(now: Date, calendar: Calendar) -> Phase {
        guard now < requiredAt(calendar: calendar) else { return .required }
        let elapsed = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: startedAt),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        return .waiting(daysLeft: min(Self.waitingDays, max(0, Self.waitingDays - elapsed)))
    }

    private func day(offset: Int, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: startedAt)
        return calendar.date(byAdding: .day, value: offset, to: start)
            ?? start.addingTimeInterval(Double(offset) * 86_400)
    }
}

/// The offer code from the current RevenueCat offering's metadata. Its
/// presence is the switch for the whole gift: no valid code, no gift.
struct EarlyGiftCode: Equatable, Sendable {
    static let metadataKey = "early_gift_code"

    let rawValue: String

    /// App Store offer codes are letters and digits. Anything else reads as no code.
    init?(_ raw: String?) {
        guard let raw, !raw.isEmpty,
              raw.unicodeScalars.allSatisfy({ $0.isASCII && CharacterSet.alphanumerics.contains($0) })
        else { return nil }
        rawValue = raw
    }

    init?(offeringMetadata: [String: Any]) {
        self.init(offeringMetadata[Self.metadataKey] as? String)
    }

    /// Apple's redemption page: the App Store opens its own sheet with the code filled in.
    var redemptionURL: URL {
        var components = URLComponents(string: "https://apps.apple.com/redeem")!
        components.queryItems = [
            URLQueryItem(name: "ctx", value: "offercodes"),
            URLQueryItem(name: "id", value: PillieAppStore.appleID),
            URLQueryItem(name: "code", value: rawValue),
        ]
        return components.url!
    }
}

/// Whether this launch hands out the gift. Mirrors `ExistingUserTrialGrant`:
/// a pure classifier, with the caller writing the start date exactly once.
enum EarlyGiftStart {
    enum Decision: Equatable {
        case start
        case suppressed(Reason)
    }

    enum Reason: Equatable {
        case postCutoverInstall
        case alreadyStarted
        case stillOnboarding
        /// `hasPlusAccess` is a stale `false` until RevenueCat answers.
        case entitlementUnresolved
        /// The kill switch and the gift code arrive with the offering.
        case configurationUnresolved
        case hardPaywallDisabled
        case noGiftCode
        /// A subscriber, or a Reverse Trial still running. If that access
        /// lapses later, the 30 days start then.
        case hasPlusAccess
    }

    struct State: Equatable {
        let termsCohort: TrialTermsCohort
        let alreadyStarted: Bool
        let isOnboardingComplete: Bool
        let isEntitlementResolved: Bool
        let isConfigurationResolved: Bool
        let hardPaywallEnabled: Bool
        let hasGiftCode: Bool
        /// Plus entitlement or an active Reverse Trial.
        let hasPlusAccess: Bool
    }

    static func evaluate(_ state: State) -> Decision {
        if state.termsCohort == .postCutover { return .suppressed(.postCutoverInstall) }
        if state.alreadyStarted { return .suppressed(.alreadyStarted) }
        if !state.isOnboardingComplete { return .suppressed(.stillOnboarding) }
        if !state.isEntitlementResolved { return .suppressed(.entitlementUnresolved) }
        if !state.isConfigurationResolved { return .suppressed(.configurationUnresolved) }
        if !state.hardPaywallEnabled { return .suppressed(.hardPaywallDisabled) }
        if !state.hasGiftCode { return .suppressed(.noGiftCode) }
        if state.hasPlusAccess { return .suppressed(.hasPlusAccess) }
        return .start
    }
}
