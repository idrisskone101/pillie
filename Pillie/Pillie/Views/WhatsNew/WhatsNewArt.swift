//
//  WhatsNewArt.swift
//  Pillie
//

import SwiftUI

/// A tile's picture at a given width. Where the tile is short, the shelves and
/// the blisters drop rows (`ViewThatFits`) so the words never lose space.
struct WhatsNewArt: View {
    let art: WhatsNewFeature.Art
    let width: CGFloat
    /// Tallest row count to try; fewer rows are tried after it.
    let maxRows: Int
    /// Side of the round arts (an icon badge, the missed dose blister).
    var badgeSide: CGFloat = 44

    var body: some View {
        switch art {
        case .gardenShelves:
            ViewThatFits(in: .vertical) {
                ForEach((1...max(1, maxRows)).reversed(), id: \.self) { rows in
                    WhatsNewGardenShelves(width: width, rows: rows)
                }
                Color.clear.frame(height: 0)
            }
        case .packBlisters:
            ViewThatFits(in: .vertical) {
                ForEach((1...max(1, maxRows)).reversed(), id: \.self) { rows in
                    WhatsNewBlisters(width: width, rows: rows)
                }
                Color.clear.frame(height: 0)
            }
        case .soundWave:
            ViewThatFits(in: .horizontal) {
                WhatsNewSoundWave(bars: 7)
                WhatsNewSoundWave(bars: 5)
                WhatsNewSoundWave(bars: 3)
                WhatsNewSoundWave(bars: 0)
            }
            .frame(width: width, alignment: .leading)
        case .icon(let glyph):
            WhatsNewIconBadge(glyph: glyph, side: badgeSide)
        case .missedDoseBlister:
            MissedDoseHero(hero: .pill, size: badgeSide)
                .accessibilityHidden(true)
        }
    }
}

/// Pack blisters in rows: taken, then today ringed in ink, then still to take.
struct WhatsNewBlisters: View {
    let width: CGFloat
    let rows: Int

    private static let side: CGFloat = 30
    private static let columnGap: CGFloat = 6
    private static let rowGap: CGFloat = 5

    private var columns: Int {
        let fit = Int((width + Self.columnGap) / (Self.side + Self.columnGap))
        return max(2, min(fit, width > 160 ? 7 : 3))
    }

    var body: some View {
        let total = rows * columns
        let today = total / 2
        VStack(alignment: .leading, spacing: Self.rowGap) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: Self.columnGap) {
                    ForEach(0..<columns, id: \.self) { column in
                        let index = row * columns + column
                        blister(index < today ? "PackTilePopped" : "PackTileActive", isToday: index == today)
                    }
                }
            }
        }
        .padding(2.75)
        .frame(width: width, alignment: .leading)
        .accessibilityHidden(true)
    }

    private func blister(_ asset: String, isToday: Bool) -> some View {
        // The pack art pads the blister with white; draw it larger and keep the middle.
        Image(asset)
            .resizable()
            .interpolation(.high)
            .frame(width: Self.side * 1.7, height: Self.side * 1.7)
            .frame(width: Self.side, height: Self.side)
            .clipShape(Circle())
            .background {
                if isToday {
                    Circle()
                        .stroke(PillieTheme.textPrimary, lineWidth: 2.5)
                        .padding(-2.75)
                }
            }
    }
}

/// A play button and a short wave: the first three bars played, the rest to come.
struct WhatsNewSoundWave: View {
    /// Fewer bars where a tag shares the tile's top edge.
    var bars = 7

    private static let heights: [CGFloat] = [16, 34, 46, 24, 38, 18, 10]

    var body: some View {
        HStack(spacing: 8) {
            Circle()
                .fill(PillieTheme.textPrimary)
                .frame(width: 36, height: 36)
                .overlay {
                    WhatsNewPlayTriangle()
                        .fill(.white)
                        .stroke(.white, style: StrokeStyle(lineWidth: 1, lineJoin: .round))
                        .frame(width: 10, height: 11)
                        .offset(x: 1)
                }
            if bars > 0 {
                HStack(spacing: 4) {
                    ForEach(0..<min(bars, Self.heights.count), id: \.self) { index in
                        Capsule()
                            .fill(PillieTheme.textPrimary.opacity(index < 3 ? 1 : 0.3))
                            .frame(width: 5, height: Self.heights[index])
                    }
                }
            }
        }
        .frame(height: 50)
        .accessibilityHidden(true)
    }
}

private struct WhatsNewPlayTriangle: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// An existing app glyph in a cream circle: the picture for a feature with no art of its own.
struct WhatsNewIconBadge: View {
    let glyph: PillieIcon.Glyph
    let side: CGFloat

    var body: some View {
        Circle()
            .fill(PillieTheme.bg)
            .frame(width: side, height: side)
            .overlay {
                PillieIcon(glyph, tone: .coral, size: 20)
                    .dynamicTypeSize(.large)
            }
            .accessibilityHidden(true)
    }
}
