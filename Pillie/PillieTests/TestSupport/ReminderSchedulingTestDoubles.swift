//
//  ReminderSchedulingTestDoubles.swift
//  PillieTests
//

@testable import Pillie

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
