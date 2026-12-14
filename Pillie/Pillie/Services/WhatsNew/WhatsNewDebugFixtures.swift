//
//  WhatsNewDebugFixtures.swift
//  Pillie
//

#if DEBUG
import Foundation

/// Releases for `pillie://debug/whats-new?release=<name>`: one per panel
/// layout. They reuse the real keys where the copy exists; the other strings
/// are plain English, which `PillieLocalization` returns as-is for a missing key.
enum WhatsNewDebugFixtures {
    static func release(named name: String) -> WhatsNewRelease? {
        switch name {
        case "launch", "3.0":
            return WhatsNewCatalog.releases.first { $0.version == AppVersion("3.0") }
        case "two":
            return make("90.2", features: [garden, look], notes: launchNotes)
        case "single-notes":
            return WhatsNewRelease(
                version: AppVersion("90.3")!,
                eyebrowKey: "New in 3.1",
                headlineKey: "A bigger garden",
                features: [
                    WhatsNewFeature(
                        id: "garden",
                        labelKey: "whats_new.v3.garden.label",
                        titleKey: "Two more plots to plant",
                        bodyKey: "Your tray grew. Fill the new plots with anything you have unlocked.",
                        art: .gardenShelves,
                        tint: .sage
                    ),
                ],
                notes: launchNotes
            )
        case "single":
            return WhatsNewRelease(
                version: AppVersion("90.4")!,
                eyebrowKey: "New in 3.2",
                headlineKey: "Sounds, your way",
                features: [
                    WhatsNewFeature(
                        id: "sounds",
                        labelKey: "whats_new.v3.sounds.label",
                        titleKey: "Use a sound of your own",
                        bodyKey: "Add any sound from your phone and Pillie plays it at reminder time.",
                        art: .soundWave,
                        tint: .lavender
                    ),
                ],
                notes: []
            )
        case "notes":
            return WhatsNewRelease(
                version: AppVersion("90.5")!,
                eyebrowKey: "New in 3.0.1",
                headlineKey: "A little tidier",
                features: [],
                notes: launchNotes
            )
        case "five":
            return make("90.6", features: [garden, look, sounds, history, followUps], notes: launchNotes)
        case "six":
            return make("90.7", features: [garden, look, sounds, history, followUps, look], notes: [])
        case "plus":
            var opensHistory = look
            opensHistory.destination = .history
            var plusSounds = sounds
            plusSounds.isPlusOnly = true
            return make("90.8", features: [garden, opensHistory, plusSounds], notes: launchNotes)
        default:
            return nil
        }
    }

    private static var launch: WhatsNewRelease { WhatsNewCatalog.releases[0] }
    private static var garden: WhatsNewFeature { launch.features[0] }
    private static var look: WhatsNewFeature { launch.features[1] }
    private static var sounds: WhatsNewFeature { launch.features[2] }
    private static var launchNotes: [String] { launch.notes }

    private static let history = WhatsNewFeature(
        id: "history",
        labelKey: "history.navigation.title",
        titleKey: "See the days ahead",
        art: .icon(.calendar),
        tint: .sand,
        destination: .history
    )

    private static let followUps = WhatsNewFeature(
        id: "follow-ups",
        labelKey: "Follow-ups",
        titleKey: "Switch them off",
        art: .icon(.bell),
        tint: .coralSoft,
        destination: .settings
    )

    private static func make(_ version: String, features: [WhatsNewFeature], notes: [String]) -> WhatsNewRelease {
        WhatsNewRelease(
            version: AppVersion(version)!,
            eyebrowKey: launch.eyebrowKey,
            headlineKey: launch.headlineKey,
            features: features,
            notes: notes
        )
    }
}

extension Notification.Name {
    /// Object: the `WhatsNewPresentation` to put up now.
    static let pillieDebugPresentWhatsNew = Notification.Name("pillieDebugPresentWhatsNew")
}
#endif
