//
//  HonestPaywallHost.swift
//  Pillie
//

import SwiftUI

struct HonestPaywallHost: View {
    @Environment(\.locale) private var locale
    @Environment(PillStore.self) private var store
    /// Nil while the garden switch is off, and from the launch What's New panel, which sits above the tabs.
    @Environment(GardenStore.self) private var gardenStore: GardenStore?

    let entry: PaywallEntryPoint
    let surface: AnalyticsPaywallSurface
    var trialStats: TrialEndOwnStats? = nil
    let onDismiss: () -> Void

    /// The board this presentation opened on. A purchase turns Plus on, which
    /// resolves to no board, and the success screen must outlive that.
    @State private var opened: HonestPaywallBoard?

    /// Read once, so the arm reported is the one on screen.
    @State private var assignment = PaywallConceptEnrollment.current()

    private let subscriptionManager = SubscriptionManager.shared

    var body: some View {
        Group {
            if let board = opened ?? resolved {
                HonestPaywallScreen(
                    board: board,
                    surface: surface,
                    assignment: assignment,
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
            plants: gardenStore.flatMap { GrowingPlants(garden: $0.garden) },
            concept: assignment.concept,
            method: store.activePack?.method ?? store.contraceptiveMethod,
            calendar: .current,
            now: Date(),
            locale: locale,
            hardPaywallEnabled: subscriptionManager.hardPaywallEnabled,
            termsCohort: subscriptionManager.trialTermsCohort,
            earlyGift: subscriptionManager.earlyGiftPhase()
        )
    }
}
