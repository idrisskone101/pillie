//
//  PaywallStatusBarFade.swift
//  Pillie
//

import SwiftUI

/// A paywall page's content fades out before it scrolls under the status bar.
/// A mask, so the pink top behind the page still shows there. Nothing follows
/// the scroll, so it costs no layout.
struct PaywallStatusBarFade: ViewModifier {
    private static let height: CGFloat = 12
    /// How far below the status bar the fade reaches. The wall with no close
    /// button starts its title here, so nothing is dimmed at rest.
    private static let reach = ClassicPaywallMetrics.titleTopInset

    func body(content: Content) -> some View {
        content.mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.height)
                Rectangle()
            }
            .padding(.top, Self.reach - Self.height)
        }
    }
}
