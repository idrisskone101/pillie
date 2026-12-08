//
//  LegacySunset.swift
//  Pillie
//
//  ADR 0008, 2026-12 amendment: a grandfathered (pre-cutover) install that
//  does not pay gets 7 more free days from its first launch of version 3,
//  then meets the same hard wall as everyone else.
//

import Foundation

struct LegacySunset: Equatable {
    static let freeDays = 7

    /// The first v3 launch that started the sunset. Keychain-backed, so a
    /// reinstall cannot restart it.
    let startedAt: Date

    enum Phase: Equatable {
        /// Free reminders still run. `daysLeft` is 7 on the start day and 0 on
        /// the last free day.
        case free(daysLeft: Int)
        case ended

        /// The count every surface shows: free days left counting today, 8 on
        /// the start day down to 1 on the last free day, so no number repeats.
        var freeDaysCountingToday: Int? {
            guard case .free(let daysLeft) = self else { return nil }
            return daysLeft + 1
        }
    }

    /// Start of the last day with free reminders: the start day plus 7.
    func lastFreeDay(calendar: Calendar) -> Date {
        day(offset: Self.freeDays, calendar: calendar)
    }

    /// Local midnight after the last free day: the moment reminders stop.
    func accessEnd(calendar: Calendar) -> Date {
        day(offset: Self.freeDays + 1, calendar: calendar)
    }

    func phase(calendar: Calendar, now: Date) -> Phase {
        guard now < accessEnd(calendar: calendar) else { return .ended }
        let elapsed = calendar.dateComponents(
            [.day],
            from: calendar.startOfDay(for: startedAt),
            to: calendar.startOfDay(for: now)
        ).day ?? 0
        return .free(daysLeft: min(Self.freeDays, max(0, Self.freeDays - elapsed)))
    }

    private func day(offset: Int, calendar: Calendar) -> Date {
        let start = calendar.startOfDay(for: startedAt)
        return calendar.date(byAdding: .day, value: offset, to: start)
            ?? start.addingTimeInterval(Double(offset) * 86_400)
    }
}

/// Whether this launch starts the sunset. Mirrors `ExistingUserTrialGrant`:
/// a pure classifier, with the caller writing the start date exactly once.
enum LegacySunsetStart {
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
        /// The kill switch can still roll everyone back to legacy terms.
        case configurationUnresolved
        case hardPaywallDisabled
        /// A subscriber, or a Reverse Trial still running. If that access
        /// lapses later, the sunset starts then, with its own 7 days.
        case hasPlusAccess
    }

    struct State: Equatable {
        let termsCohort: TrialTermsCohort
        let alreadyStarted: Bool
        let isOnboardingComplete: Bool
        let isEntitlementResolved: Bool
        let isConfigurationResolved: Bool
        let hardPaywallEnabled: Bool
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
        if state.hasPlusAccess { return .suppressed(.hasPlusAccess) }
        return .start
    }
}
