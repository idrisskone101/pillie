//
//  KeptNotificationManager.swift
//  PillieTests
//
//  Hosted XCTest aborts on the Xcode 27 beta when an implicitly @MainActor
//  class deallocates inside a test, so managers built for a test live for
//  the whole process.
//

@testable import Pillie

@MainActor
enum KeptNotificationManager {
    private static var kept: [NotificationManager] = []

    static func make(hasBlockerSetup: Bool) -> NotificationManager {
        let manager = NotificationManager(blocking: StubReminderAppBlocking(hasAppsSelected: hasBlockerSetup))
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
