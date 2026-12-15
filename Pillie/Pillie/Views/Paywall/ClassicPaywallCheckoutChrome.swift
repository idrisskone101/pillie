//
//  ClassicPaywallCheckoutChrome.swift
//  Pillie
//
//  Ported from PaywallCheckoutChrome at 2c8062a, plus Terms and Privacy
//  under Restore (App Store guideline 3.1.2).
//

import SwiftUI

struct ClassicPaywallCheckoutChrome: View {
    @Environment(\.locale) private var locale

    let checkout: ClassicPaywallCheckout
    let isPurchasing: Bool
    var section: ClassicPaywallCheckoutSection = .stack
    var continueFree: ClassicPaywallContinueFreeAction? = nil
    let onSelect: (PaywallPurchaseIntent) -> Void
    let onPurchase: (PaywallPurchaseIntent) -> Void
    let onRestore: () -> Void

    var body: some View {
        switch section {
        case .stack:
            stackBlock
        case .footer:
            footerBlock
        }
    }

    private var stackBlock: some View {
        VStack(spacing: isTight ? 8 : 10) {
            ForEach(checkout.tiles, id: \.intent) { tile in
                stackTile(tile)
            }
        }
        .padding(.top, 16)
        .frame(maxWidth: .infinity)
    }

    /// A third plan takes its height from the rows, or the buy button leaves the screen.
    private var isTight: Bool { checkout.tiles.count > 2 }

    private var footerBlock: some View {
        VStack(spacing: 10) {
            purchaseButton

            if let continueFree {
                Button(action: continueFree.action) {
                    Text(continueFree.title)
                        .font(.pillie(14, weight: .semibold))
                        .foregroundStyle(PillieTheme.textMuted)
                        .multilineTextAlignment(.center)
                }
                .buttonStyle(.plain)
            }

            footerRow
        }
        .padding(.top, 20)
        .padding(.bottom, 28)
        .padding(.horizontal, ClassicPaywallMetrics.horizontalInset)
    }

    private func stackTile(_ tile: ClassicPaywallStackTile) -> some View {
        Button {
            onSelect(tile.intent)
        } label: {
            HStack(alignment: .center, spacing: 12) {
                radioCircle(selected: tile.isSelected)

                VStack(alignment: .leading, spacing: 2) {
                    Text(tile.title)
                        .font(.pillie(16, weight: .bold))
                        .foregroundStyle(PillieTheme.textPrimary)

                    primaryLine(tile.primaryLine)
                        .multilineTextAlignment(.leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                if let badge = tile.badge {
                    Text(badge)
                        .font(.pillie(11, weight: .extraBold))
                        .pillieTracking(0.44)
                        .textCase(.uppercase)
                        .foregroundStyle(PillieTheme.dark)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 4)
                        .background(PillieTheme.coral, in: Capsule())
                } else if let trailing = tile.trailingPrice {
                    Text(trailing)
                        .font(.pillie(16, weight: .extraBold))
                        .foregroundStyle(PillieTheme.textPrimary)
                }
            }
            .padding(.horizontal, ClassicPaywallMetrics.stackTilePadding)
            .padding(.vertical, isTight ? 12 : ClassicPaywallMetrics.stackTilePadding)
            .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: ClassicPaywallMetrics.stackTileRadius))
            .overlay {
                RoundedRectangle(cornerRadius: ClassicPaywallMetrics.stackTileRadius)
                    .strokeBorder(
                        tile.isSelected ? PillieTheme.dark : PillieTheme.sage,
                        lineWidth: tile.isSelected ? 2 : 1
                    )
            }
        }
        .buttonStyle(.plain)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(tile.accessibilityLabel)
        .accessibilityAddTraits(tile.isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityIdentifier("paywallTile.\(tile.intent.pilliePlusPlan.analyticsPlan.rawValue)")
    }

    private func primaryLine(_ line: ClassicPaywallStackTile.PrimaryLine) -> Text {
        switch line {
        case .note(let text):
            Text(text)
                .font(.pillie(13, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
        case .price(let text):
            Text(text)
                .font(.pillie(16, weight: .extraBold))
                .foregroundStyle(PillieTheme.textPrimary)
        }
    }

    private func radioCircle(selected: Bool) -> some View {
        ZStack {
            Circle()
                .stroke(selected ? PillieTheme.dark : Color(hex: "C4C0BA"), lineWidth: selected ? 0 : 2)
                .frame(width: 22, height: 22)

            if selected {
                Circle()
                    .fill(PillieTheme.dark)
                    .frame(width: 22, height: 22)
                    .overlay {
                        PillieIcon(.check, tone: .white, size: 16)
                    }
            }
        }
        .accessibilityHidden(true)
    }

    private var purchaseButton: some View {
        Button {
            onPurchase(checkout.selectedIntent)
        } label: {
            Group {
                if isPurchasing {
                    ProgressView()
                        .tint(.white)
                } else {
                    Text(checkout.primaryCTA)
                        .font(.pillie(16, weight: .bold))
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }
            }
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: ClassicPaywallMetrics.ctaHeight)
            .background(checkout.isPurchaseEnabled ? PillieTheme.dark : PillieTheme.textMuted)
            .clipShape(Capsule())
        }
        .disabled(!checkout.isPurchaseEnabled || isPurchasing)
        .accessibilityIdentifier("paywallPurchaseButton")
    }

    private var footerRow: some View {
        VStack(spacing: 2) {
            Text(checkout.footer.reassurance)
                .font(.pillie(12, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
                .multilineTextAlignment(.center)
                // Restore's touch slop reaches into this line; claiming the
                // tap keeps "Cancel anytime" from starting a restore.
                .contentShape(Rectangle())
                .onTapGesture {}
                .accessibilityRespondsToUserInteraction(false)
                .accessibilityIdentifier("paywallReassurance")

            Button(action: onRestore) {
                Text(checkout.footer.restoreActionLabel)
                    .font(.pillie(13, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .underline()
                    .padding(.horizontal, 16)
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("paywallRestoreButton")

            HStack(spacing: 20) {
                Link(destination: PaywallLegalLinks.terms) {
                    legalLabel("paywall.footer.terms")
                }
                .accessibilityIdentifier("paywallTermsLink")

                Link(destination: PaywallLegalLinks.privacy) {
                    legalLabel("paywall.footer.privacy")
                }
                .accessibilityIdentifier("paywallPrivacyLink")
            }
        }
        .frame(maxWidth: .infinity, alignment: .center)
    }

    private func legalLabel(_ key: String) -> some View {
        Text(PillieLocalization.string(key, table: "Commerce", locale: locale))
            .font(.pillie(12, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
            .frame(minHeight: 44)
            .contentShape(Rectangle())
    }
}

enum ClassicPaywallCheckoutSection {
    case stack
    case footer
}

enum ClassicPaywallMetrics {
    static let horizontalInset: CGFloat = 24
    static let ctaHeight: CGFloat = 56
    static let closeSize: CGFloat = 32
    static let titleTopInset: CGFloat = 8
    static let stackTileRadius: CGFloat = 24
    static let stackTilePadding: CGFloat = 16
}

struct ClassicPaywallContinueFreeAction {
    let title: String
    let action: () -> Void
}
