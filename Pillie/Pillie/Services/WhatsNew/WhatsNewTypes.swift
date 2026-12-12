//
//  WhatsNewTypes.swift
//  Pillie
//

import Foundation

/// One release's "What's New" panel. The panel picks its layout from the
/// counts alone (`WhatsNewLayout`), so an entry carries no layout of its own.
struct WhatsNewRelease: Equatable, Identifiable {
    let version: AppVersion
    let eyebrowKey: String
    let headlineKey: String
    let features: [WhatsNewFeature]
    let notes: [String]

    var id: AppVersion { version }
}

struct WhatsNewFeature: Equatable, Identifiable {
    enum Art: Equatable {
        case gardenShelves
        case packBlisters
        case soundWave
        case icon(PillieIcon.Glyph)
        /// The pack card's own blister on a white disc (`MissedDoseHero`'s pill case).
        case missedDoseBlister
    }

    enum Tint: Equatable {
        case sage
        case coral
        case lavender
        case sand
        case coralSoft
    }

    /// Places the app can already open. A feature without one is a static tile.
    enum Destination: Equatable {
        case history
        case settings
        case garden
        /// Settings, with the reminder sound sheet already open.
        case reminderSound
        /// Settings, with the missed dose page already open.
        case missedDose
    }

    let id: String
    let labelKey: String
    let titleKey: String
    /// Drawn only when the feature is the panel's only tile.
    var bodyKey: String?
    let art: Art
    let tint: Tint
    var destination: Destination?
    var isPlusOnly = false
}

/// A marketing version (`2.2.3`) compared number by number. Trailing zeros
/// are dropped, so `3`, `3.0` and `3.0.0` are the same version.
nonisolated struct AppVersion: Comparable, Hashable, CustomStringConvertible {
    let components: [Int]

    init?(_ string: String) {
        let parts = string.split(separator: ".", omittingEmptySubsequences: false)
        let numbers = parts.compactMap { Int($0) }
        guard !parts.isEmpty, numbers.count == parts.count, numbers.allSatisfy({ $0 >= 0 }) else {
            return nil
        }
        var trimmed = numbers
        while trimmed.count > 1, trimmed.last == 0 { trimmed.removeLast() }
        components = trimmed
    }

    var description: String {
        (components.count == 1 ? components + [0] : components).map(String.init).joined(separator: ".")
    }

    static func < (lhs: AppVersion, rhs: AppVersion) -> Bool {
        for index in 0..<max(lhs.components.count, rhs.components.count) {
            let left = index < lhs.components.count ? lhs.components[index] : 0
            let right = index < rhs.components.count ? rhs.components[index] : 0
            if left != right { return left < right }
        }
        return false
    }
}
