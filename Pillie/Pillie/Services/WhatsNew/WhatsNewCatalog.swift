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
                    tint: .lavender
                ),
            ],
            notes: [
                "whats_new.v3.note.history",
                "whats_new.v3.note.follow_ups",
                "whats_new.v3.note.fixes",
            ]
        ),
    ]

    /// The newest entry at or below `version`: what Settings reopens.
    static func latest(atOrBelow version: AppVersion, in releases: [WhatsNewRelease] = releases) -> WhatsNewRelease? {
        releases.filter { $0.version <= version }.max { $0.version < $1.version }
    }
}
