//
//  PaywallReviewCard.swift
//  Pillie
//

import SwiftUI

/// One App Store review, in the same card as an unselected plan row.
struct PaywallReviewCard: View {
    @Environment(\.locale) private var locale

    let review: PaywallReview

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            // One line where it fits, so the card costs the buy button as little height as it can.
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 8) {
                    stars
                    source
                }
                VStack(alignment: .leading, spacing: 4) {
                    stars
                    source
                }
            }

            Text(quotedReview)
                .font(.pillie(15, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, ClassicPaywallMetrics.stackTilePadding)
        .padding(.vertical, 12)
        .background(PillieTheme.cardWhite, in: RoundedRectangle(cornerRadius: ClassicPaywallMetrics.stackTileRadius))
        .overlay {
            RoundedRectangle(cornerRadius: ClassicPaywallMetrics.stackTileRadius)
                .strokeBorder(PillieTheme.sage, lineWidth: 1)
        }
        .accessibilityElement(children: .ignore)
        // The source line names the five stars, so it stands in for them up front.
        .accessibilityLabel("\(review.source), \(quotedReview)")
        .accessibilityIdentifier("paywallReviewCard")
    }

    private var stars: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { _ in
                PillieIcon(.starSolid, tone: .coralLine, size: 14)
            }
        }
    }

    private var source: some View {
        Text(review.source)
            .font(.pillie(12, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
    }

    private var quotedReview: String {
        let open = locale.quotationBeginDelimiter ?? "\u{201C}"
        let close = locale.quotationEndDelimiter ?? "\u{201D}"
        // The word joiner keeps the closing mark off a line of its own.
        return open + review.quote + "\u{2060}" + close
    }
}
