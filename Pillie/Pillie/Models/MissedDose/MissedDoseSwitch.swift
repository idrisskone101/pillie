import Foundation

/// The one switch the missed dose notice sits behind. On in Release since ENG-323. A Debug
/// build is on too, and turns it off from the developer menu or
/// `pillie://debug/missed-dose?switch=off` to see the app without it.
enum MissedDoseSwitch {
    #if DEBUG
    static let storageKey = "pillieDebugMissedDoseOn"
    static var isOn: Bool {
        get { UserDefaults.standard.object(forKey: storageKey) as? Bool ?? true }
        set { UserDefaults.standard.set(newValue, forKey: storageKey) }
    }

    /// `pillie://debug/missed-dose?switch=on|off`. Any other link leaves the switch alone.
    static func open(_ url: URL) {
        let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
        switch query.last(where: { $0.name == "switch" })?.value {
        case "on": isOn = true
        case "off": isOn = false
        default: break
        }
    }
    #else
    static let isOn = true
    #endif
}
