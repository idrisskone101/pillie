//
//  TrialEndExtendOfferSheet.swift
//  Pillie
//
//  The one-time extend offer (ENG-172), restyled for the redesign (ENG-325)
//  in the classic paywall's parts: the timeline sits in a plan tile, the
//  button and the quiet links are classic's. It rises in place of the plans
//  on either paywall design.
//

import SwiftUI

struct TrialEndExtendOfferSheet: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    let card: TrialEndExtendOfferCard
    let isPresented: Bool
    let isPurchasing: Bool
    let onStart: () -> Void
    let onNotNow: () -> Void

    @State private var isRevealed = false
    @State private var sheetHeight: CGFloat = 0
    @AccessibilityFocusState private var isTitleFocused: Bool

    private var isShown: Bool { isPresented && isRevealed }

    private var offset: CGFloat {
        guard !isShown, !accessibilityReduceMotion else { return 0 }
        return max(TrialEndExtendOfferStyle.offerRise, sheetHeight)
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            sheet
            ScrollView { sheet }
                .scrollIndicators(.hidden)
                .scrollBounceBehavior(.basedOnSize)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        .ignoresSafeArea(edges: .bottom)
        .offset(y: offset)
        .opacity(accessibilityReduceMotion && !isShown ? 0 : 1)
        .animation(
            PaywallCoverMotion.animation(arriving: isPresented, reduceMotion: accessibilityReduceMotion),
            value: isPresented
        )
        .allowsHitTesting(isShown)
        .accessibilityHidden(!isPresented)
        .sensoryFeedback(.impact(flexibility: .soft, intensity: 0.5), trigger: isRevealed) { _, revealed in
            revealed && !accessibilityReduceMotion
        }
        .onAppear {
            withAnimation(PaywallCoverMotion.animation(arriving: true, reduceMotion: accessibilityReduceMotion)) {
                isRevealed = true
            }
            isTitleFocused = true
        }
    }

    private var sheet: some View {
        VStack(alignment: .leading, spacing: 0) {
            titleBlock

            timeline
                .padding(.top, 20)

            footer
                .padding(.top, 24)
        }
        .padding(.horizontal, ClassicPaywallMetrics.horizontalInset)
        .padding(.top, 26)
        .padding(.bottom, 18)
        .frame(maxWidth: .infinity, alignment: .leading)
        // Content height only: the sheet covers as much of the wall as its
        // copy needs, never the whole screen.
        .fixedSize(horizontal: false, vertical: true)
        .background {
            TrialEndExtendOfferStyle.sheetShape
                .fill(PillieTheme.bg)
                .shadow(color: PillieTheme.textPrimary.opacity(0.10), radius: 15, y: -12)
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sheetHeight = $0 }
    }

    // MARK: - Title

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 10) {
            if let restoreNote = card.restoreNote {
                restoreChip(restoreNote)
            }

            Text(card.title)
                .font(.pillie(30, weight: .black))
                .pillieTracking(-0.9)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(card.title.replacingOccurrences(of: "\n", with: " "))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
                .accessibilityIdentifier("extendOfferTitle")

            Text(card.subtitle)
                .font(.pillie(15, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func restoreChip(_ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 6) {
            PillieIcon(.info, tone: .ink, size: 16)
                .pillieIconBaseline(13)

            Text(text)
                .font(.pillie(13, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 7)
        .padding(.leading, 10)
        .padding(.trailing, 14)
        .background(PillieTheme.coralLight, in: Capsule())
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("extendOfferRestoreNote")
    }

    // MARK: - Timeline

    /// The offer is one plan, so its three stops sit in the classic plan tile,
    /// drawn as the selected one.
    private var timeline: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(card.stops.enumerated()), id: \.offset) { index, stop in
                TimelineStopRow(stop: stop, isLast: index == card.stops.count - 1)
                    // Keyed on the entrance only, so Not now drops a full card.
                    .opacity(isRevealed || accessibilityReduceMotion ? 1 : 0)
                    .offset(y: isRevealed || accessibilityReduceMotion ? 0 : 8)
                    .animation(TrialEndExtendOfferStyle.row(index), value: isRevealed)
            }
        }
        .padding(ClassicPaywallMetrics.stackTilePadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            PillieTheme.cardWhite,
            in: RoundedRectangle(cornerRadius: ClassicPaywallMetrics.stackTileRadius)
        )
        .overlay {
            RoundedRectangle(cornerRadius: ClassicPaywallMetrics.stackTileRadius)
                .strokeBorder(PillieTheme.dark, lineWidth: 2)
        }
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 10) {
            Button(action: onStart) {
                Group {
                    if isPurchasing {
                        ProgressView()
                            .tint(.white)
                    } else {
                        Text(card.cta)
                            .font(.pillie(16, weight: .bold))
                            .lineLimit(1)
                            .minimumScaleFactor(0.6)
                    }
                }
                .foregroundStyle(.white)
                .frame(maxWidth: .infinity)
                .frame(height: ClassicPaywallMetrics.ctaHeight)
                .background(PillieTheme.dark, in: Capsule())
            }
            .disabled(isPurchasing)
            .accessibilityIdentifier("extendOfferStartButton")

            Button(action: onNotNow) {
                Text(PillieLocalization.string("global.action.not_now", locale: locale))
                    .font(.pillie(14, weight: .semibold))
                    .foregroundStyle(PillieTheme.textMuted)
                    .padding(.horizontal, 16)
                    .frame(minHeight: 36)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .disabled(isPurchasing)
            .accessibilityIdentifier("extendOfferNotNowButton")

            HStack(spacing: 20) {
                Link(destination: PaywallLegalLinks.terms) {
                    legalLabel("paywall.footer.terms")
                }
                .accessibilityIdentifier("extendOfferTermsLink")

                Link(destination: PaywallLegalLinks.privacy) {
                    legalLabel("paywall.footer.privacy")
                }
                .accessibilityIdentifier("extendOfferPrivacyLink")
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func legalLabel(_ key: String) -> some View {
        Text(PillieLocalization.string(key, table: "Commerce", locale: locale))
            .font(.pillie(12, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
            // A 44pt tap target without growing the row.
            .padding(.vertical, 14)
            .contentShape(Rectangle())
            .padding(.vertical, -14)
    }
}

private struct TimelineStopRow: View {
    let stop: TrialEndExtendOfferCard.Stop
    let isLast: Bool

    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            VStack(spacing: 4) {
                node
                if !isLast {
                    Capsule()
                        .fill(PillieTheme.hairlineStrong)
                        .frame(width: 2)
                        .frame(maxHeight: .infinity)
                }
            }
            .frame(width: 16)
            .padding(.top, 2)
            .padding(.bottom, isLast ? 0 : 4)

            VStack(alignment: .leading, spacing: 2) {
                Text(stop.date)
                    .font(.pillie(13, weight: .semibold))
                    .foregroundStyle(PillieTheme.textMuted)

                headline

                Text(stop.caption)
                    .font(.pillie(13, weight: .medium))
                    .foregroundStyle(PillieTheme.textMuted)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, isLast ? 0 : 14)
        }
        .fixedSize(horizontal: false, vertical: true)
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var headline: some View {
        if case .charge(let price) = stop.kind {
            Text(TrialEndExtendOfferStyle.chargeHeadline(stop.headline, price: price))
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .accessibilityIdentifier("extendOfferPrice")
        } else {
            Text(stop.headline)
                .font(.pillie(16, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    @ViewBuilder
    private var node: some View {
        switch stop.kind {
        case .today:
            Circle()
                .fill(PillieTheme.dark)
                .frame(width: 16, height: 16)
        case .reminder, .lastDayToCancel:
            ring(fill: PillieTheme.cardWhite)
        case .charge:
            ring(fill: PillieTheme.coral)
        }
    }

    private func ring(fill: Color) -> some View {
        Circle()
            .fill(fill)
            .overlay { Circle().strokeBorder(PillieTheme.dark, lineWidth: 2) }
            .frame(width: 16, height: 16)
    }
}

/// The offer sheet's own numbers. The plans leave and the sheet arrives on
/// `PaywallCoverMotion`; Reduce Motion keeps everything in place and fades.
enum TrialEndExtendOfferStyle {
    static let offerRise: CGFloat = 600

    static let sheetShape = UnevenRoundedRectangle(
        topLeadingRadius: 32,
        bottomLeadingRadius: 0,
        bottomTrailingRadius: 0,
        topTrailingRadius: 32,
        style: .continuous
    )

    static let priceFont = Font.pillie(36, weight: .black)
    static let periodFont = Font.pillie(18, weight: .bold)

    /// The price stays the loudest text on the card and the billing period
    /// sits beside it, smaller, on the same baseline. The price run is found
    /// in the formatted headline, so any locale word order works; a headline
    /// without it is set whole at the price size.
    static func chargeHeadline(_ headline: String, price: String) -> AttributedString {
        var text = AttributedString(headline)
        let priceRun = text.range(of: price) ?? text.startIndex..<text.endIndex
        text.font = periodFont
        text[priceRun].font = priceFont
        text[priceRun].tracking = -1.08
        return text
    }

    /// Timeline stops fade up top to bottom, so the price lands last.
    static func row(_ index: Int) -> Animation {
        .easeOut(duration: 0.24).delay(0.38 + 0.06 * Double(index))
    }
}
