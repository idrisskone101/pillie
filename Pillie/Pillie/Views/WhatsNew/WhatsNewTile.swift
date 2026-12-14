//
//  WhatsNewTile.swift
//  Pillie
//

import SwiftUI

/// One feature block. Its `role` is where the layout put it, and sets the
/// type sizes, the art's place and how much room the art may take.
struct WhatsNewTile: View {
    enum Role: Equatable {
        /// The bento's tall left tile: words on top, art pinned to the bottom.
        case primary
        /// A right-column tile. `alone` fills the column, so its art grows.
        case side(alone: Bool)
        /// Features four and five: an icon on top.
        case extra
        /// A fourth feature alone on the second row: art beside the words.
        case wide
        /// The only feature, full width. `fills` when nothing follows it.
        case single(fills: Bool)
        /// Accessibility text sizes: one column, words above art.
        case stacked
    }

    let feature: WhatsNewFeature
    let role: Role
    let width: CGFloat
    let isPlusLocked: Bool
    let onTap: () -> Void

    @Environment(\.locale) private var locale

    private var opens: Bool { feature.destination != nil }
    private var isTappable: Bool { opens || isPlusLocked }

    var body: some View {
        Group {
            if isTappable {
                Button(action: onTap) { card }
                    .buttonStyle(WhatsNewTilePressStyle())
            } else {
                card
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(isTappable ? .isButton : [])
        .accessibilityIdentifier("whatsNewTile.\(feature.id)")
    }

    private var card: some View {
        tile
            .frame(maxWidth: .infinity, maxHeight: fillsHeight ? .infinity : nil, alignment: .topLeading)
            .background(feature.tint.fill, in: RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
            .contentShape(RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
    }

    private var fillsHeight: Bool {
        switch role {
        case .primary, .side, .extra: true
        case .single(let fills): fills
        case .stacked, .wide: false
        }
    }

    @ViewBuilder
    private var tile: some View {
        switch role {
        case .primary:
            VStack(alignment: .leading, spacing: 0) {
                words(labelSize: 12, labelColor: feature.tint.accent, titleSize: 24, titleLeading: 27, titleWeight: .extraBold, gap: 3)
                    .padding(.horizontal, 4)
                    .padding(.trailing, accessoryRoom)
                    .layoutPriority(1)
                Spacer(minLength: 8)
                WhatsNewArt(art: feature.art, width: width - 28, maxRows: 3)
            }
            .padding(.top, 16)
            .padding([.horizontal, .bottom], 14)
            .overlay(alignment: .topTrailing) { accessory.padding(14) }
        case .side(let alone):
            VStack(alignment: .leading, spacing: 0) {
                WhatsNewArt(art: feature.art, width: width - 28 - accessoryRoom, maxRows: alone ? 5 : 2)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 6)
                words(labelSize: 11, labelColor: PillieTheme.textPrimary.opacity(0.7), titleSize: 18, titleLeading: 22, titleWeight: .bold, gap: 1)
                    .layoutPriority(1)
            }
            .padding(14)
            .overlay(alignment: .topTrailing) { accessory.padding(14) }
        case .extra:
            VStack(alignment: .leading, spacing: 0) {
                extraArt
                    .frame(maxWidth: .infinity, alignment: .leading)
                Spacer(minLength: 6)
                words(labelSize: 11, labelColor: PillieTheme.textPrimary.opacity(0.7), titleSize: 18, titleLeading: 22, titleWeight: .bold, gap: 1)
                    .layoutPriority(1)
            }
            .padding(14)
            .overlay(alignment: .topTrailing) { accessory.padding(14) }
        case .wide:
            HStack(alignment: .center, spacing: 14) {
                WhatsNewArt(art: feature.art, width: 64, maxRows: 1, badgeSide: 64)
                    .fixedSize()
                words(labelSize: 11, labelColor: PillieTheme.textPrimary.opacity(0.7), titleSize: 18, titleLeading: 22, titleWeight: .bold, gap: 1)
                    .padding(.trailing, accessoryRoom)
                    .layoutPriority(1)
            }
            .padding(14)
            .frame(minHeight: 96)
            .overlay(alignment: .topTrailing) { accessory.padding(14) }
        case .single(let fills):
            VStack(alignment: .leading, spacing: 0) {
                words(
                    labelSize: 12,
                    labelColor: feature.tint.accent,
                    titleSize: fills ? 30 : 26,
                    titleLeading: fills ? 34 : 30,
                    titleWeight: .extraBold,
                    gap: 6,
                    bodySize: fills ? 16 : 15,
                    bodyLeading: fills ? 23 : 21
                )
                .padding(.trailing, accessoryRoom)
                .layoutPriority(1)
                Spacer(minLength: 16)
                WhatsNewArt(art: feature.art, width: width - 36, maxRows: fills ? 3 : 2)
            }
            .padding(.top, 20)
            .padding([.horizontal, .bottom], 18)
            .overlay(alignment: .topTrailing) { accessory.padding(14) }
        case .stacked:
            VStack(alignment: .leading, spacing: 16) {
                words(labelSize: 12, labelColor: feature.tint.accent, titleSize: 24, titleLeading: 27, titleWeight: .extraBold, gap: 6, bodySize: 15, bodyLeading: 21)
                    .padding(.trailing, accessoryRoom)
                stackedArt
            }
            .padding(18)
            .overlay(alignment: .topTrailing) { accessory.padding(14) }
        }
    }

    @ViewBuilder
    private var extraArt: some View {
        if case .icon(let glyph) = feature.art {
            WhatsNewIconBadge(glyph: glyph, side: 40)
        } else {
            WhatsNewArt(art: feature.art, width: width - 28 - accessoryRoom, maxRows: 1)
        }
    }

    /// At accessibility sizes the art keeps its normal size, never the full width.
    @ViewBuilder
    private var stackedArt: some View {
        switch feature.art {
        case .gardenShelves: WhatsNewGardenShelves(width: min(width - 36, 260), rows: 2)
        case .packBlisters: WhatsNewBlisters(width: 102, rows: 2)
        case .soundWave, .icon, .missedDoseBlister: WhatsNewArt(art: feature.art, width: width - 36, maxRows: 1)
        }
    }

    private func words(
        labelSize: CGFloat,
        labelColor: Color,
        titleSize: CGFloat,
        titleLeading: CGFloat,
        titleWeight: PillieFontWeight,
        gap: CGFloat,
        bodySize: CGFloat? = nil,
        bodyLeading: CGFloat = 0
    ) -> some View {
        VStack(alignment: .leading, spacing: gap) {
            Text(string(feature.labelKey))
                .font(.pillie(labelSize, weight: .bold))
                .pillieTracking(labelSize * 0.08)
                .textCase(.uppercase)
                .foregroundStyle(labelColor)
                .fixedSize(horizontal: false, vertical: true)
            Text(string(feature.titleKey))
                .font(.pillie(titleSize, weight: titleWeight))
                .pillieTracking(-titleSize * 0.01)
                .paperLineHeight(titleLeading, fontSize: titleSize)
                .foregroundStyle(PillieTheme.textPrimary)
                // Four lines: a tile that opens somewhere gives its arrow the title's top-right
                // corner, and long titles (German) need the extra line there.
                .lineLimit(4)
                .minimumScaleFactor(0.88)
                .fixedSize(horizontal: false, vertical: true)
            if let bodySize, showsBody, let bodyKey = feature.bodyKey {
                Text(string(bodyKey))
                    .font(.pillie(bodySize, weight: .medium))
                    .paperLineHeight(bodyLeading, fontSize: bodySize)
                    .foregroundStyle(PillieTheme.textPrimary.opacity(0.8))
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The body line belongs to a tile that stands alone.
    private var showsBody: Bool {
        switch role {
        case .single: true
        case .stacked, .primary, .side, .extra, .wide: false
        }
    }

    @ViewBuilder
    private var accessory: some View {
        if isPlusLocked {
            Text(string("whats_new.plus_tag"))
                .font(.pillie(11, weight: .bold))
                .pillieTracking(0.88)
                .textCase(.uppercase)
                .foregroundStyle(.white)
                .padding(.horizontal, 10)
                .frame(height: 24)
                .background(PillieTheme.textPrimary, in: Capsule())
                .fixedSize()
        } else if opens {
            Circle()
                .fill(PillieTheme.bg)
                .frame(width: 28, height: 28)
                .overlay {
                    PillieIcon(.arrowRight, tone: .ink, size: 16)
                        .dynamicTypeSize(.large)
                }
        }
    }

    /// Room the art and words leave for the top-trailing arrow or Plus tag.
    private var accessoryRoom: CGFloat {
        if isPlusLocked { return 62 }
        return opens ? 34 : 0
    }

    private var accessibilityText: String {
        var parts = [string(feature.labelKey), string(feature.titleKey)]
        if showsBody, let bodyKey = feature.bodyKey { parts.append(string(bodyKey)) }
        if isPlusLocked { parts.append(string("whats_new.plus_tag")) }
        return parts.joined(separator: ", ")
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}

/// Home cards' press: the tile sinks a little and darkens a shade.
private struct WhatsNewTilePressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay {
                RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous)
                    .fill(PillieTheme.textPrimary.opacity(configuration.isPressed ? 0.06 : 0))
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: configuration.isPressed)
    }
}

extension WhatsNewFeature.Tint {
    var fill: Color {
        switch self {
        case .sage: PillieTheme.sage
        case .coral: PillieTheme.coral
        case .lavender: PillieTheme.lavender
        case .sand: Color(hex: "F3EBDD")
        case .coralSoft: PillieTheme.coralLight
        }
    }

    /// The label colour on a tile that leads (primary, single, stacked).
    var accent: Color {
        switch self {
        case .sage: PillieTheme.IconTone.sage.line
        case .coral: Color(hex: "C2605A")
        case .lavender: Color(hex: "6B5FA3")
        case .sand, .coralSoft: PillieTheme.textPrimary.opacity(0.7)
        }
    }
}
