//
//  HistoryView.swift
//  Pillie
//

import SwiftUI
import SwiftData

struct HistoryView: View {
    @Environment(PillStore.self) private var store
    @State private var appeared = false
    @State private var hasAnimatedIn = false
    @AppStorage(HistoryDiscoveryAnnouncement.storageKey) private var discoveryDismissed = false

    var body: some View {
        ScrollView(.vertical, showsIndicators: false) {
            HistoryMonthSlideHost(
                banner: discoveryDismissed ? nil : AnyView(
                    HistoryDiscoveryBanner {
                        withAnimation(PillieMotion.animation(for: .quick)) {
                            discoveryDismissed = true
                        }
                    }
                    .transition(.opacity)
                ),
                onCorrect: applyCorrection
            )
            .modifier(FadeInUp(appeared: appeared, delay: 0))
            .padding(.top, PillieTheme.tabRootTopPadding)
            // Room for the floating tab capsule, so the day card never sits under it.
            .padding(.bottom, PillieTheme.scrollBottomPaddingDefault + 20)
        }
        .modifier(TabRootStatusBarFade())
        .background(PillieTheme.bg.ignoresSafeArea())
        .onAppear {
            guard !hasAnimatedIn else { return }
            hasAnimatedIn = true
            withAnimation(PillieTheme.fadeInUpCurve) {
                appeared = true
            }
        }
    }

    private func applyCorrection(_ outcome: DayCorrectionOutcome, to day: HistoryEditableDay) -> Bool {
        guard store.correctPastDay(on: day.date, to: outcome) else { return false }
        InteractionFeedback.live.perform(.meaningfulCommit)
        discoveryDismissed = true
        return true
    }
}

#Preview {
    HistoryView()
        .environment(PillStore.previewStore())
        .modelContainer(PillStore.previewContainer)
}
