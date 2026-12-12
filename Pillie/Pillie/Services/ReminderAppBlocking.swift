//
//  ReminderAppBlocking.swift
//  Pillie
//

import Foundation

/// What reminder scheduling asks of App Blocking.
protocol ReminderAppBlocking {
    var hasAppsSelected: Bool { get }
    func scheduleDeviceActivityBlock(hour: Int, minute: Int)
}

/// Reads `AppBlockingManager.shared` on each call, so building a
/// `NotificationManager` never builds the blocking manager.
struct LiveReminderAppBlocking: ReminderAppBlocking {
    var hasAppsSelected: Bool { AppBlockingManager.shared.hasAppsSelected }

    func scheduleDeviceActivityBlock(hour: Int, minute: Int) {
        AppBlockingManager.shared.scheduleDeviceActivityBlock(hour: hour, minute: minute)
    }
}
