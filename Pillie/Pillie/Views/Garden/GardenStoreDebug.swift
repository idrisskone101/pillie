#if DEBUG
import Foundation

extension GardenStore {
    enum DebugRequest {
        case show(GardenDebugSample, today: DayStamp)
        case startOver
        case act(GardenPotActionLink)
    }

    /// What a debug link asked of the garden. The tabs take it when they hear
    /// `pillieDebugGarden`, or when they are built if the link also turned the garden on.
    static var pendingDebug: DebugRequest?

    static func open(_ link: GardenDebugLink, today: DayStamp) {
        switch link {
        case .off:
            GardenSwitch.isOn = false
            return
        case .on(startOver: false):
            GardenSwitch.isOn = true
            return
        case .on(startOver: true):
            pendingDebug = .startOver
        case .sample(let sample):
            pendingDebug = .show(sample, today: today)
            GardenCloser.debugCalmMotion = sample.calmMotion
        }
        GardenSwitch.isOn = true
        NotificationCenter.default.post(name: .pillieDebugGarden, object: nil)
    }

    /// `pillie://debug/garden-action`: the Garden screen does it as VoiceOver's action would.
    static func act(_ url: URL) {
        guard let link = GardenPotActionLink(url) else { return }
        pendingDebug = .act(link)
        NotificationCenter.default.post(name: .pillieDebugGarden, object: nil)
    }
}

extension Notification.Name {
    /// `GardenStore.pendingDebug` is waiting. The tabs take it and open the Garden tab.
    static let pillieDebugGarden = Notification.Name("pillieDebugGarden")
}
#endif
