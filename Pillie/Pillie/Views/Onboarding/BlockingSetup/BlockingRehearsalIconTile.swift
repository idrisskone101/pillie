//
//  BlockingRehearsalIconTile.swift
//  Pillie
//

import SwiftUI

/// Fills whatever frame it is given, so the same tile draws a Home Screen icon
/// and the app "opening" across the whole phone card.
struct BlockingRehearsalIconTile: View {
    let icon: BlockingRehearsalIcon

    var body: some View {
        GeometryReader { proxy in
            PillieIcon(glyph, size: Self.iconSize(tileSide: min(proxy.size.width, proxy.size.height)))
                .foregroundStyle(line)
                .dynamicTypeSize(.large)
                .frame(width: proxy.size.width, height: proxy.size.height)
                .background(tile)
        }
    }

    /// The set is drawn for 16, 20, 24 and 28. The tile also stands in for the app
    /// opening across the whole phone card, where the old symbol grew with it.
    static func iconSize(tileSide: CGFloat) -> CGFloat {
        let target = tileSide * 0.44
        guard target > 28 else {
            return [16, 20, 24, 28].min { abs($0 - target) < abs($1 - target) } ?? 24
        }
        return target
    }

    private var glyph: PillieIcon.Glyph {
        switch icon {
        case .symbol(let glyph), .plain(let glyph): glyph
        }
    }

    /// Dark tiles take the coral line, white tiles the grey line (ENG-252 rule 3).
    private var line: Color {
        switch icon {
        case .symbol: PillieTheme.coral
        case .plain: PillieTheme.textMuted
        }
    }

    private var tile: Color {
        switch icon {
        case .symbol: PillieTheme.dark
        case .plain: .white.opacity(0.9)
        }
    }
}
