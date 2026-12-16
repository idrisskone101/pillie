//
//  PaywallReviewPage.swift
//  Pillie
//

import RevenueCat
import SwiftUI

/// `pillie://review/paywalls`: every paywall under test, one row each, for App Review.
struct PaywallReviewPage: View {
    @Environment(\.dismiss) private var dismiss
    @State private var opened: PaywallReviewPreview?

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(PaywallReviewPreview.allCases) { preview in
                        Button {
                            opened = preview
                        } label: {
                            Text(verbatim: preview.title)
                        }
                        .accessibilityIdentifier("paywallReview.\(preview.rawValue)")
                    }
                } footer: {
                    Text(verbatim: """
                    Customers see paywall A after their free trial. During a test, some see one of \
                    the others instead. The record and garden shown here are samples. For 7 more \
                    days free, tap the buy button, then close Apple's purchase sheet.
                    """)
                }
            }
            .navigationTitle(Text(verbatim: "Paywalls for App Review"))
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button {
                        dismiss()
                    } label: {
                        Text(verbatim: "Done")
                    }
                    .accessibilityIdentifier("paywallReviewDone")
                }
            }
        }
        .fullScreenCover(item: $opened) { preview in
            PaywallReviewScreen(preview: preview)
        }
    }
}

/// One paywall, live, under a bar that leaves it: the real one has no close.
private struct PaywallReviewScreen: View {
    let preview: PaywallReviewPreview

    @Environment(\.dismiss) private var dismiss
    @State private var board: HonestPaywallBoard?
    @State private var extendPackage: Package?
    @State private var isUnavailable = false
    /// Fresh on every open, so the free week card can be seen again.
    @State private var extendOfferStore = InMemoryTrialEndExtendOfferStore()

    var body: some View {
        Group {
            if let board {
                HonestPaywallScreen(
                    board: board,
                    surface: .appReview,
                    onDismiss: { dismiss() },
                    trialStats: PaywallReviewPreview.stats,
                    extendOfferStore: extendOfferStore,
                    reviewExtendPackage: extendPackage
                )
            } else if isUnavailable {
                Text(verbatim: "The App Store did not return this plan. Close the preview and try again.")
                    .multilineTextAlignment(.center)
                    .padding(32)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                ProgressView()
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            }
        }
        .safeAreaInset(edge: .top) {
            HStack {
                Text(verbatim: preview.title)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                Spacer()
                Button {
                    dismiss()
                } label: {
                    Text(verbatim: "Close preview")
                }
                .font(.footnote.bold())
                .accessibilityIdentifier("paywallReviewClose")
            }
            .padding(.horizontal, 20)
            // Thin, so the paywall keeps nearly all the height it has for a customer.
            .padding(.bottom, 2)
            .background(.bar)
        }
        .environment(\.locale, PaywallReviewPreview.locale)
        .task {
            if let id = preview.extendProductID {
                extendPackage = await SubscriptionManager.shared.reviewExtendPackage(productID: id)
                // Without it the wall would offer the current offering's plan, at another price.
                isUnavailable = extendPackage == nil
            }
            guard !isUnavailable else { return }
            board = preview.board(now: Date(), calendar: .current)
        }
    }
}
