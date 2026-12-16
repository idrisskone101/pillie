//
//  PaywallReviewRow.swift
//  Pillie
//

import SwiftUI

/// App Store reviews as a row of cards that swipes sideways, the next card
/// showing at the edge of the screen.
struct PaywallReviewRow: View {
    let reviews: PaywallReviews

    private static let tints = [PillieTheme.lavender, PillieTheme.sage, PillieTheme.butter]
    private static let spacing: CGFloat = 8
    /// How far a card stops short of the plan rows' trailing edge.
    private static let peek: CGFloat = 36

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            header

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Self.spacing) {
                    ForEach(Array(reviews.quotes.enumerated()), id: \.element) { index, quote in
                        PaywallReviewCard(
                            quote: quote,
                            source: reviews.cardSource,
                            tint: Self.tints[index % Self.tints.count]
                        )
                        .containerRelativeFrame(.horizontal) { width, _ in width - Self.peek }
                        .accessibilityIdentifier("paywallReviewCard.\(index + 1)")
                    }
                }
                // Every card takes the height of the longest quote.
                .fixedSize(horizontal: false, vertical: true)
                .scrollTargetLayout()
            }
            .scrollTargetBehavior(.viewAligned)
            .contentMargins(.horizontal, ClassicPaywallMetrics.horizontalInset, for: .scrollContent)
            // The cards run to the edge of the screen.
            .padding(.horizontal, -ClassicPaywallMetrics.horizontalInset)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("paywallReviews")
    }

    private var header: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: 8) {
                stars
                title
            }
            VStack(alignment: .leading, spacing: 4) {
                stars
                title
            }
        }
    }

    private var stars: some View {
        HStack(spacing: 2) {
            ForEach(0..<5, id: \.self) { _ in
                PillieIcon(.starSolid, tone: .coralLine, size: 14)
            }
        }
        .accessibilityHidden(true)
    }

    private var title: some View {
        Text(reviews.header)
            .font(.pillie(12, weight: .medium))
            .foregroundStyle(PillieTheme.textMuted)
    }
}

private struct PaywallReviewCard: View {
    @Environment(\.locale) private var locale

    let quote: String
    /// Says the five stars to VoiceOver. On screen the row's header does.
    let source: String
    let tint: Color

    var body: some View {
        Text(quotedReview)
            .font(.pillie(15, weight: .semibold))
            .foregroundStyle(PillieTheme.dark)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(tint, in: RoundedRectangle(cornerRadius: 22))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(source), \(quotedReview)")
    }

    private var quotedReview: String {
        let open = locale.quotationBeginDelimiter ?? "\u{201C}"
        let close = locale.quotationEndDelimiter ?? "\u{201D}"
        // The word joiner keeps the closing mark off a line of its own.
        return open + quote + "\u{2060}" + close
    }
}
