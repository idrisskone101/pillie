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

    /// "wait until you check in", agreeing with the total. Two keys rather
    /// than a plural, because the line does not show the number.
    static func waitLine(_ state: BlockerSelectionState, locale: Locale) -> String {
        PillieLocalization.string(
            state.selectedCount == 1 ? "settings.blocking.wait_line.one" : "settings.blocking.wait_line.other",
            locale: locale
        )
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

    @ViewBuilder
    private func tileView(_ tile: PausedAppTile) -> some View {
        ZStack {
            tileShape.fill(PillieTheme.hairline)
            switch tile {
            case .app(let token):
                // iOS draws the icon in a 32 pt box and fills about two thirds of it.
                Label(token).labelStyle(.iconOnly).scaleEffect(Self.tileSize / 32 * 1.5)
            case .category(let token):
                Label(token).labelStyle(.iconOnly).scaleEffect(Self.tileSize / 32 * 1.5)
            case .placeholder:
                EmptyView()
            }
        }
        .frame(width: Self.tileSize, height: Self.tileSize)
        .clipShape(tileShape)
    }
}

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

/// The App blocking card on the Settings root when apps are picked: the icon
/// row with a chevron, then the count and what happens to them.
struct PausedAppsSummaryRow: View {
    let state: BlockerSelectionState
    let tiles: [PausedAppTile]
    let isOn: Bool
    let action: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    PausedAppsIconRow(tiles: tiles, overflow: max(0, state.selectedCount - tiles.count))
                        .opacity(isOn ? 1 : 0.45)
                    Spacer(minLength: 8)
                    PillieIcon(.chevronRight, tone: .muted, size: 16)
                }
                VStack(alignment: .leading, spacing: 1) {
                    Text(PausedAppsWording.count(state, locale: locale))
                        .font(.pillie(16, weight: .bold))
                        .foregroundStyle(PillieTheme.textPrimary)
                    Text(isOn
                        ? PausedAppsWording.waitLine(state, locale: locale)
                        : PillieLocalization.string("global.status.off", locale: locale))
                        .font(.pillie(14))
                        .foregroundStyle(PillieTheme.textMuted)
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 20)
            .padding(.vertical, 16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
    }
}
