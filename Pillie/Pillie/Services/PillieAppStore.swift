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

    /// Ask a friend's link: a page on Pillie's site (`docs/record.html`) with
    /// "Get Pillie" and "Open the recorder" (`pillie://record`). The site has
    /// no domain of its own, so a universal link is not possible.
    static let recordInviteURL = URL(string: "https://idrisskone101.github.io/pillie/record")!
}
