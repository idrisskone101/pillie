import Foundation

/// The plan-end push's userInfo and where its tap goes, shared by the request
/// builder and the tap handler so the two can never drift apart.
enum PlanEndNoticeTap {
    typealias Kind = ReminderSchedulePlanner.PlanEndNoticeIntent.Kind

    private static let requestKindValue = "planEnd"
    private static let kindKey = "planEndKind"

    static func userInfo(for kind: Kind) -> [AnyHashable: Any] {
        [NotificationManager.PayloadKey.requestKind: requestKindValue, kindKey: kind.rawValue]
    }

    /// Nil unless the notification is a plan-end push of a known kind.
    static func kind(from userInfo: [AnyHashable: Any]) -> Kind? {
        guard userInfo[NotificationManager.PayloadKey.requestKind] as? String == requestKindValue else { return nil }
        return (userInfo[kindKey] as? String).flatMap(Kind.init(rawValue:))
    }

    /// The warning opens Apple's subscription sheet, where she can turn
    /// renewal back on. The ended note only opens the app: the wall is there.
    static func open(_ kind: Kind) {
        guard kind == .warning else { return }
        SettingsPendingDestination.request(.manageSubscription)
    }
}
