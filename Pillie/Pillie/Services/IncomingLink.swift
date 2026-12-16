//
//  IncomingLink.swift
//  Pillie
//

import Foundation

/// A URL the system hands Pillie, read once where it arrives.
nonisolated enum IncomingLink: Equatable {
    /// A file opened in Pillie from Files, Messages, or a share sheet. With
    /// `LSSupportsOpeningDocumentsInPlace` off, it is Pillie's own copy.
    case soundFile(URL)
    /// `pillie://review/paywalls`: the paywalls under test, for App Review.
    case paywallReview
    #if DEBUG
    /// `pillie://debug/...`: QA shortcuts.
    case debug(URL)
    #endif
    case unknown

    init(_ url: URL) {
        if url.isFileURL {
            self = .soundFile(url)
            return
        }
        guard url.scheme?.lowercased() == "pillie" else {
            self = .unknown
            return
        }
        switch url.host?.lowercased() {
        case "review" where url.path == "/paywalls":
            self = .paywallReview
        #if DEBUG
        case "debug":
            self = .debug(url)
        #endif
        default:
            self = .unknown
        }
    }
}

/// What happens to a sound file someone opened in Pillie.
nonisolated enum IncomingSoundDecision: Equatable {
    /// Settings > Reminder sound, on Pick the best part.
    case open
    /// Custom sounds are Pillie+: the Reminder sound upsell.
    case upsell
    /// Onboarding is still running; the file is dropped.
    case ignore

    static func decide(isOnboarded: Bool, hasPlus: Bool) -> Self {
        guard isOnboarded else { return .ignore }
        return hasPlus ? .open : .upsell
    }
}
