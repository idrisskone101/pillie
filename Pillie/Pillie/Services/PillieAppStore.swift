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
    /// https://developer.apple.com/documentation/appclip/configuring-the-launch-experience-of-your-app-clip
    static let clipURL = URL(string: "https://appclip.apple.com/id?=\(clipBundleID)")!

    /// True for the default App Clip link, with or without extra parameters.
    static func isClipURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https",
              url.host?.lowercased() == "appclip.apple.com",
              url.path == "/id",
              let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
        else { return false }
        return items.contains { $0.name.isEmpty && $0.value == clipBundleID }
    }
}
