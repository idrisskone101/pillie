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
    /// Opens the App Store on Pillie's review sheet.
    static let writeReviewURL = URL(string: "https://apps.apple.com/app/id\(appleID)?action=write-review")!
}
