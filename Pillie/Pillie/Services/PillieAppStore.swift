//
//  PillieAppStore.swift
//  Pillie
//

import Foundation

/// Pillie on the App Store: "Pillie: Birth Control Reminder".
nonisolated enum PillieAppStore {
    /// Digits only: AppsFlyer rejects an `id` prefix.
    static let appleID = "6759352439"
    static let url = URL(string: "https://apps.apple.com/app/id\(appleID)")!

    /// The friend recorder App Clip.
    static let clipBundleID = "com.idrisskone.pillie.Clip"
    /// Apple's default App Clip link. It opens nothing until a release with
    /// the clip is live on the App Store.
    /// https://developer.apple.com/help/app-store-connect/offer-app-clip-experiences/offer-a-default-app-clip-experience
    static let clipURL = URL(string: "https://appclip.apple.com/id?p=\(clipBundleID)")!

    /// True for the default App Clip link, with or without extra parameters.
    static func isClipURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "appclip.apple.com",
              url.path == "/id",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        else { return false }
        return items.contains { $0.name == "p" && $0.value == clipBundleID }
    }
}
