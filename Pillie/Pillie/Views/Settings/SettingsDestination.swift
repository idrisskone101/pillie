//
//  SettingsDestination.swift
//  Pillie
//

/// Everything a Settings row opens. `SettingsView.destination(_:)` builds the
/// screen for each case, and `presentation` decides how it arrives.
enum SettingsDestination: Hashable, Identifiable {
    case method
    case reminderMessages
    case reminderSound
    case cycleDay
    case supplyReminder
    case appBlocking
    case language
    case upsell(PlusUpsell)
    #if DEBUG
    case developerMenu
    #endif

    enum PlusUpsell: Hashable {
        case reminderMessages
        case reminderSound
        case followUps
        case appBlocking
    }

    enum Presentation {
        /// A sheet over Settings.
        case sheet
        /// Pushed on the Settings navigation stack, with the clear glass back button.
        case push
    }

    var id: Self { self }

    var presentation: Presentation {
        switch self {
        case .language:
            return .push
        case .method, .reminderMessages, .reminderSound, .cycleDay, .supplyReminder, .appBlocking, .upsell:
            return .sheet
        #if DEBUG
        case .developerMenu:
            return .sheet
        #endif
        }
    }
}
