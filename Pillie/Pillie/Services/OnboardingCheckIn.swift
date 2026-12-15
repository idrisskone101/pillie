//
//  OnboardingCheckIn.swift
//  Pillie
//

import Foundation

/// The dose or task an onboarding pick logged. It answers a setup question rather than
/// being a check-in made in the app, so the review ask never counts it on its own
/// (ADR 0010). Onboarding completion clears the pick's other keys but keeps this one.
enum OnboardingCheckIn {
    static let dayKey = "pillie_onboarding_check_in_day"
    static let timeZoneKey = "pillie_onboarding_check_in_time_zone"

    static func record(day: Date, in defaults: UserDefaults = .standard) {
        defaults.set(day, forKey: dayKey)
        defaults.set(Calendar.current.timeZone.identifier, forKey: timeZoneKey)
    }

    /// The day it was logged on, the same date after a time zone change.
    static func day(in defaults: UserDefaults = .standard) -> Date? {
        guard let stored = defaults.object(forKey: dayKey) as? Date else { return nil }
        return StoredDay.day(of: stored, writtenIn: defaults.string(forKey: timeZoneKey))
    }
}

extension PillStore {
    /// The streak reached the method's threshold for the review ask. A streak made only of the
    /// onboarding check-in waits for a check-in made in the app.
    func reviewAskStreakIsReady(defaults: UserDefaults = .standard) -> Bool {
        let streak = completedTaskStreak
        guard streak >= ReviewAsk.streakThreshold(for: pack.method) else { return false }
        guard streak == 1, let checkInDay = OnboardingCheckIn.day(in: defaults) else { return true }
        return !(statusForDate(checkInDay) == .taken && doseRecord(from: checkInDay, to: today).taken == 1)
    }
}
