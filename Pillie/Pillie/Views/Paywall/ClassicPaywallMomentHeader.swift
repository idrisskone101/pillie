//
//  ClassicPaywallMomentHeader.swift
//  Pillie
//
//  Ported from PaywallMomentHeader at 2c8062a.
//

import SwiftUI

struct ClassicPaywallMomentHeader: View {
    let story: ClassicPaywallStory

    var body: some View {
        switch story {
        case .duringTrial(let story):
            trialActiveHeader(story)
        case .trialEnded(let story):
            trialEndedHeader(story)
        case .settingsFree(let story):
            settingsFreeHeader(story)
        }
    }

    @ViewBuilder
    private func trialActiveHeader(_ story: ClassicPaywallTrialActiveStory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titleBlock(title: story.title, subtitle: story.subtitle)

            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .bottom, spacing: 10) {
                    // 72 square at default size; large text widens it with its digits.
                    Text("\(story.daysRemaining)")
                        .font(.pillie(40, weight: .black))
                        .tracking(-0.8)
                        .foregroundStyle(PillieTheme.dark)
                        .fixedSize()
                        .padding(.horizontal, 10)
                        .frame(minWidth: 72, minHeight: 72)
                        .background(PillieTheme.coral, in: RoundedRectangle(cornerRadius: 28))
                        .rotationEffect(.degrees(-6))

                    Text(story.daysStampText)
                        .font(.pillieHandwriting(size: 28, for: story.daysStampText))
                        .foregroundStyle(PillieTheme.dark)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.bottom, 4)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .accessibilityElement(children: .combine)

                benefitChipStack(story.benefitChips)
            }
            .padding(.top, 16)
            .frame(maxWidth: .infinity, minHeight: 248, alignment: .topLeading)
        }
    }

    @ViewBuilder
    private func trialEndedHeader(_ story: ClassicPaywallTrialEndedStory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titleBlock(title: story.title, subtitle: story.subtitle)

            switch story.body {
            case .stats(let doseTile, let streakTile, let plantsTile, let lossLine):
                if doseTile != nil || streakTile != nil {
                    HStack(alignment: .top, spacing: 10) {
                        if let doseTile {
                            statTile(doseTile)
                        }
                        if let streakTile {
                            statTile(streakTile)
                        }
                        if let plantsTile {
                            statTile(plantsTile)
                        }
                    }
                    // A label that wraps in a narrow tile stretches its neighbours to match.
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 16)
                }
                handwrittenAside(lossLine)
            case .comparison(let freeCard, let plusCard):
                comparisonRow(free: freeCard, plus: plusCard)
            case .chips(let chips, let aside):
                benefitChipStack(chips)
                    .padding(.top, 16)
                handwrittenAside(aside)
            }
        }
    }

    @ViewBuilder
    private func settingsFreeHeader(_ story: ClassicPaywallSettingsStory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titleBlock(title: story.title, subtitle: story.subtitle)
            comparisonRow(free: story.freeCard, plus: story.plusCard)
        }
    }

    private func benefitChipStack(_ chips: [ClassicPaywallBenefitChip]) -> some View {
        VStack(spacing: 8) {
            ForEach(chips, id: \.label) { chip in
                Text(chip.label)
                    .font(.pillie(15, weight: .bold))
                    .foregroundStyle(PillieTheme.dark)
                    .padding(.horizontal, 16)
                    .padding(.vertical, 12)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(chipColor(chip.tint), in: RoundedRectangle(cornerRadius: 20))
            }
        }
    }

    private func comparisonRow(free: ClassicPaywallComparisonCard, plus: ClassicPaywallComparisonCard) -> some View {
        HStack(alignment: .top, spacing: 10) {
            comparisonCard(free)
            comparisonCard(plus)
        }
        .padding(.top, 16)
    }

    @ViewBuilder
    private func handwrittenAside(_ line: String) -> some View {
        if !line.isEmpty {
            Text(line)
                .font(.pillieHandwriting(size: 26, for: line))
                .foregroundStyle(PillieTheme.dark)
                .rotationEffect(.degrees(-3))
                .padding(.top, 8)
        }
    }

    private func titleBlock(title: String, subtitle: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.pillie(28, weight: .black))
                .pillieTracking(-0.56)
                .lineSpacing(0)
                .foregroundStyle(PillieTheme.dark)
            Text(subtitle)
                .font(.pillie(14, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
        }
        .padding(.top, 8)
        .frame(maxWidth: .infinity, minHeight: 68, alignment: .topLeading)
    }

    private func statTile(_ tile: ClassicPaywallStatTile) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(tile.value)
                .font(.pillie(40, weight: .black))
                .tracking(-0.8)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(tile.background == .ink ? PillieTheme.coral : PillieTheme.dark)
            Text(tile.label)
                .font(.pillie(13, weight: .semibold))
                .foregroundStyle(tile.background == .ink ? PillieTheme.bg : PillieTheme.textMuted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(16)
        .frame(minHeight: 92, maxHeight: .infinity, alignment: .topLeading)
        .background(tileBackground(tile.background), in: RoundedRectangle(cornerRadius: 28))
    }

    private func comparisonCard(_ card: ClassicPaywallComparisonCard) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(card.tierLabel)
                .font(.pillie(12, weight: .bold))
                .pillieTracking(0.96)
                .textCase(.uppercase)
                .foregroundStyle(card.background == .coralSoft ? PillieTheme.dark : PillieTheme.textMuted)

            ForEach(card.bullets, id: \.self) { bullet in
                Text(bullet)
                    .font(.pillie(15, weight: .bold))
                    .foregroundStyle(PillieTheme.dark)
            }
        }
        .frame(maxWidth: .infinity, alignment: .topLeading)
        .padding(16)
        .frame(minHeight: 138, alignment: .topLeading)
        .background(tileBackground(card.background), in: RoundedRectangle(cornerRadius: 28))
    }

    private func chipColor(_ tint: ClassicPaywallChipTint) -> Color {
        switch tint {
        case .lavender: PillieTheme.lavender
        case .sage: PillieTheme.sage
        case .coralSoft: PillieTheme.coralLight
        }
    }

    private func tileBackground(_ background: ClassicPaywallTileBackground) -> Color {
        switch background {
        case .lavender: PillieTheme.lavender
        case .coralSoft: PillieTheme.coralLight
        case .ink: PillieTheme.dark
        }
    }
}
