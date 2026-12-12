//
//  ReminderSchedulingTelemetry.swift
//  Pillie
//

import Foundation
import os

/// What reminder scheduling reports.
protocol ReminderSchedulingTelemetry {
    func schedulingFailed(_ error: any Error)
    func smartReminderRetryScheduled(count: Int)
}

struct LiveReminderSchedulingTelemetry: ReminderSchedulingTelemetry {
    func schedulingFailed(_ error: any Error) {
        os_log(.error, "Pillie schedule error: %{public}@", error.localizedDescription)
        ProductAnalyticsTelemetry.live.trackError(
            .notifications, error: error, context: ["operation": "schedule"]
        )
    }

    func smartReminderRetryScheduled(count: Int) {
        ProductAnalyticsTelemetry.live.smartReminderRetryScheduled(count: count)
    }
}
