//
//  PausedAppsRow.swift
//  Pillie
//

import FamilyControls
import ManagedSettings
import SwiftUI

/// The words for what blocking holds: "4 apps", "2 categories",
/// "4 apps and 2 categories" (ENG-254). Apps and categories are counted apart.
enum PausedAppsWording {
    static func count(_ state: BlockerSelectionState, locale: Locale) -> String {
        let apps = PillieLocalization.formatted("blocking.count.apps", locale: locale, arguments: Int64(state.applicationCount))
        let categories = PillieLocalization.formatted(
            "blocking.count.categories",
            locale: locale,
            arguments: Int64(state.categoryCount)
        )
        switch (state.applicationCount > 0, state.categoryCount > 0) {
        case (true, true):
            return PillieLocalization.formatted("blocking.count.apps_and_categories", locale: locale, arguments: apps, categories)
        case (false, true):
            return categories
        default:
            return apps
        }
    }
}

/// One tile in the row: a real app or category icon drawn by iOS from its
/// sealed token, or a grey tile where iOS draws nothing (the simulator).
enum PausedAppTile: Hashable {
    case app(ApplicationToken)
    case category(ActivityCategoryToken)
    case placeholder(Int)

    static let shown = 4

    /// The first four picks, apps before categories. `count` can exceed the
    /// tokens (the simulator's QA override), and grey tiles fill the gap.
    static func tiles(for selection: FamilyActivitySelection, count: Int) -> [PausedAppTile] {
        let real = selection.applicationTokens.map(PausedAppTile.app) + selection.categoryTokens.map(PausedAppTile.category)
        let tiles = Array(real.prefix(shown))
        let missing = min(shown, count) - tiles.count
        return tiles + (0..<max(0, missing)).map(PausedAppTile.placeholder)
    }
}

/// The row of picked apps: the first four overlapping by 10, then "+N". Each
/// tile is cut back 2 pt where the next one covers it, so no border is painted
/// and the row reads the same on white or on the dark card.
struct PausedAppsIconRow: View {
    let tiles: [PausedAppTile]
    let overflow: Int
    var overflowFill: Color = SettingsRowMetrics.control
    var overflowInk: Color = PillieTheme.textPrimary

    static let tileSize: CGFloat = 36
    static let overlap: CGFloat = 10
    static let gap: CGFloat = 2
    static let radius: CGFloat = 9

    var body: some View {
        HStack(spacing: -Self.overlap) {
            ForEach(Array(tiles.enumerated()), id: \.offset) { index, tile in
                tileView(tile)
                    .modifier(TileCutout(isCovered: index < tiles.count - 1 || overflow > 0))
            }
            if overflow > 0 {
                Text(verbatim: "+\(overflow)")
                    .font(.pillie(13, weight: .bold))
                    .foregroundStyle(overflowInk)
                    .frame(width: Self.tileSize, height: Self.tileSize)
                    .background(overflowFill, in: tileShape)
            }
        }
        .accessibilityHidden(true)
    }

    private var tileShape: RoundedRectangle {
        RoundedRectangle(cornerRadius: Self.radius, style: .continuous)
    }

    /// iOS draws a token's icon in a 32 pt label and will not draw it larger.
    /// An app's icon covers 20 to 22 pt of that label, so this scale lands it
    /// 2 to 4 pt past each tile edge and the tile's clip cuts the icon's own
    /// edge and corners. Nothing of the backing shows around it (F2).
    static let appIconScale = (tileSize + 4) / 20
    /// A category's icon fills the label with its own platter, so it keeps the scale it had.
    static let categoryIconScale = tileSize / 32 * 1.5

    @ViewBuilder
    private func tileView(_ tile: PausedAppTile) -> some View {
        ZStack {
            tileShape.fill(PillieTheme.hairline)
            Group {
                switch tile {
                case .app(let token):
                    Label(token).labelStyle(.iconOnly).scaleEffect(Self.appIconScale)
                case .category(let token):
                    Label(token).labelStyle(.iconOnly).scaleEffect(Self.categoryIconScale)
                case .placeholder(let index):
                    Self.standIn(index)
                }
            }
            // The label's size must not follow the text size, or the scale is wrong.
            .dynamicTypeSize(.large)
        }
        .frame(width: Self.tileSize, height: Self.tileSize)
        .clipShape(tileShape)
    }

    /// Grey where iOS draws nothing, or the QA stand-in through the app icon's scale.
    @ViewBuilder
    private static func standIn(_ index: Int) -> some View {
        #if DEBUG
        if let side = AppBlockingManager.shared.debugSampleIconSide {
            SampleTokenIcon(side: side, index: index).scaleEffect(appIconScale)
        }
        #endif
    }
}

#if DEBUG
/// What iOS hands back for an app token, redrawn for the simulator: a 32 pt
/// label with the icon `side` points wide in its middle. The white edge is the
/// icon's own border, so a shot shows whether the tile cuts into it.
private struct SampleTokenIcon: View {
    let side: CGFloat
    let index: Int

    private static let fills = [PillieTheme.coral, PillieTheme.textPrimary, Color(hex: "3B82F6"), Color(hex: "16A34A")]

    var body: some View {
        RoundedRectangle(cornerRadius: side * 0.225, style: .continuous)
            .fill(Self.fills[index % Self.fills.count])
            .strokeBorder(.white, lineWidth: 0.5)
            .frame(width: side, height: side)
            .frame(width: 32, height: 32)
    }
}
#endif

private struct TileCutout: ViewModifier {
    let isCovered: Bool

    func body(content: Content) -> some View {
        if isCovered {
            content
                .mask {
                    Rectangle()
                        .overlay(alignment: .leading) {
                            RoundedRectangle(
                                cornerRadius: PausedAppsIconRow.radius + PausedAppsIconRow.gap,
                                style: .continuous
                            )
                            .frame(
                                width: PausedAppsIconRow.tileSize + PausedAppsIconRow.gap * 2,
                                height: PausedAppsIconRow.tileSize + PausedAppsIconRow.gap * 2
                            )
                            .padding(.leading, PausedAppsIconRow.tileSize - PausedAppsIconRow.overlap - PausedAppsIconRow.gap)
                            .blendMode(.destinationOut)
                        }
                        .compositingGroup()
                }
        } else {
            content
        }
    }
}
