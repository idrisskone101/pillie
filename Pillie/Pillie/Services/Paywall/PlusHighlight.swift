//
//  PlusHighlight.swift
//  Pillie
//

import SwiftUI

/// What Pillie Plus gives, as the colored rows on the paywall and the success
/// screen name it.
enum PlusHighlight: Equatable {
    case followUps
    case appBlocking
    case history
    case garden

    var tint: Color {
        switch self {
        case .followUps: PillieTheme.lavender
        case .appBlocking: PillieTheme.sage
        case .history: PillieTheme.coralLight
        case .garden: PillieTheme.butter
        }
    }

    var icon: PillieIcon.Glyph {
        switch self {
        case .followUps: .bell
        case .appBlocking: .lock
        case .history: .calendar
        case .garden: .pottedPlant
        }
    }
}

struct PlusHighlightRow: Equatable {
    let highlight: PlusHighlight
    let label: String
}

extension [PlusHighlightRow] {
    /// The garden comes last, only while its switch is on.
    func withGarden(_ label: String, isOn: Bool) -> Self {
        isOn ? self + [PlusHighlightRow(highlight: .garden, label: label)] : self
    }
}

/// What Pillie Plus adds, as the "Included in Plus" list reads it.
enum PilliePlusPerks {
    /// Reading order: App blocking, Follow-up reminders, Shake to check in, Reminder messages,
    /// Reminder sound, then the garden last, only while its switch is on (ENG-304).
    private static let base = [
        "paywall.feature.app_blocking",
        "paywall.feature.smart_reminders",
        "paywall.feature.shake",
        "paywall.feature.custom_messages",
        "paywall.feature.reminder_sound.compact",
    ]

    static func commerceKeys(gardenIsOn: Bool = GardenSwitch.isOn) -> [String] {
        gardenIsOn ? base + ["paywall.feature.garden.compact"] : base
    }
}
