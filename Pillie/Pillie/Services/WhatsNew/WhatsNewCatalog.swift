//
//  WhatsNewCatalog.swift
//  Pillie
//

import Foundation

/// Every release that has a panel. Add one entry per release that should
/// announce itself; a release without an entry shows nothing.
enum WhatsNewCatalog {
    static let releases: [WhatsNewRelease] = [
        WhatsNewRelease(
            version: AppVersion("3.0")!,
            eyebrowKey: "whats_new.v3.eyebrow",
            headlineKey: "whats_new.v3.headline",
            features: [
                WhatsNewFeature(
                    id: "garden",
                    labelKey: "whats_new.v3.garden.label",
                    titleKey: "whats_new.v3.garden.title",
                    bodyKey: "whats_new.v3.garden.body",
                    art: .gardenShelves,
                    tint: .sage,
                    destination: .garden
                ),
                WhatsNewFeature(
                    id: "new-look",
                    labelKey: "whats_new.v3.look.label",
                    titleKey: "whats_new.v3.look.title",
                    art: .packBlisters,
                    tint: .coral
                ),
                WhatsNewFeature(
                    id: "sounds",
                    labelKey: "whats_new.v3.sounds.label",
                    titleKey: "whats_new.v3.sounds.title",
                    art: .soundWave,
                    tint: .lavender,
                    destination: .reminderSound,
                    isPlusOnly: true
                ),
                WhatsNewFeature(
                    id: "missed-dose",
                    labelKey: "whats_new.v3.missed_dose.label",
                    titleKey: "whats_new.v3.missed_dose.title",
                    art: .missedDoseBlister,
                    tint: .sand,
                    destination: .missedDose
                ),
            ],
            notes: [
                "whats_new.v3.note.improvements",
            ]
        ),
    ]

    /// The newest entry at or below `version`: what Settings reopens.
    static func latest(atOrBelow version: AppVersion, in releases: [WhatsNewRelease] = releases) -> WhatsNewRelease? {
        releases.filter { $0.version <= version }.max { $0.version < $1.version }
    }
}
