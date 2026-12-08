//
//  WhatsNewEligibility.swift
//  Pillie
//
//  Whether this launch shows the "What's New" panel. A pure value-type
//  classifier in the style of `ExistingUserTrialGrant`: launch state in, a
//  decision with its suppression reason out. The caller marks the release seen
//  only when the panel is dismissed, so a deferred launch tries again later.
//

import Foundation

enum WhatsNewEligibility {
    enum Decision: Equatable {
        case show(WhatsNewRelease)
        case suppressed(Reason)

        enum Reason: Equatable {
            /// Onboarding owns the screen; it never shares it with the panel.
            case stillOnboarding
            /// The splash still covers the app.
            case splashShowing
            /// Every entry at or below this version was already seen, or there is none.
            case nothingUnseen
            /// Another root presentation (update-trial sheet, trial-end paywall,
            /// any sheet) is up or about to be. Stays unseen; tried again later.
            case otherPresentation
        }
    }

    struct State: Equatable {
        let currentVersion: AppVersion
        /// The last version whose panel this person dismissed. Fresh installs are
        /// seeded with the version they installed; nil is an existing user from
        /// before this feature.
        let lastSeenVersion: AppVersion?
        let isOnboardingComplete: Bool
        let isSplashShowing: Bool
        let isOtherPresentationActive: Bool
    }

    static func evaluate(
        _ state: State,
        releases: [WhatsNewRelease] = WhatsNewCatalog.releases
    ) -> Decision {
        if !state.isOnboardingComplete {
            return .suppressed(.stillOnboarding)
        }
        if state.isSplashShowing {
            return .suppressed(.splashShowing)
        }
        // Someone who skipped versions sees only the newest entry they have not seen.
        guard let release = WhatsNewCatalog.latest(atOrBelow: state.currentVersion, in: releases),
              state.lastSeenVersion.map({ release.version > $0 }) ?? true else {
            return .suppressed(.nothingUnseen)
        }
        if state.isOtherPresentationActive {
            return .suppressed(.otherPresentation)
        }
        return .show(release)
    }
}

/// The one persisted fact: the app version whose panel was last seen.
enum WhatsNewSeenVersion {
    /// Stable: renaming it would re-show the panel to everyone.
    static let storageKey = "whatsNewLastSeenVersion"
    #if DEBUG
    /// `pillie://debug/whats-new?version=3.0` runs the app as that version.
    static let debugAppVersionKey = "whatsNewDebugAppVersion"
    #endif

    static func current(defaults: UserDefaults = .standard, bundle: Bundle = .main) -> AppVersion {
        #if DEBUG
        if let override = defaults.string(forKey: debugAppVersionKey).flatMap(AppVersion.init) {
            return override
        }
        #endif
        let marketing = bundle.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        return marketing.flatMap(AppVersion.init) ?? AppVersion("0")!
    }

    static func lastSeen(defaults: UserDefaults = .standard) -> AppVersion? {
        defaults.string(forKey: storageKey).flatMap(AppVersion.init)
    }

    static func markSeen(_ version: AppVersion, defaults: UserDefaults = .standard) {
        defaults.set(version.description, forKey: storageKey)
    }

    /// A fresh install starts caught up: it never sees the panel for the
    /// version it installed. Existing users keep no key and stay eligible.
    static func seedForFreshInstallIfNeeded(
        hasExistingAppState: Bool,
        current: AppVersion,
        defaults: UserDefaults = .standard
    ) {
        guard defaults.object(forKey: storageKey) == nil, !hasExistingAppState else { return }
        markSeen(current, defaults: defaults)
    }
}
