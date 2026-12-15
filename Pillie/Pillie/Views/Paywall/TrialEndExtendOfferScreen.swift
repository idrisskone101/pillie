//
//  TrialEndExtendOfferScreen.swift
//  Pillie
//
//  The one-time extend offer (ENG-172), in place of the trial-end wall.
//

import SwiftUI

struct TrialEndExtendOfferScreen: View {
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    let card: TrialEndExtendOfferCard
    let isPresented: Bool
    let isPurchasing: Bool
    let onStart: () -> Void
    let onNotNow: () -> Void

    @State private var isRevealed = false
    @AccessibilityFocusState private var isTitleFocused: Bool

    private var isShown: Bool { isPresented && isRevealed }

    var body: some View {
        PaywallCoverPage {
            offer
        } footer: {
            footer
        }
        // It fades where it stands: the wall behind has the same pink top.
        .opacity(isShown ? 1 : 0)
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
        }
        .task(id: isPresented) {
            guard isPresented else { return }
            // VoiceOver drops focus on a title that is still transparent.
            try? await Task.sleep(
                for: accessibilityReduceMotion ? PaywallCoverMotion.reducedSettled : PaywallCoverMotion.settled
            )
            guard !Task.isCancelled else { return }
            isTitleFocused = true
        }
    }

    private var offer: some View {
        VStack(alignment: .leading, spacing: 22) {
            titleBlock

            PaywallDaysStamp(days: card.freeDays, stamp: card.stamp, alignment: .center)

            timeline
        }
    }

    // MARK: - Title

    private var titleBlock: some View {
        VStack(alignment: .leading, spacing: 8) {
            if let restoreNote = card.restoreNote {
                restoreChip(restoreNote)
            }

            Text(card.title)
                .font(.pillie(28, weight: .black))
                .pillieTracking(-0.56)
                .foregroundStyle(PillieTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityLabel(card.title.replacingOccurrences(of: "\n", with: " "))
                .accessibilityAddTraits(.isHeader)
                .accessibilityFocused($isTitleFocused)
                .accessibilityIdentifier("extendOfferTitle")

            Text(card.subtitle)
                .font(.pillie(14, weight: .medium))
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
        .background(.white, in: RoundedRectangle(cornerRadius: 18))
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("extendOfferRestoreNote")
    }

    // MARK: - Timeline

    private var timeline: some View {
        VStack(spacing: 8) {
            ForEach(Array(card.stops.enumerated()), id: \.offset) { index, stop in
                TimelineStopRow(stop: stop)
                    // Keyed on the entrance only, so Not now drops a full card.
                    .opacity(isRevealed || accessibilityReduceMotion ? 1 : 0)
                    .offset(y: isRevealed || accessibilityReduceMotion ? 0 : 8)
                    .animation(Self.rowEntrance(index), value: isRevealed)
            }
        }
    }

    /// Stops fade up top to bottom, so the price lands last.
    private static func rowEntrance(_ index: Int) -> Animation {
        .easeOut(duration: 0.24).delay(0.38 + 0.06 * Double(index))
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
                .padding(.horizontal, 16)
                .frame(maxWidth: .infinity)
                .frame(height: ClassicPaywallMetrics.ctaHeight)
                .background(PillieTheme.dark, in: Capsule())
            }
            .disabled(isPurchasing)
            .accessibilityIdentifier("extendOfferStartButton")

            Button(action: onNotNow) {
                Text(PillieLocalization.string("global.action.not_now", locale: locale))
                    .font(.pillie(15, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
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

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(stop.date)
                .font(.pillie(11, weight: .extraBold))
                .pillieTracking(0.66)
                .textCase(.uppercase)
                .foregroundStyle(PillieTheme.textMuted)

            headline
                .font(.pillie(15, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)

            Text(stop.caption)
                .font(.pillie(13, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.vertical, 12)
        .padding(.horizontal, 16)
        .background(tint, in: RoundedRectangle(cornerRadius: 20))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder
    private var headline: some View {
        if stop.kind == .charge {
            Text(stop.headline).accessibilityIdentifier("extendOfferPrice")
        } else {
            Text(stop.headline)
        }
    }

    private var tint: Color {
        switch stop.kind {
        case .today: PillieTheme.sage
        case .reminder, .lastDayToCancel: PillieTheme.lavender
        case .charge: PillieTheme.coralLight
        }
    }
}
