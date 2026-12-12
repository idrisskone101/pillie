//
//  PlusUpsellSheet.swift
//  Pillie

import SwiftUI

struct PlusUpsellSheet: View {
    let localizedFeatureKey: String
    let subtitleKey: String
    let paywallSurface: AnalyticsPaywallSurface

    static let compactPresentationHeight: CGFloat = 420

    init(content: PlusUpsellContent) {
        self.localizedFeatureKey = content.localizedFeatureKey
        self.subtitleKey = content.subtitleKey
        self.paywallSurface = content.paywallSurface
    }

    static func appBlocking(
        action: DoseScheduleAction? = nil,
        method: ContraceptiveMethod = .pill
    ) -> PlusUpsellSheet {
        PlusUpsellSheet(content: .appBlocking(action: action, method: method))
    }

    static func smartReminders() -> PlusUpsellSheet {
        PlusUpsellSheet(content: .smartReminders)
    }

    static func customReminders() -> PlusUpsellSheet {
        PlusUpsellSheet(content: .customReminders)
    }

    static func reminderSound() -> PlusUpsellSheet {
        PlusUpsellSheet(content: .reminderSound)
    }
    @State private var showPaywall = false
    @State private var hasTrackedView = false
    @State private var isRestoring = false
    @State private var activeAlert: PaywallAlert?
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.dismiss) private var dismiss
    @Environment(\.locale) private var locale
    private let telemetry = ProductAnalyticsTelemetry.live
    private let plusFeedback = PlusPaywallInteractionFeedback(performanceTier: PerformanceTier.current)

    var body: some View {
        VStack(spacing: 24) {
            Capsule()
                .fill(PillieTheme.sage)
                .frame(width: 36, height: 5)
                .padding(.top, 12)

            VStack(spacing: 8) {
                PillieIcon(.lock, tone: .coral, size: 28)

                Text(localizedFeatureName)
                    .font(.pillieExtraBold(24))
                    .foregroundStyle(PillieTheme.textPrimary)
                    .pillieAdaptiveLineLimit(minimumScaleFactor: 0.72, accessibility: 3)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)

                Text(PillieLocalization.string(
                    subtitleKey,
                    table: "Commerce",
                    locale: locale
                ))
                    .font(.pillieBody())
                    .foregroundStyle(PillieTheme.textMuted)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 16)
            }

            VStack(spacing: 12) {
                Button {
                    let response = plusFeedback.openPaywallOrStartPurchase(accessibilityReduceMotion: accessibilityReduceMotion)
                    telemetry.plusUpsellUpgradeTapped(surface: paywallSurface)
                    withAnimation(response.motionProfile.animation) {
                        showPaywall = true
                    }
                } label: {
                    Text(PillieLocalization.string(
                        "paywall.action.upgrade",
                        table: "Commerce",
                        locale: locale
                    ))
                }
                .buttonStyle(.pillieDark)
                .padding(.horizontal, 28)

                Button {
                    let response = plusFeedback.dismissOrContinueFree(accessibilityReduceMotion: accessibilityReduceMotion)
                    telemetry.plusUpsellDismissed(surface: paywallSurface)
                    withAnimation(response.motionProfile.animation) {
                        dismiss()
                    }
                } label: {
                    Text(PillieLocalization.string("global.action.not_now", locale: locale))
                        .font(.pillie(14, weight: .medium))
                        .foregroundStyle(PillieTheme.textMuted)
                }

                Button(action: restorePurchases) {
                    if isRestoring {
                        ProgressView()
                            .tint(PillieTheme.textMuted)
                            .frame(height: 16)
                    } else {
                        Text(PillieLocalization.string(
                            "paywall.action.restore",
                            table: "Commerce",
                            locale: locale
                        ))
                            .font(.pillie(12, weight: .medium))
                            .foregroundStyle(PillieTheme.textMuted.opacity(0.6))
                    }
                }
                .disabled(isRestoring)
            }

        }
        .padding(.bottom, 24)
        .frame(maxWidth: .infinity, alignment: .top)
        .background(PillieTheme.bg)
        .paywallAlert($activeAlert, surface: paywallSurface, onRetryRestore: restorePurchases)
        .fullScreenCover(isPresented: $showPaywall) {
            HonestPaywallHost(
                entry: paywallSurface.paywallEntry,
                surface: paywallSurface,
                onDismiss: {
                    showPaywall = false
                    dismiss()
                }
            )
        }
        .onAppear {
            guard !hasTrackedView else { return }
            hasTrackedView = true
            telemetry.plusUpsellViewed(surface: paywallSurface)
        }
    }

    private func restorePurchases() {
        let response = plusFeedback.startRestore(accessibilityReduceMotion: accessibilityReduceMotion)
        withAnimation(response.motionProfile.animation) {
            isRestoring = true
        }
        telemetry.restoreStarted(surface: paywallSurface)
        Task {
            let outcome = await SubscriptionManager.shared.restore()
            telemetry.restoreFinished(outcome, surface: paywallSurface)
            switch outcome {
            case .restored:
                plusFeedback.successfulPaidOutcome(accessibilityReduceMotion: accessibilityReduceMotion)
                dismiss()
            case .noActivePurchase:
                showRestoreAlert(.noSubscription)
            case .failed:
                showRestoreAlert(.restoreError)
            }
            withAnimation(response.motionProfile.animation) {
                isRestoring = false
            }
        }
    }

    private func showRestoreAlert(_ alert: PaywallAlert) {
        let calmResponse = plusFeedback.unsuccessfulPaidOutcome(accessibilityReduceMotion: accessibilityReduceMotion)
        withAnimation(calmResponse.motionProfile.animation) {
            activeAlert = alert
        }
    }

    private var localizedFeatureName: String {
        PillieLocalization.string(localizedFeatureKey, table: "Commerce", locale: locale)
    }
}

/// Copy for a `PlusUpsellSheet` variant, kept as a value type so the framing of
/// each Plus-gated feature can be unit-tested without rendering the view.
struct PlusUpsellContent: Equatable {
    let localizedFeatureKey: String
    let subtitleKey: String
    let paywallSurface: AnalyticsPaywallSurface

    static func appBlocking(
        action: DoseScheduleAction? = nil,
        method: ContraceptiveMethod = .pill
    ) -> PlusUpsellContent {
        PlusUpsellContent(
            localizedFeatureKey: "paywall.feature.app_blocking.compact",
            subtitleKey: MethodAwareCopy.key(
                .upsellBlocking,
                action: action,
                method: method
            ),
            paywallSurface: .plusUpsell
        )
    }

    static let smartReminders = PlusUpsellContent(
        localizedFeatureKey: "paywall.feature.smart_reminders",
        subtitleKey: "paywall.upsell.smart_reminders.body",
        paywallSurface: .plusUpsell
    )

    static let customReminders = PlusUpsellContent(
        localizedFeatureKey: "paywall.feature.custom_messages.compact",
        subtitleKey: "paywall.upsell.custom_messages.body",
        paywallSurface: .plusUpsell
    )

    static let reminderSound = PlusUpsellContent(
        localizedFeatureKey: "paywall.feature.reminder_sound.compact",
        subtitleKey: "paywall.upsell.reminder_sound.body",
        paywallSurface: .plusUpsell
    )

    static let garden = PlusUpsellContent(
        localizedFeatureKey: "paywall.feature.garden.compact",
        subtitleKey: "paywall.upsell.garden.body",
        paywallSurface: .garden
    )
}
