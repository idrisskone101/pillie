//
//  ReviewPromptCard.swift
//  Pillie
//
//  The Home Review Prompt's Sentiment Gate strip (PRD #132 / ADR 0005, ENG-264).
//  It appears in Home's slot only when `ReviewPromptEligibility.evaluate` returns
//  `.show`: an unbroken Streak past a method-aware threshold, never answered
//  before, not in cooldown or capped, and no higher strip in the slot. It asks
//  sentiment ("Enjoying Pillie?"); the positive choice routes to Apple's Native
//  Review Request, the negative choice opens the Feedback Escape Hatch, and the
//  X soft-dismisses for a long cooldown. Copy and gating live in
//  `ReviewPromptCardContent` (value-type tested).
//

import SwiftUI

struct ReviewPromptCard: View {
    let content: ReviewPromptCardContent
    let onPositive: () -> Void
    let onNegative: () -> Void
    let onDismiss: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HomeStripRow(title: content.headline) {
                HomeStripMark(glyph: .heart, tone: .coral, background: PillieTheme.coralLight)
            } line: {
                HomeStripLine(text: content.body)
            } action: {
                HomeStripCloseButton(action: onDismiss)
                    .accessibilityIdentifier("homeReviewPromptCardDismiss")
            }

            HStack(spacing: 8) {
                positiveButton
                negativeButton
            }
        }
        .homeStripSurface(bottom: 16)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("homeReviewPromptCard")
    }

    private var positiveButton: some View {
        Button(action: onPositive) {
            HStack(spacing: 8) {
                Text(content.positiveTitle)
                    .font(.pillie(14, weight: .semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                PillieIcon(.starSolid, tone: .coralLine, size: 16)
                    .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
            }
            .foregroundStyle(.white)
            .padding(.horizontal, 14)
            .frame(maxWidth: .infinity, minHeight: 44)
            .background(PillieTheme.dark, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityIdentifier("homeReviewPromptCardPositive")
    }

    private var negativeButton: some View {
        Button(action: onNegative) {
            Text(content.negativeTitle)
                .font(.pillie(14, weight: .semibold))
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(1)
                .padding(.horizontal, 18)
                .frame(minHeight: 44)
                .background(HomeStripStyle.quietFill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .fixedSize()
        .accessibilityIdentifier("homeReviewPromptCardNegative")
    }
}

#Preview {
    ReviewPromptCard(
        content: ReviewPromptCardContent.make(decision: .show)!,
        onPositive: {},
        onNegative: {},
        onDismiss: {}
    )
    .padding(20)
    .background(PillieTheme.bg)
}
