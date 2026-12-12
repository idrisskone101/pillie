//
//  OnboardingReminderCommit.swift
//  Pillie
//
//  Orders the Reminder Time commit during Protection Plan Onboarding (#196).
//  The legacy commit scheduled local notifications (via the reminder-time save)
//  before notification authorization was requested, so on a fresh install iOS
//  rejected every request with UNErrorCode 2003 ("Source is not authorized")
//  and analytics recorded an error storm. This type owns the safe ordering:
//  persist the chosen time first, then resolve authorization, and only touch
//  the notification pipeline after a grant. A denial is product state, not an
//  error — onboarding continues without scheduling.
//

import Foundation

protocol OnboardingReminderCommit {
    func saveReminderTime(hour: Int, minute: Int)
    func commitRoutine()
    func trackPermissionRequested()
    func requestAuthorization(completion: @escaping (_ granted: Bool) -> Void)
    func trackPermissionCompleted(granted: Bool)
    func scheduleReminders()
}

extension OnboardingReminderCommit {
    func run(hour: Int, minute: Int, completion: @escaping () -> Void) {
        saveReminderTime(hour: hour, minute: minute)
        commitRoutine()
        trackPermissionRequested()
        requestAuthorization { granted in
            trackPermissionCompleted(granted: granted)
            if granted {
                scheduleReminders()
            }
            completion()
        }
    }
}

/// Production wiring: persists through `ScheduleCriticalSettingChange`,
/// resolves authorization through `NotificationManager` (which delivers the
/// outcome on the main queue), and schedules only after a grant.
struct LiveOnboardingReminderCommit: OnboardingReminderCommit {
    let store: PillStore
    let telemetry: OnboardingTelemetry
    let todayPick: OnboardingTodayPick?

    func saveReminderTime(hour: Int, minute: Int) {
        ScheduleCriticalSettingChange.saveOnboardingReminderTime(store: store, hour: hour, minute: minute)
    }

    func commitRoutine() {
        todayPick?.commit(to: store)
    }

    func trackPermissionRequested() {
        telemetry.notificationPermissionRequested()
    }

    func requestAuthorization(completion: @escaping (_ granted: Bool) -> Void) {
        NotificationManager.shared.requestAuthorization(completion: completion)
    }

    func trackPermissionCompleted(granted: Bool) {
        telemetry.notificationPermissionCompleted(granted: granted)
    }

    func scheduleReminders() {
        ScheduleCriticalSettingChange.scheduleOnboardingReminders(store: store)
    }
}
