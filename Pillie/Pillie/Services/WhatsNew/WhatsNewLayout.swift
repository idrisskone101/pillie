//
//  WhatsNewLayout.swift
//  Pillie
//

import Foundation

/// The panel's shape, derived from a release's counts by `make(for:)` alone.
/// Each case holds exactly the tiles it draws, so a grid without a primary
/// tile, or a side column with three tiles, cannot be written down.
enum WhatsNewLayout: Equatable {
    /// Nothing to picture: a short sheet with the notes tile.
    case notesOnly(notes: [String])
    /// One feature, full width. Without notes it fills the page down to the button.
    case single(WhatsNewFeature, notes: [String])
    /// The bento: a tall primary tile, a right column, an optional second row.
    case grid(primary: WhatsNewFeature, side: Side, extra: Extra, notes: [String])
    /// No features and no notes. The panel never opens.
    case empty

    enum Side: Equatable {
        /// Fills the whole right column; its art grows.
        case one(WhatsNewFeature)
        case two(WhatsNewFeature, WhatsNewFeature)
    }

    enum Extra: Equatable {
        case none
        /// Spans the second row.
        case one(WhatsNewFeature)
        case two(WhatsNewFeature, WhatsNewFeature)
    }

    /// The most tiles a panel draws. A catalog entry past it loses the rest.
    static let featureCap = 5

    static func make(for release: WhatsNewRelease) -> WhatsNewLayout {
        let features = Array(release.features.prefix(featureCap))
        let notes = release.notes
        switch features.count {
        case 0:
            return notes.isEmpty ? .empty : .notesOnly(notes: notes)
        case 1:
            return .single(features[0], notes: notes)
        case 2:
            return .grid(primary: features[0], side: .one(features[1]), extra: .none, notes: notes)
        case 3:
            return .grid(primary: features[0], side: .two(features[1], features[2]), extra: .none, notes: notes)
        case 4:
            return .grid(primary: features[0], side: .two(features[1], features[2]), extra: .one(features[3]), notes: notes)
        default:
            return .grid(
                primary: features[0],
                side: .two(features[1], features[2]),
                extra: .two(features[3], features[4]),
                notes: notes
            )
        }
    }

    /// Every tile in reading order: primary, side, extra.
    var features: [WhatsNewFeature] {
        switch self {
        case .notesOnly, .empty:
            return []
        case .single(let feature, _):
            return [feature]
        case .grid(let primary, let side, let extra, _):
            let sideTiles: [WhatsNewFeature] = switch side {
            case .one(let tile): [tile]
            case .two(let top, let bottom): [top, bottom]
            }
            let extraTiles: [WhatsNewFeature] = switch extra {
            case .none: []
            case .one(let tile): [tile]
            case .two(let leading, let trailing): [leading, trailing]
            }
            return [primary] + sideTiles + extraTiles
        }
    }

    var notes: [String] {
        switch self {
        case .notesOnly(let notes), .single(_, let notes), .grid(_, _, _, let notes):
            return notes
        case .empty:
            return []
        }
    }

    /// Notes alone ride a short sheet; anything with a picture takes the screen.
    var isSheet: Bool {
        if case .notesOnly = self { return true }
        return false
    }
}
