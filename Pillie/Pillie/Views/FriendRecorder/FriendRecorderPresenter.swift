//
//  FriendRecorderPresenter.swift
//  Pillie
//

import os
import SwiftUI
import UIKit

/// Shows recorder mode over whatever is on screen. A cover on the root view
/// cannot present while a sheet is up (Settings > Reminder sound, any Home
/// sheet), and the invite link can arrive at any moment, so recorder mode
/// presents from the top-most controller instead.
enum FriendRecorderPresenter {
    private static let logger = Logger(subsystem: "com.idrisskone.pillie", category: "reminder-sound")

    static func present(_ start: FriendRecorderStart, locale: Locale) {
        guard let root = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController })
            .first
        else {
            logger.error("Pillie found no window to show recorder mode in")
            return
        }
        var top = root
        while let next = top.presentedViewController, !next.isBeingDismissed {
            // A second link while recording keeps the take the friend is on.
            if next is FriendRecorderHost { return }
            top = next
        }
        let host = FriendRecorderHost(rootView: FriendRecorderCover(start: start, locale: locale, onClose: {}))
        host.rootView = FriendRecorderCover(start: start, locale: locale) { [weak host] in
            host?.dismiss(animated: true)
        }
        host.modalPresentationStyle = .fullScreen
        host.overrideUserInterfaceStyle = .light
        top.present(host, animated: true)
    }
}

private final class FriendRecorderHost: UIHostingController<FriendRecorderCover> {}

private struct FriendRecorderCover: View {
    let start: FriendRecorderStart
    let locale: Locale
    let onClose: () -> Void

    var body: some View {
        FriendRecorderView(start: start, onClose: onClose)
            .environment(\.locale, locale)
            .preferredColorScheme(.light)
    }
}
