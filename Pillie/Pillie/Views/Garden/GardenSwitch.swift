import Foundation

/// The one switch the whole garden sits behind. Off means three tabs and no garden code runs.
/// A Release build has it off until ENG-303; a Debug build turns it on from the developer
/// menu or `pillie://debug/garden`.
enum GardenSwitch {
    #if DEBUG
    static let storageKey = "pillieDebugGardenOn"
    static var isOn: Bool {
        get { UserDefaults.standard.bool(forKey: storageKey) }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }
    #else
    static let isOn = false
    #endif
}
