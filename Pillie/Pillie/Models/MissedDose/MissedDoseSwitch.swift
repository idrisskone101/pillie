import Foundation

/// The one switch the missed dose notice sits behind. It is off in Release until the last
/// ticket of ENG-312. A Debug build turns it on from the developer menu or
/// `pillie://debug/missed-dose?switch=on`.
enum MissedDoseSwitch {
    #if DEBUG
    static let storageKey = "pillieDebugMissedDoseOn"
    static var isOn: Bool {
        get { UserDefaults.standard.object(forKey: storageKey) as? Bool ?? false }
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
    static let isOn = false
    #endif
}
