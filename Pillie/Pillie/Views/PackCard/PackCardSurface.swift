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
    /// A check-in's wash (MOTION.md "A wash"). Nil is the plain surface.
    var wash: PackCardWash?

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

/// The colour a card is leaving while `fill` spreads over it from today's pill.
struct PackCardWash: Equatable {
    let from: Color
    let shadow: Color
    /// 0 has not started, 1 covers the card.
    var spread: CGFloat
}

/// The circle of the new colour, from the pill's ring out to the card's far corner.
struct PackCardWashShape: Shape {
    var center: CGPoint
    var spread: CGFloat
    /// The ring around today's pill, where the wash starts.
    var startRadius: CGFloat = 23

    var animatableData: CGFloat {
        get { spread }
        set { spread = newValue }
    }

    func path(in rect: CGRect) -> Path {
        guard spread > 0 else { return Path() }
        let radius = Self.radius(spread: spread, from: startRadius, center: center, in: rect)
        return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }

    static func radius(spread: CGFloat, from start: CGFloat, center: CGPoint, in rect: CGRect) -> CGFloat {
        let reach = [rect.minX, rect.maxX].flatMap { x in
            [rect.minY, rect.maxY].map { y in hypot(x - center.x, y - center.y) }
        }.max() ?? 0
        return start + (max(reach, start) - start) * min(max(spread, 0), 1)
    }
}

/// A frame on screen, in global points. A plain box: layout writes it and a tap reads
/// it, so a scroll re-renders nothing.
@MainActor
final class ScreenSpot {
    var frame: CGRect?
    /// The photo drawn there, when it is not a pack blister (the patch or ring dish).
    var photo: String?
}

/// Where each pill of the pack shows on screen, by pill number, in global points. A plain box
/// like `ScreenSpot`. The missed dose page grows out of the pill it names.
@MainActor
final class PillSpots {
    var frames: [Int: CGRect] = [:]
}

/// Writes a pill's global frame under its number, and takes it away when the tile leaves
/// (another page of the pack). Nil spots or a pill with no number reports nothing.
struct ReportsPillSpot: ViewModifier {
    let spots: PillSpots?
    let number: Int?

    func body(content: Content) -> some View {
        if let spots, let number {
            content
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: { frame in
                    spots.frames[number] = frame
                }
                .onDisappear { spots.frames[number] = nil }
        } else {
            content
        }
    }
}

/// Writes its global frame into the spot on layout. Nil reports nothing.
struct ReportsSpot: ViewModifier {
    let spot: ScreenSpot?
    /// The dish's photo. A pack blister has none and leaves the spot's photo alone.
    var photo: String?

    func body(content: Content) -> some View {
        if let spot {
            content
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: { frame in
                    spot.frame = frame
                }
                .onChange(of: photo, initial: true) { _, photo in
                    if let photo { spot.photo = photo }
                }
        } else {
            content
        }
    }
}

/// A Home card's surface: its colour, and during a check-in's wash the new colour
/// spreading from `center` (the pill or the dish) in the card's own space.
struct PackCardBackground: View {
    let surface: PackCardSurface
    let center: CGPoint
    let startRadius: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: PillieTheme.cardRadius, style: .continuous)
        let wash = surface.wash
        shape
            .fill(wash?.from ?? surface.fill)
            .shadow(
                color: wash.map { $0.spread >= 1 ? surface.shadow : $0.shadow } ?? surface.shadow,
                radius: surface.shadowRadius,
                y: surface.shadowY
            )
            .overlay {
                if let wash {
                    PackCardWashShape(center: center, spread: wash.spread, startRadius: startRadius)
                        .fill(surface.fill)
                        .clipShape(shape)
                }
            }
    }
}

/// How today's log reaches the card.
enum PackCardLogArrival: Equatable {
    /// The pack pops the pill: snap, crunch, pop.
    case pops
    /// The shake screen is landing the popped pill on its slot: no pop, and the ring and badge wait.
    case lands
    /// It is simply there (Reduce Motion under a fading cover).
    case inPlace
}

extension EnvironmentValues {
    /// Where today's blister is on screen, for a screen that grows out of it (ENG-266).
    @Entry var packCardTodaySpot: ScreenSpot?
    /// Where each numbered pill is on screen, for the missed dose page to grow out of.
    @Entry var packCardPillSpots: PillSpots?
    @Entry var packCardSurface: PackCardSurface = .white
    /// Global y the pack card's footer may not pass at standard text sizes: 10 above
    /// the tab capsule. Nil leaves the footer under the pack (ENG-253).
    @Entry var packCardFooterCeiling: CGFloat?
}
