//
//  BlockedAppsEditorTypes.swift
//  Pillie
//
//  Where the App blocking screen stands with Screen Time access, and what
//  it shows once access is settled.
//

import Foundation

/// The screen's Screen Time stage. Apple's alert converts far better when the
/// user knows why it is coming, so an install that was never asked reads a
/// lead-in first and triggers the alert itself.
enum BlockedAppsAccessStage: Equatable {
    /// Never asked: say what the access is for and let the user start the request.
    case leadIn
    /// The request is with iOS. The screen shows, inert, until it answers.
    case requesting
    /// iOS refused: the reason and Try again.
    case refused
    case granted

    /// The stage a freshly opened screen starts on. An install that was
    /// refused before asks again on open, as the editor always has.
    static func opening(for status: AppBlockingManager.AuthorizationStatus) -> BlockedAppsAccessStage {
        switch status {
        case .approved: .granted
        case .notDetermined: .leadIn
        case .denied: .requesting
        }
    }

    static func resolved(isAuthorized: Bool) -> BlockedAppsAccessStage {
        isAuthorized ? .granted : .refused
    }

    /// Only a refused install asks without a tap; the lead-in waits for its button.
    var requestsOnOpen: Bool { self == .requesting }
}

/// The five states on the board (A2 · App blocking sub-screen · all states).
/// While apps are paused right now the card is the same as On.
enum AppBlockingScreenContent: Equatable {
    case leadIn
    case refused
    /// Three empty tiles and Pick apps in the card. No switch, no Pick apps row.
    case nothingPicked
    /// The card, dark when on and white when off, with the Pick apps row under it.
    case picks(isOn: Bool)

    static func resolve(stage: BlockedAppsAccessStage, hasSelection: Bool, isEnabled: Bool) -> AppBlockingScreenContent {
        switch stage {
        case .leadIn: .leadIn
        case .refused: .refused
        case .requesting, .granted: hasSelection ? .picks(isOn: isEnabled) : .nothingPicked
        }
    }
}

/// What closing Apple's picker saves. There is no Done button, so the picker
/// closing is the save: it reconciles blocking and counts as setup only with
/// a real selection, as Done did.
struct BlockedAppsPickerClose: Equatable {
    /// `blockedAppsSaved` fires on every close.
    let hasSelection: Bool

    /// `editorBlockerConfigSaved` fires only with a real selection, so an
    /// empty close never counts as "blocker configured".
    var countsAsConfigured: Bool { hasSelection }

    /// nil unless the picker just went from shown to closed.
    static func detect(wasShown: Bool, isShown: Bool, hasSelection: Bool) -> BlockedAppsPickerClose? {
        guard wasShown, !isShown else { return nil }
        return BlockedAppsPickerClose(hasSelection: hasSelection)
    }
}

/// The words on the picks card. The verb agrees with the total of apps and
/// categories: "1 app waits for you", "4 apps and 2 categories wait for you".
enum AppBlockingCardWords {
    static func title(_ selection: BlockerSelectionState, isOn: Bool, locale: Locale) -> String {
        guard isOn else { return PillieLocalization.string("settings.blocked_apps.card.off_title", locale: locale) }
        return PillieLocalization.formatted(
            selection.selectedCount == 1 ? "settings.blocked_apps.card.on_title.one" : "settings.blocked_apps.card.on_title.other",
            locale: locale,
            arguments: PausedAppsWording.count(selection, locale: locale)
        )
    }

    static func detail(reminderTime: String, isOn: Bool, locale: Locale) -> String {
        PillieLocalization.formatted(
            isOn ? "settings.blocked_apps.card.on_body" : "settings.blocked_apps.card.off_body",
            locale: locale,
            arguments: reminderTime
        )
    }
}
