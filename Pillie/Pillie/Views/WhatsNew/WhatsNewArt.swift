//
//  WhatsNewArt.swift
//  Pillie
//

import SwiftUI

/// A tile's picture at a given width. Where the tile is short, the tray and
/// the blisters drop rows (`ViewThatFits`) so the words never lose space.
struct WhatsNewArt: View {
    let art: WhatsNewFeature.Art
    let width: CGFloat
    /// Tallest row count to try; fewer rows are tried after it.
    let maxRows: Int

    var body: some View {
        switch art {
        case .gardenTray:
            ViewThatFits(in: .vertical) {
                ForEach((1...max(1, maxRows)).reversed(), id: \.self) { rows in
                    WhatsNewGardenTray(width: width, rows: rows)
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
            WhatsNewIconBadge(glyph: glyph, side: 44)
        }
    }
}

/// A wooden seed tray of square bloom plots, two or four across, ending on an
/// empty "+" plot. The blooms are sample art (`WhatsNew/WhatsNewGardenSample*`).
struct WhatsNewGardenTray: View {
    let width: CGFloat
    let rows: Int

    private static let gap: CGFloat = 3
    private static let inset: CGFloat = 8
    private static let blooms = (1...8).map { "WhatsNewGardenSample\($0)" }

    private var columns: Int { width > 260 ? 4 : 2 }

    private var plot: CGSize {
        let side = ((width - Self.inset * 2 - Self.gap * CGFloat(columns - 1)) / CGFloat(columns)).rounded(.down)
        return CGSize(width: side, height: (side * 1.08).rounded(.down))
    }

    var body: some View {
        VStack(spacing: Self.gap) {
            ForEach(0..<rows, id: \.self) { row in
                HStack(spacing: Self.gap) {
                    ForEach(0..<columns, id: \.self) { column in
                        let index = row * columns + column
                        if index == rows * columns - 1 {
                            emptyPlot
                        } else {
                            bloom(Self.blooms[index % Self.blooms.count])
                        }
                    }
                }
            }
        }
        .padding(Self.inset)
        .frame(width: width)
        .background {
            RoundedRectangle(cornerRadius: 18, style: .continuous)
                .fill(LinearGradient(
                    stops: [
                        .init(color: Color(hex: "F1E3CC"), location: 0),
                        .init(color: Color(hex: "E6D0AE"), location: 0.55),
                        .init(color: Color(hex: "D9BD95"), location: 1),
                    ],
                    startPoint: UnitPoint(x: 0.33, y: 0),
                    endPoint: UnitPoint(x: 0.67, y: 1)
                ))
                .shadow(color: PillieTheme.textPrimary.opacity(0.1), radius: 9, y: 8)
        }
        .accessibilityHidden(true)
    }

    private func bloom(_ name: String) -> some View {
        Image(name)
            .resizable()
            .scaledToFill()
            .frame(width: plot.width, height: plot.height)
            .clipShape(RoundedRectangle(cornerRadius: 5, style: .continuous))
            // The sample's white ground drops out on the wood.
            .blendMode(.multiply)
            .overlay(plotShade(opacity: 0.35))
    }

    private var emptyPlot: some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(Color(hex: "D2B48A").opacity(0.4))
            .frame(width: plot.width, height: plot.height)
            .overlay(plotShade(opacity: 0.25))
            .overlay {
                Circle()
                    .fill(PillieTheme.bg)
                    .frame(width: 30, height: 30)
                    .shadow(color: PillieTheme.textPrimary.opacity(0.15), radius: 3, y: 2)
                    .overlay { WhatsNewPlusMark().stroke(PillieTheme.textPrimary, style: StrokeStyle(lineWidth: 1.5, lineCap: .round)).frame(width: 8, height: 8) }
            }
    }

    /// The sunken edge of a plot: an inner shadow multiplied onto the soil.
    private func plotShade(opacity: Double) -> some View {
        RoundedRectangle(cornerRadius: 5, style: .continuous)
            .fill(Color.white.shadow(.inner(color: Color(hex: "3C230F").opacity(opacity), radius: 2.5, y: 2)))
            .blendMode(.multiply)
            .allowsHitTesting(false)
    }
}

private struct WhatsNewPlusMark: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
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
