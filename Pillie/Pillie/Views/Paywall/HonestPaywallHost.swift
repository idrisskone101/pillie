//
//  HonestPaywallHost.swift
//  Pillie
//

import SwiftUI

struct HonestPaywallHost: View {
    @Environment(\.locale) private var locale

    let entry: PaywallEntryPoint
    let surface: AnalyticsPaywallSurface
    var trialStats: TrialEndOwnStats? = nil
    let onDismiss: () -> Void

    /// The board this presentation opened on. A purchase turns Plus on, which
    /// resolves to no board, and the success screen must outlive that.
    @State private var opened: HonestPaywallBoard?

    private let subscriptionManager = SubscriptionManager.shared

    var body: some View {
        Group {
            if let board = opened ?? resolved {
                HonestPaywallScreen(
                    board: board,
                    surface: surface,
                    onDismiss: onDismiss,
                    trialStats: trialStats
                )
                .onAppear {
                    guard opened == nil else { return }
                    opened = board
                }
            } else {
                Color.clear
                    .onAppear(perform: onDismiss)
            }
        }
    }

    private var resolved: HonestPaywallBoard? {
        HonestPaywallBoardResolver.resolve(
            access: subscriptionManager.plusAccessState,
            entry: entry,
            trialStats: trialStats,
            calendar: .current,
            now: Date(),
            locale: locale,
            hardPaywallEnabled: subscriptionManager.hardPaywallEnabled,
            termsCohort: subscriptionManager.trialTermsCohort,
            earlyGift: subscriptionManager.earlyGiftPhase()
        )
    }
}
