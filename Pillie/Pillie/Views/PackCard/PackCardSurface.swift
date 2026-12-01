//
//  PackCardSurface.swift
//  Pillie
//

import SwiftUI

/// The pack card's own surface. White everywhere except Home, which paints it in the state's colour.
struct PackCardSurface: Equatable {
    let fill: Color
    let shadow: Color
    var shadowRadius: CGFloat = 12
    var shadowY: CGFloat = 12

    static let white = PackCardSurface(
        fill: PillieTheme.cardWhite,
        shadow: PillieTheme.cardShadow,
        shadowRadius: PillieTheme.cardShadowRadius,
        shadowY: PillieTheme.cardShadowY
    )
}

extension EnvironmentValues {
    @Entry var packCardSurface: PackCardSurface = .white
}
