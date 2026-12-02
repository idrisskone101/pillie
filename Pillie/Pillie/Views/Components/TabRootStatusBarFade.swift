//
//  TabRootStatusBarFade.swift
//  Pillie
//

import SwiftUI

/// A tab root's content fades out as it scrolls under the status bar.
/// A fixed gradient in the page colour: nothing follows the scroll, so it costs no layout.
struct TabRootStatusBarFade: ViewModifier {
    /// How far below the status bar the fade reaches.
    private static let reach: CGFloat = 14

    func body(content: Content) -> some View {
        content.overlay(alignment: .top) {
            GeometryReader { proxy in
                let band = proxy.safeAreaInsets.top
                LinearGradient(
                    stops: [
                        .init(color: PillieTheme.bg, location: 0),
                        .init(color: PillieTheme.bg, location: band * 0.7 / (band + Self.reach)),
                        .init(color: PillieTheme.bg.opacity(0), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: band + Self.reach)
                .ignoresSafeArea(edges: .top)
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
        }
    }
}
