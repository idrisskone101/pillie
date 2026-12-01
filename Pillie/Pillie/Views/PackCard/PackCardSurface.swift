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
    /// Nil keeps the white card's tiles, weekdays and pager (onboarding, the gallery).
    /// Home's state cards draw the A2 pack in their palette.
    var palette: PackCardPalette?

    static let white = PackCardSurface(
        fill: PillieTheme.cardWhite,
        shadow: PillieTheme.cardShadow,
        shadowRadius: PillieTheme.cardShadowRadius,
        shadowY: PillieTheme.cardShadowY
    )
}

/// What the A2 pack draws on a coloured card. One value per card state, so a
/// state changes colours here and never in `PackCard` or `PackTile`.
struct PackCardPalette: Equatable {
    /// Subtitle line under the title on states that have no tag.
    var subtitle = PillieTheme.textPrimary
    var weekday = PillieTheme.textPrimary.opacity(0.55)
    var weekdayToday = PillieTheme.textPrimary
    var todayRing = PillieTheme.textPrimary
    var takenRing = PillieTheme.verifiedGreen
    /// The faint dashed ring a missed pill keeps, over a light veil.
    var missedRing = PillieTheme.textPrimary.opacity(0.28)
    var missedVeil = PillieTheme.bg.opacity(0.55)
    /// Pill-free places still ahead: an empty dashed circle.
    var breakAhead = Color.white.opacity(0.78)
    var breakPastFill = Color.white.opacity(0.55)
    var breakPastStroke = Color(hex: "C9C3E0")
    var breakToday = PillieTheme.breakLavenderText
    var trackPassed = PillieTheme.textPrimary.opacity(0.34)
    var trackViewed = PillieTheme.textPrimary
    var trackAhead = Color.white.opacity(0.65)
    var trackAheadBreak = Color(hex: "DDD8EE")
}

extension EnvironmentValues {
    @Entry var packCardSurface: PackCardSurface = .white
    /// Global y the pack card's footer may not pass at standard text sizes: 10 above
    /// the tab capsule. Nil leaves the footer under the pack (ENG-253).
    @Entry var packCardFooterCeiling: CGFloat?
}
