//
//  HomeSlot.swift
//  Pillie
//

import SwiftUI

/// The slot above Home's card. It holds one strip (`HomeStrip.first`), each one a `HomeStripRow`.
struct HomeSlot: View {
    let strip: HomeStrip
    let onAction: (HomeStrip.Action) -> Void

    var body: some View {
        switch strip {
        case .remindersOff:
            RemindersOffStrip()
        case .reminderTravel(let notice):
            ReminderTravelStrip(
                notice: notice,
                onOpen: { onAction(.openReminderTravel) },
                onDismiss: { onAction(.reminderTravelDismiss) }
            )
        case .earlyGift(let content):
            EarlyGiftStrip(content: content) {
                ProductAnalyticsTelemetry.live.earlyGiftRowTapped()
                onAction(.openEarlyGift)
            }
            .onAppear { ProductAnalyticsTelemetry.live.earlyGiftRowViewed() }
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
