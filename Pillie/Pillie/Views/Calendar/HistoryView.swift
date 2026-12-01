//
//  HistoryView.swift
//  Pillie
//

import SwiftUI
import SwiftData

struct HistoryView: View {
    @Environment(PillStore.self) private var store
    @Environment(\.locale) private var locale
    @State private var appeared = false
    @State private var hasAnimatedIn = false
    @State private var correctionTarget: HistoryEditableDay?
    @AppStorage(HistoryDiscoveryAnnouncement.storageKey) private var discoveryDismissed = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            VStack(alignment: .leading, spacing: 14) {
                header
                    .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                    .modifier(FadeInUp(appeared: appeared, delay: 0))

                if !discoveryDismissed {
                    HistoryDiscoveryBanner {
                        withAnimation(PillieMotion.animation(for: .quick)) {
                            discoveryDismissed = true
                        }
                    }
                    .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                    .transition(.opacity)
                    .modifier(FadeInUp(appeared: appeared, delay: 0.05))
                }

                HistoryMonthSlideHost(
                    onEditableDayActivate: { correctionTarget = $0 }
                )
                .modifier(FadeInUp(appeared: appeared, delay: 0.1))
            }
            .padding(.top, 36)
            // Room for the floating tab capsule, so the day card never sits under it.
            .padding(.bottom, PillieTheme.scrollBottomPaddingDefault + 20)
        }
        .background(PillieTheme.bg.ignoresSafeArea())
        .onAppear {
            guard !hasAnimatedIn else { return }
            hasAnimatedIn = true
            withAnimation(PillieTheme.fadeInUpCurve) {
                appeared = true
            }
        }
        .sheet(item: $correctionTarget) { target in
            HistoryDayCorrectionSheet(day: target) { outcome in
                applyCorrection(outcome, to: target)
            }
        }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 12) {
            Text(PillieLocalization.string("history.navigation.title", locale: locale))
                .font(.pillie(42, weight: .extraBold))
                .tracking(-0.84)
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.65)
                .accessibilityAddTraits(.isHeader)
                .frame(maxWidth: .infinity, alignment: .leading)

            let streak = store.currentStreak
            if streak > 0 {
                HistoryStreakChip(streak: streak)
            }
        }
    }

    private func applyCorrection(_ outcome: DayCorrectionOutcome, to day: HistoryEditableDay) {
        guard store.correctPastDay(on: day.date, to: outcome) else { return }
        InteractionFeedback.live.perform(.meaningfulCommit)
        discoveryDismissed = true
    }
}

/// The streak beside the title. Hidden at zero (ENG-256).
private struct HistoryStreakChip: View {
    let streak: Int
    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 6) {
            PillieIcon(.flame, tone: .coral, size: 20)
            Text(streak.formatted(.number.locale(locale)))
                .font(.pillie(20, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .monospacedDigit()
        }
        .padding(.vertical, 8)
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .background {
            Capsule()
                .fill(PillieTheme.cardWhite)
                .overlay(Capsule().strokeBorder(Color(hex: "F0EEEA"), lineWidth: 1))
                .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.formatted("history.day.streak", locale: locale, arguments: Int64(streak)))
        .accessibilityIdentifier("historyStreakChip")
    }
}

#Preview {
    HistoryView()
        .environment(PillStore.previewStore())
        .modelContainer(PillStore.previewContainer)
}
