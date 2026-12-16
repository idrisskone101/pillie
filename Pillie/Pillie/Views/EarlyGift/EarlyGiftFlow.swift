//
//  EarlyGiftFlow.swift
//  Pillie
//
//  The gift screen, Apple's redemption, and the thank-you, as one surface.
//  Every presenter (the first-open offer, Home's row, the wall) shows this,
//  so the claim's state machine lives here.
//

import StoreKit
import SwiftUI

struct EarlyGiftFlow: View {
    let mode: EarlyGiftContent.Mode
    /// Later, on the offer only.
    let onLater: () -> Void
    /// After the thank-you, or a restore that found a purchase.
    let onFinish: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.reviewAsk) private var reviewAsk
    @State private var claim = EarlyGiftClaim.idle
    @State private var showsOfferCodeSheet = false
    /// Apple's in-app sheet stood in for the App Store link once: show the code.
    @State private var needsTypedCode = false
    @State private var isRestoring = false
    @State private var alert: PaywallAlert?
    private let subscriptionManager = SubscriptionManager.shared
    private let telemetry = ProductAnalyticsTelemetry.live

    var body: some View {
        ZStack {
            if claim == .claimed {
                EarlyGiftThanksView(content: .make(locale: locale)) {
                    reviewAsk(.giftThanked)
                    onFinish()
                }
                .transition(.opacity)
            } else {
                EarlyGiftScreen(
                    content: .make(mode: mode, locale: locale),
                    typedCodeLine: needsTypedCode
                        ? subscriptionManager.earlyGiftCode.map { EarlyGiftContent.typedCodeLine($0, locale: locale) }
                        : nil,
                    isBusy: claim == .redeeming || isRestoring,
                    onClaim: startClaim,
                    onLater: {
                        telemetry.earlyGiftLaterTapped()
                        onLater()
                    },
                    onRestore: restorePurchases
                )
                .transition(.opacity)
            }
        }
        .animation(
            PillieMotion.animation(for: .standard, accessibilityReduceMotion: accessibilityReduceMotion),
            value: claim == .claimed
        )
        .interactiveDismissDisabled()
        .onAppear { telemetry.earlyGiftViewed(mode) }
        .offerCodeRedemption(isPresented: $showsOfferCodeSheet) { _ in
            Task { await endRedemption() }
        }
        .onChange(of: scenePhase) { _, phase in
            guard phase == .active, claim == .redeeming, !showsOfferCodeSheet else { return }
            Task { await endRedemption() }
        }
        .onChange(of: subscriptionManager.hasEntitlement) { _, entitled in
            guard entitled, !isRestoring else { return }
            send(.entitlementActivated)
        }
        .paywallAlert($alert, surface: .trialEnd, onRetryRestore: restorePurchases)
    }

    private func send(_ event: EarlyGiftClaim.Event) {
        let next = claim.next(event)
        guard next != claim else { return }
        if next == .claimed { telemetry.earlyGiftClaimed() }
        claim = next
    }

    private func startClaim() {
        guard let code = subscriptionManager.earlyGiftCode else { return }
        telemetry.earlyGiftClaimTapped()
        send(.claimTapped)
        openURL(code.redemptionURL) { accepted in
            guard !accepted else { return }
            needsTypedCode = true
            showsOfferCodeSheet = true
        }
    }

    /// Back from Apple's redemption, in the App Store or in the in-app sheet.
    private func endRedemption() async {
        await subscriptionManager.syncAfterOfferCodeRedemption()
        send(.redemptionEnded(entitled: subscriptionManager.hasEntitlement))
    }

    /// The hard wall's restore: same call, same trial-end events, same alerts.
    private func restorePurchases() {
        guard !isRestoring else { return }
        isRestoring = true
        let cohort: TrialEndPaywallCohort = AppBlockingManager.shared.hasAppsSelected ? .blockerConfigured : .reminderOnly
        telemetry.trialEndRestoreStarted(cohort: cohort, terms: .hardPaywall, termsCohort: .preCutover)
        Task {
            let outcome = await subscriptionManager.restore()
            telemetry.trialEndRestoreFinished(outcome, cohort: cohort, terms: .hardPaywall, termsCohort: .preCutover)
            isRestoring = false
            switch outcome {
            case .restored: onFinish()
            case .noActivePurchase: alert = .noSubscription
            case .failed: alert = .restoreError
            }
        }
    }
}
