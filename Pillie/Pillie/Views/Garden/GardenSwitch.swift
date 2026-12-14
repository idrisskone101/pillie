import Foundation

/// The one switch the whole garden sits behind. It is on. Off means three tabs and no garden
/// code runs, and only a Debug build can turn it off, from the developer menu or
/// `pillie://debug/garden?switch=off`.
enum GardenSwitch {
    #if DEBUG
    static let storageKey = "pillieDebugGardenOn"
    static var isOn: Bool {
        get { UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }
    #else
    static let isOn = true
    #endif
}
