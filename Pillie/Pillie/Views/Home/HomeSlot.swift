//
//  HomeSlot.swift
//  Pillie
//

import SwiftUI

/// The slot above Home's card. It holds one strip, drawn as today's card until ENG-264 restyles them.
struct HomeSlot: View {
    let strip: HomeStrip
    let onAction: (HomeStrip.Action) -> Void

    var body: some View {
        switch strip {
        case .remindersOff:
            StatusCard()
        case .plusSetup(let progress):
            PlusSetupStrip(progress: progress) {
                ProductAnalyticsTelemetry.live.plusSetupStripTapped(completedCount: progress.completedCount)
                onAction(.openPlusSetup)
            }
            .onAppear {
                ProductAnalyticsTelemetry.live.plusSetupStripViewed(completedCount: progress.completedCount)
            }
        case .protectionOff(let content):
            ProtectionOffCard(content: content) { onAction(.protectionOffPrimary) }
        case .blockingSetup(let content):
            BlockingStatusCard(
                content: content,
                onPrimaryAction: {
                    ProductAnalyticsTelemetry.live.homeBlockingCardTapped()
                    onAction(.blockingSetupPrimary)
                },
                onDismiss: {
                    ProductAnalyticsTelemetry.live.homeBlockingCardDismissed()
                    onAction(.blockingSetupDismiss)
                }
            )
            .onAppear { ProductAnalyticsTelemetry.live.homeBlockingCardViewed() }
        case .refill:
            RefillBannerCard {
                ProductAnalyticsTelemetry.live.newPackOrCyclePrompted()
                onAction(.refill)
            }
        case .reviewPrompt(let content):
            ReviewPromptCard(
                content: content,
                onPositive: { onAction(.reviewPositive) },
                onNegative: { onAction(.reviewNegative) },
                onDismiss: {
                    ProductAnalyticsTelemetry.live.reviewPromptDismissed()
                    onAction(.reviewDismiss)
                }
            )
            .onAppear { onAction(.reviewShown) }
        }
    }
}
