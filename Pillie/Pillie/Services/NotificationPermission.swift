//
//  NotificationPermission.swift
//  Pillie
//

import Foundation
import UserNotifications

/// Pillie's notification authorization, refreshed on demand.
@Observable
final class NotificationPermission {
    static let shared = NotificationPermission()

    private(set) var status: UNAuthorizationStatus = .notDetermined

    /// Whether the person turned notifications off for Pillie. Only `.denied`
    /// counts: Settings has no Notifications switch to turn on before the prompt.
    var isDenied: Bool { status == .denied }

    func refresh() async {
        status = await UNUserNotificationCenter.current().notificationSettings().authorizationStatus
    }
}
