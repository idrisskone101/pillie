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
    /// About two seconds of launch at 100 ms a try.
    private static let tries = 20

    static func present(_ start: FriendRecorderStart, locale: Locale) {
        show(start, locale: locale, triesLeft: tries)
    }

    private static func show(_ start: FriendRecorderStart, locale: Locale, triesLeft: Int) {
        guard let root = UIApplication.shared.connectedScenes
            .compactMap({ ($0 as? UIWindowScene)?.keyWindow?.rootViewController })
            .first
        else {
            // A link that launches Pillie can arrive before its window is key.
            retry(start, locale: locale, triesLeft: triesLeft, reason: "no key window")
            return
        }
        var top = root
        while let next = top.presentedViewController, !next.isBeingDismissed {
            // A second link while recording keeps the take the friend is on.
            if next is FriendRecorderHost { return }
            top = next
        }
        guard top.viewIfLoaded?.window != nil, !top.isBeingPresented else {
            retry(start, locale: locale, triesLeft: triesLeft, reason: "presentation in progress")
            return
        }
        let host = FriendRecorderHost(rootView: FriendRecorderCover(start: start, locale: locale, onClose: {}))
        host.rootView = FriendRecorderCover(start: start, locale: locale) { [weak host] in
            // From the presenter, so the share sheet's leftovers go too.
            host?.presentingViewController?.dismiss(animated: true)
        }
        host.modalPresentationStyle = .fullScreen
        host.overrideUserInterfaceStyle = .light
        top.present(host, animated: true)
        // UIKit drops a presentation that collides with one Pillie starts in
        // the same moment, as its launch sheets do. Try again if it did.
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            if !host.appeared, host.presentingViewController == nil {
                retry(start, locale: locale, triesLeft: triesLeft, reason: "presentation dropped")
            }
        }
    }

    private static func retry(_ start: FriendRecorderStart, locale: Locale, triesLeft: Int, reason: String) {
        guard triesLeft > 0 else {
            logger.error("Pillie could not show recorder mode: \(reason, privacy: .public)")
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(100))
            show(start, locale: locale, triesLeft: triesLeft - 1)
        }
    }
}

private final class FriendRecorderHost: UIHostingController<FriendRecorderCover> {
    /// Stays true after a quick Close, so the drop check never shows it twice.
    private(set) var appeared = false

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        appeared = true
    }
}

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
