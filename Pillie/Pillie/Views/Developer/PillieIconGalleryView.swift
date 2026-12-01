#if DEBUG
import SwiftUI

/// `pillie://debug/icons`: the set as the Paper board "A2 · Icon test (draw-icons)" groups
/// it, every icon in every tone, and the right-to-left flip.
/// `pillie://debug/icons?tone=coral` shows one tone alone on a fixed 40 point grid, eight
/// to a row in `Glyph.allCases` order, for the pixel comparison in
/// `Pillie/scripts/pillie-icons/compare_sim.py`.
struct PillieIconGalleryView: View {
    struct Route: Identifiable {
        let tone: PillieIcon.Tone?
        var id: String { tone.map { "\($0)" } ?? "all" }

        init(tone: PillieIcon.Tone? = nil) {
            self.tone = tone
        }

        init(url: URL) {
            let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "tone" })?.value
            tone = PillieIcon.Tone.allCases.first { "\($0)" == value }
        }
    }

    let route: Route
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                if let tone = route.tone {
                    ToneGrid(tone: tone)
                } else {
                    ForEach(BoardGroup.all) { group in
                        BoardGroupCard(group: group)
                    }
                    RightToLeftCard()
                    ForEach(PillieIcon.Tone.allCases, id: \.self) { tone in
                        VStack(alignment: .leading, spacing: 8) {
                            Text(verbatim: "\(tone)")
                                .font(.pillie(14, weight: .semibold))
                                .foregroundStyle(PillieTheme.textMuted)
                            ToneGrid(tone: tone)
                        }
                    }
                }
            }
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 8)
            .padding(.bottom, PillieTheme.scrollBottomPaddingDefault)
        }
        .background(PillieTheme.bg.ignoresSafeArea())
        .navigationTitle(Text(verbatim: "Icons"))
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    dismiss()
                } label: {
                    Text(verbatim: "Done")
                        .font(.pillie(16, weight: .semibold))
                }
                .accessibilityIdentifier("icon-gallery-done")
            }
        }
    }
}

/// Every glyph in one tone. Cells are 40 points with the icon at 24 in the middle, on
/// the page colour, or on ink for the two tones drawn for dark surfaces.
private struct ToneGrid: View {
    let tone: PillieIcon.Tone
    private static let columns = Array(repeating: GridItem(.fixed(40), spacing: 0), count: 8)

    var body: some View {
        LazyVGrid(columns: Self.columns, spacing: 0) {
            ForEach(PillieIcon.Glyph.allCases, id: \.self) { glyph in
                PillieIcon(glyph, tone: tone)
                    .frame(width: 40, height: 40)
            }
        }
        .frame(width: 320, alignment: .leading)
        .background(Self.surface(for: tone))
        .foregroundStyle(PillieTheme.textMuted)
        .dynamicTypeSize(.large)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(tone) icons"))
        .accessibilityIdentifier("icon-grid-\(tone)")
    }

    static func surface(for tone: PillieIcon.Tone) -> Color {
        switch tone {
        case .white, .coralLine: PillieTheme.dark
        default: PillieTheme.bg
        }
    }
}

/// One card of the Paper board: the group at 28 and again at 16.
private struct BoardGroupCard: View {
    let group: BoardGroup

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            Text(verbatim: group.title)
                .font(.pillie(17, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
            IconRow(glyphs: group.glyphs, tone: group.tone, size: 28, spacing: 16)
            IconRow(glyphs: group.glyphs, tone: group.tone, size: 16, spacing: 12)
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: .rect(cornerRadius: PillieTheme.cardRadius))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("icon-group-\(group.id)")
    }
}

private struct IconRow: View {
    let glyphs: [PillieIcon.Glyph]
    let tone: PillieIcon.Tone
    let size: CGFloat
    let spacing: CGFloat

    var body: some View {
        FlowRow(spacing: spacing) {
            ForEach(glyphs, id: \.self) { glyph in
                PillieIcon(glyph, tone: tone, size: size)
            }
        }
    }
}

/// The arrows and chevrons that flip, left to right and then right to left.
private struct RightToLeftCard: View {
    private let glyphs = PillieIcon.Glyph.allCases.filter(\.mirrorsInRTL) + [.chevronDown, .arrowDown, .refresh]

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(verbatim: "Right to left")
                .font(.pillie(17, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
            ForEach([LayoutDirection.leftToRight, .rightToLeft], id: \.self) { direction in
                HStack(spacing: 16) {
                    ForEach(glyphs, id: \.self) { glyph in
                        PillieIcon(glyph, tone: .ink)
                    }
                }
                .environment(\.layoutDirection, direction)
                .dynamicTypeSize(.large)
            }
        }
        .padding(.vertical, 28)
        .padding(.horizontal, 20)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white, in: .rect(cornerRadius: PillieTheme.cardRadius))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("icon-group-rtl")
    }
}

/// Wraps its children onto as many lines as the width needs.
private struct FlowRow: Layout {
    let spacing: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: proposal.width ?? rows.map(\.width).max() ?? 0, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(for: subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: .unspecified)
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [(indices: [Int], width: CGFloat, height: CGFloat)] {
        var rows: [(indices: [Int], width: CGFloat, height: CGFloat)] = []
        var current: (indices: [Int], width: CGFloat, height: CGFloat) = ([], 0, 0)
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let next = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if next > width, !current.indices.isEmpty {
                rows.append(current)
                current = ([index], size.width, size.height)
            } else {
                current = (current.indices + [index], next, max(current.height, size.height))
            }
        }
        if !current.indices.isEmpty { rows.append(current) }
        return rows
    }
}

/// The groups and order of the Paper board, plus the onboarding icons and the kept drawings.
private struct BoardGroup: Identifiable {
    let id: String
    let title: String
    let glyphs: [PillieIcon.Glyph]
    var tone: PillieIcon.Tone = .coral

    static let all: [BoardGroup] = [
        BoardGroup(id: "app", title: "The app's own things", glyphs: [
            .house, .calendar, .sliders, .pill, .patch, .ring, .flame, .clock, .alarm, .bell, .bellOff,
            .lock, .lockOpen, .grid, .pause, .play, .phoneShake, .tapHand,
        ]),
        BoardGroup(id: "status", title: "States and moments", glyphs: [
            .checkCircle, .xCircle, .pauseCircle, .sealCheck, .shield, .shieldCheck, .shieldAlert, .shieldOff,
            .info, .sparkle, .star, .heart, .pencil, .chat, .globe, .bulb, .flag,
        ]),
        BoardGroup(id: "glyphs", title: "Small marks and arrows", glyphs: [
            .check, .x, .plus, .minus, .more, .chevronLeft, .chevronRight, .chevronDown,
            .arrowLeft, .arrowRight, .arrowDown, .undo, .swap, .refresh,
        ]),
        BoardGroup(id: "onboarding", title: "Onboarding", glyphs: [
            .hash, .sun, .moon, .music, .camera, .photo, .map, .note, .handset, .compass, .mail, .headphones,
        ]),
        BoardGroup(id: "kept", title: "Kept: the solid star in coral line", glyphs: [.starSolid], tone: .coralLine),
    ]
}
#endif
