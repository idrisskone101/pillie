//
//  PaywallPinkTop.swift
//  Pillie
//

import SwiftUI

/// The page behind the gift screen and every paywall screen: pink at the top
/// edge, settling into the app background. Opaque, so it can cover another layer.
struct PaywallPinkTop: View {
    var body: some View {
        LinearGradient(
            stops: [
                .init(color: Color(hex: "FFE4DF"), location: 0),
                .init(color: PillieTheme.bg, location: 0.34),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}
