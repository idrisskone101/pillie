//
//  WhatsNewPanel.swift
//  Pillie
//

import SwiftUI

/// A release's "What's New" panel. The layout comes from the release alone
/// (`WhatsNewLayout.make`); this view only draws it.
struct WhatsNewPanel: View {
    let release: WhatsNewRelease
    let closesWithDone: Bool
    /// Continue or Done passes nil; a tile that opens something passes where to.
    let onClose: (WhatsNewFeature.Destination?) -> Void

    @Environment(\.locale) private var locale
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.openURL) private var openURL
    @State private var appeared = false
    @State private var scrolls = false
    @State private var sheetHeight: CGFloat = 360
    @State private var showPaywall = false

    private var layout: WhatsNewLayout { .make(for: release) }
    private var hasPlus: Bool { SubscriptionManager.shared.hasPlusAccess }

    var body: some View {
        Group {
            if layout.isSheet {
                sheet
            } else {
                cover
            }
        }
        .background(PillieTheme.bg.ignoresSafeArea())
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("whatsNewPanel")
        .onAppear { appeared = true }
        .fullScreenCover(isPresented: $showPaywall) {
            HonestPaywallHost(entry: .plusUpsell, surface: .plusUpsell, onDismiss: { showPaywall = false })
        }
    }

    // MARK: - Cover

    private var cover: some View {
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let compact = proxy.size.height < 600
                let width = proxy.size.width - PillieTheme.screenHorizontalPadding * 2
                ViewThatFits(in: .vertical) {
                    page(width: width, compact: compact)
                        .frame(minHeight: proxy.size.height, alignment: .top)
                        .onAppear { scrolls = false }
                    ScrollView(.vertical, showsIndicators: false) {
                        page(width: width, compact: compact)
                    }
                    // Scrolled words stop at the status bar instead of sliding behind the clock.
                    .clipped()
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("whatsNewScrolls")
                    .onAppear { scrolls = true }
                }
            }
            footer
                .overlay(alignment: .top) {
                    if scrolls {
                        Rectangle().fill(PillieTheme.hairline).frame(height: 0.5)
                    }
                }
        }
        .ignoresSafeArea(.container, edges: .bottom)
    }

    private func page(width: CGFloat, compact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            intro(compact: compact)
                .padding(.top, 8)
                .modifier(FadeInUp(appeared: appeared, delay: 0))
            blocks(width: width, compact: compact)
                .padding(.top, 16)
        }
        .padding(.horizontal, PillieTheme.screenHorizontalPadding)
        // Four tiles and a note fit an iPhone 17 Pro without scrolling at this, not at 22.
        .padding(.bottom, 10)
    }

    @ViewBuilder
    private func blocks(width: CGFloat, compact: Bool) -> some View {
        if dynamicTypeSize.isAccessibilitySize {
            VStack(spacing: 10) {
                ForEach(Array(layout.features.enumerated()), id: \.element.id) { index, feature in
                    tile(feature, role: .stacked, width: width, order: index)
                }
                notesTile(order: layout.features.count)
            }
        } else {
            switch layout {
            case .single(let feature, let notes):
                VStack(spacing: 10) {
                    tile(feature, role: .single(fills: notes.isEmpty), width: width, order: 0)
                    notesTile(order: 1)
                }
            case .grid(let primary, let side, let extra, _):
                grid(primary: primary, side: side, extra: extra, width: width, compact: compact)
            case .notesOnly, .empty:
                notesTile(order: 0)
            }
        }
    }

    private func grid(
        primary: WhatsNewFeature,
        side: WhatsNewLayout.Side,
        extra: WhatsNewLayout.Extra,
        width: CGFloat,
        compact: Bool
    ) -> some View {
        // 206 of 350 on the board: the primary tile keeps that share of any width.
        let primaryWidth = (width * 206 / 350).rounded()
        let sideWidth = width - primaryWidth - 10
        let halfWidth = (width - 10) / 2
        return VStack(spacing: 10) {
            HStack(spacing: 10) {
                tile(primary, role: .primary, width: primaryWidth, order: 0)
                    .frame(width: primaryWidth)
                VStack(spacing: 10) {
                    switch side {
                    case .one(let only):
                        tile(only, role: .side(alone: true), width: sideWidth, order: 1)
                    case .two(let top, let bottom):
                        tile(top, role: .side(alone: false), width: sideWidth, order: 1)
                        tile(bottom, role: .side(alone: false), width: sideWidth, order: 2)
                    }
                }
            }
            // The board's 398 pt row on a 350 pt-wide page, kept in proportion.
            .frame(height: ((compact ? 300 : 398) * width / 350).rounded())
            switch extra {
            case .none:
                EmptyView()
            case .one(let only):
                tile(only, role: .wide, width: width, order: 3)
            case .two(let leading, let trailing):
                HStack(spacing: 10) {
                    tile(leading, role: .extra, width: halfWidth, order: 3)
                    tile(trailing, role: .extra, width: halfWidth, order: 4)
                }
                .frame(height: 150)
            }
            notesTile(order: layout.features.count)
        }
    }

    private func tile(_ feature: WhatsNewFeature, role: WhatsNewTile.Role, width: CGFloat, order: Int) -> some View {
        let plusLocked = feature.isPlusOnly && !hasPlus
        return WhatsNewTile(feature: feature, role: role, width: width, isPlusLocked: plusLocked) {
            InteractionFeedback.live.perform(.lowRiskTap)
            if plusLocked {
                showPaywall = true
            } else if let destination = feature.destination {
                onClose(destination)
            }
        }
        .modifier(FadeInUp(appeared: appeared, delay: stagger(order + 1)))
    }

    @ViewBuilder
    private func notesTile(order: Int) -> some View {
        if !layout.notes.isEmpty {
            WhatsNewNotesTile(notes: layout.notes.map(string))
                .modifier(FadeInUp(appeared: appeared, delay: stagger(order + 1)))
        }
    }

    /// With Reduce Motion the tiles fade in together.
    private func stagger(_ order: Int) -> Double {
        guard !reduceMotion else { return 0 }
        let steps = [0, PillieTheme.stagger1, PillieTheme.stagger2, PillieTheme.stagger3, PillieTheme.stagger4, PillieTheme.stagger5]
        return steps[min(order, steps.count - 1)]
    }

    // MARK: - Sheet

    /// Notes alone: a short sheet over Home, sized to its words.
    private var sheet: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 18) {
                intro(compact: false)
                    .modifier(FadeInUp(appeared: appeared, delay: 0))
                notesTile(order: 0)
                closeControls
            }
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 30)
            .padding(.bottom, 12)
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .presentationDetents([.height(sheetHeight)])
        .presentationDragIndicator(.visible)
        .presentationBackground(PillieTheme.bg)
    }

    // MARK: - Pieces

    private func intro(compact: Bool) -> some View {
        let size: CGFloat = compact ? 32 : 38
        return VStack(alignment: .leading, spacing: 6) {
            Text(string(release.eyebrowKey))
                .font(.pillie(12, weight: .bold))
                .pillieTracking(0.96)
                .textCase(.uppercase)
                .foregroundStyle(WhatsNewFeature.Tint.coral.accent)
            Text(string(release.headlineKey))
                .font(.pillie(size, weight: .extraBold))
                .pillieTracking(-size * 0.02)
                .paperLineHeight(compact ? 36 : 42, fontSize: size)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    /// Trimmed for the Rate Pillie link; the page's top paddings gave up 8 pt for the gap above it, so
    /// four tiles and a note still fit without scrolling.
    private var footer: some View {
        closeControls
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 6)
            .padding(.bottom, 12)
            .background(PillieTheme.bg)
    }

    /// Continue or Done, and the quiet Rate Pillie link under it, with room to breathe between.
    private var closeControls: some View {
        VStack(spacing: 8) {
            closeButton
            Button {
                ProductAnalyticsTelemetry.live.ratePillieTapped(source: .whatsNew)
                openURL(PillieAppStore.writeReviewURL)
            } label: {
                Text(string("global.action.rate_pillie"))
                    .font(.pillie(14, weight: .semibold))
                    .foregroundStyle(PillieTheme.textMuted)
                    .padding(.vertical, 4)
                    .padding(.horizontal, 20)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("whatsNewRatePillie")
        }
    }

    private var closeButton: some View {
        Button {
            InteractionFeedback.live.perform(.lowRiskTap)
            onClose(nil)
        } label: {
            Text(string(closesWithDone ? "global.action.done" : "global.action.continue"))
                .font(.pillie(17, weight: .semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: 58)
                .background(PillieTheme.dark, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(WhatsNewFooterPressStyle())
        .accessibilityIdentifier("whatsNewClose")
    }

    private func string(_ key: String) -> String {
        PillieLocalization.string(key, locale: locale)
    }
}

/// The dark tile of small lines under the pictures.
private struct WhatsNewNotesTile: View {
    let notes: [String]

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(PillieLocalization.string("whats_new.notes.heading", locale: locale))
                .font(.pillie(11, weight: .bold))
                .pillieTracking(0.88)
                .textCase(.uppercase)
                .foregroundStyle(PillieTheme.coral)
            ForEach(notes, id: \.self) { note in
                HStack(alignment: .top, spacing: 10) {
                    PillieIcon(.check, tone: .coralLine, size: 16)
                        .dynamicTypeSize(.large)
                        .frame(height: 20)
                    Text(note)
                        .font(.pillie(15, weight: .medium))
                        .paperLineHeight(20, fontSize: 15)
                        .foregroundStyle(.white)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.top, 16)
        .padding(.horizontal, 20)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(PillieTheme.dark, in: RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("whatsNewNotes")
    }
}

private struct WhatsNewFooterPressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
            .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
