//
//  KeptNotificationManager.swift
//  PillieTests
//
//  Hosted XCTest aborts on the Xcode 27 beta when an implicitly @MainActor
//  class deallocates inside a test, so managers built with an injected
//  blocker-setup closure live for the whole process.
//

@testable import Pillie

@MainActor
enum KeptNotificationManager {
    private static var kept: [NotificationManager] = []

    static func make(hasBlockerSetup: @escaping () -> Bool) -> NotificationManager {
        let manager = NotificationManager(blocking: StubReminderAppBlocking(hasAppsSelected: hasBlockerSetup()))
        kept.append(manager)
        return manager
    }

    /// A manager that schedules through `center`, as the app does outside tests.
    static func make(center: any NotificationCenterScheduling, hasPlusAccess: @escaping () -> Bool) -> NotificationManager {
        let manager = NotificationManager(
            center: center,
            isRunningTests: false,
            blocking: StubReminderAppBlocking(),
            telemetry: RecordingReminderSchedulingTelemetry(),
            hasPlusAccess: hasPlusAccess
        )
        kept.append(manager)
        return manager
    }
}

/// App Blocking that schedules nothing.
struct StubReminderAppBlocking: ReminderAppBlocking {
    var hasAppsSelected = false

    func scheduleDeviceActivityBlock(hour: Int, minute: Int) {}
}

/// Keeps what reminder scheduling reported, and sends nothing.
final class RecordingReminderSchedulingTelemetry: ReminderSchedulingTelemetry {
    private(set) var errors: [any Error] = []
    private(set) var retryCounts: [Int] = []

    func schedulingFailed(_ error: any Error) {
        errors.append(error)
    }

    func smartReminderRetryScheduled(count: Int) {
        retryCounts.append(count)
    }
}
