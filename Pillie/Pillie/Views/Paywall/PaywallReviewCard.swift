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
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 2) {
                ForEach(0..<5, id: \.self) { _ in
                    PillieIcon(.starSolid, tone: .coralLine, size: 14)
                }
            }

            Text(quotedReview)
                .font(.pillie(15, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)

            Text(review.source)
                .font(.pillie(12, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(ClassicPaywallMetrics.stackTilePadding)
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

    private var quotedReview: String {
        let open = locale.quotationBeginDelimiter ?? "\u{201C}"
        let close = locale.quotationEndDelimiter ?? "\u{201D}"
        // The word joiner keeps the closing mark off a line of its own.
        return open + review.quote + "\u{2060}" + close
    }
}
