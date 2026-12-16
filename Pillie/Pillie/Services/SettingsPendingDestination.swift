import Foundation

/// A place outside Settings (What's New, elsewhere) asked Settings to open, for Settings to
/// take the next time it is on screen. Settings may not exist yet when the request arrives,
/// so it waits here, the way `IncomingSoundFile` holds an opened sound file for the same reason.
enum SettingsPendingDestination {
    case reminderSound
    case missedDose
    /// Apple's subscription sheet, from the plan-end warning.
    case manageSubscription

    private(set) static var pending: SettingsPendingDestination?

    static func request(_ destination: SettingsPendingDestination) {
        pending = destination
        NotificationCenter.default.post(name: .pillieOpenTab, object: PillieTab.settings)
        NotificationCenter.default.post(name: .pillieSettingsPendingDestination, object: nil)
    }

    /// Settings takes it once, so appearing again doesn't reopen it.
    static func take() -> SettingsPendingDestination? {
        defer { pending = nil }
        return pending
    }
}

extension Notification.Name {
    static let pillieSettingsPendingDestination = Notification.Name("pillieSettingsPendingDestination")
}
