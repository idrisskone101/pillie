//
//  PillieClipApp.swift
//  PillieClip
//

import os
import SwiftUI

/// The App Clip: recorder mode and nothing else. A friend opens it from the
/// invite, records a sound, and sends it back through the share sheet.
@main
struct PillieClipApp: App {
    private static let logger = Logger(subsystem: "com.idrisskone.pillie.Clip", category: "clip")

    init() {
        PillieFontRegistration.registerFontsIfNeeded()
    }

    var body: some Scene {
        WindowGroup {
            FriendRecorderView(start: .intro, onClose: nil)
                .environment(\.locale, PillieLocalization.appLocale)
                .preferredColorScheme(.light)
                .onContinueUserActivity(NSUserActivityTypeBrowsingWeb) { activity in
                    // What the clip does never depends on the link.
                    Self.logger.info("Pillie clip opened from \(activity.webpageURL?.absoluteString ?? "no link", privacy: .public)")
                }
        }
    }
}
