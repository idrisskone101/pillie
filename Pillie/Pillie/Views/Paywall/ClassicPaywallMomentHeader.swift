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
        // With the garden the days left shrink, so the purchase footer stays on screen.
        let gap: CGFloat = story.garden == nil ? 16 : 12
        VStack(alignment: .leading, spacing: 0) {
            titleBlock(title: story.title, subtitle: story.subtitle)

            PaywallDaysStamp(
                days: "\(story.daysRemaining)",
                stamp: story.daysStampText,
                alignment: .bottom,
                isCompact: story.garden != nil
            )
            .padding(.top, gap)

            if let garden = story.garden {
                PaywallGardenCard(record: garden, isCompact: true)
                    .padding(.top, gap)
            }

            plusList(story.plusList, gap: gap)
            reviewRow(story.reviews)
        }
    }

    @ViewBuilder
    private func trialEndedHeader(_ story: ClassicPaywallTrialEndedStory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titleBlock(title: story.title, subtitle: story.subtitle)

            switch story.body {
            case .stats(let doseTile, let streakTile, let plantsTile):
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
                handwrittenAside(story.aside)
                plusList(story.plusList)
            case .garden(let record):
                PaywallGardenCard(record: record)
                    .padding(.top, 16)
                handwrittenAside(story.aside)
                plusList(story.plusList)
            case .comparison(let freeCard, let plusCard):
                comparisonRow(free: freeCard, plus: plusCard)
                plusList(story.plusList)
            case .plusListOnly:
                plusList(story.plusList)
                handwrittenAside(story.aside)
                    .padding(.top, 6)
            }
            reviewRow(story.reviews)
        }
    }

    @ViewBuilder
    private func settingsFreeHeader(_ story: ClassicPaywallSettingsStory) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            titleBlock(title: story.title, subtitle: story.subtitle)
            comparisonRow(free: story.freeCard, plus: story.plusCard)
            plusList(story.plusList)
        }
    }

    private func plusList(_ list: ClassicPaywallPlusList, gap: CGFloat = 16) -> some View {
        Group {
            switch list {
            case .highlights(let rows): PlusHighlightRows(rows: rows)
            case .included: PaywallPlusIncludes()
            }
        }
        .padding(.top, gap)
    }

    @ViewBuilder
    private func reviewRow(_ reviews: PaywallReviews?) -> some View {
        if let reviews {
            PaywallReviewRow(reviews: reviews)
                .padding(.top, 16)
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
    private func handwrittenAside(_ line: String?) -> some View {
        if let line {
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
        .padding(.top, ClassicPaywallMetrics.titleTopInset)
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

    private func tileBackground(_ background: ClassicPaywallTileBackground) -> Color {
        switch background {
        case .lavender: PillieTheme.lavender
        case .coralSoft: PillieTheme.coralLight
        case .ink: PillieTheme.dark
        }
    }
}
