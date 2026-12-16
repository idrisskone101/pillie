//
//  PaywallCoverPage.swift
//  Pillie
//

import SwiftUI

/// A full page that covers the plans: the extend offer and the success screen.
/// The content scrolls when it has to; the footer stays at the bottom.
struct PaywallCoverPage<Content: View, Footer: View>: View {
    @ViewBuilder let content: Content
    @ViewBuilder let footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                content
                    .padding(.horizontal, ClassicPaywallMetrics.horizontalInset)
                    .padding(.top, 48)
                    .padding(.bottom, 16)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
            .modifier(PaywallStatusBarFade())

            footer
                .frame(maxWidth: .infinity)
                .padding(.horizontal, ClassicPaywallMetrics.horizontalInset)
                .padding(.vertical, 12)
        }
        .background { PaywallPinkTop() }
    }
}
