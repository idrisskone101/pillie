//
//  GrowingSurface.swift
//  Pillie
//

import SwiftUI

/// A card that grows into a screen (MOTION.md, "A card grows into a screen").
/// The screen is laid out at full size from the first frame and clipped to a
/// rounded rect that travels from the card's frame to the whole container, so
/// the card keeps its colour all the way. `progress` 0 is the card, 1 the screen.
/// Used by the reminder sound sheet and the missed dose page.
struct GrowingSurface<Content: View>: View {
    /// The card's frame in the container's coordinate space. Nil: there is no card
    /// (yet), and the screen stays full size whatever the progress.
    let origin: CGRect?
    let originRadius: CGFloat
    let progress: CGFloat
    let fill: Color
    /// How far the full screen reaches above the container, for a container under the status bar.
    var topBleed: CGFloat = 0
    /// False once the screen's content has faded out on the way back: the shrink is then the
    /// fill alone, one shape that only changes its frame and corner, never a clipped screen.
    var contentPresent = true
    @ViewBuilder let content: Content

    var body: some View {
        let shape = GrowingSurfaceShape(progress: progress, origin: origin, originRadius: originRadius, topBleed: topBleed)
        if contentPresent {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
                .background(fill.ignoresSafeArea())
                .clipShape(shape)
                .contentShape(shape)
        } else {
            shape
                .fill(fill)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(shape)
        }
    }
}

/// One animatable number drives the whole rect, so a spring that overshoots
/// moves every edge together. At 1 the rect runs past the bottom edge to
/// cover the home indicator area that the fill reaches into.
struct GrowingSurfaceShape: Shape {
    var progress: CGFloat
    let origin: CGRect?
    let originRadius: CGFloat
    var topBleed: CGFloat = 0

    static let bleed: CGFloat = 120

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let full = CGRect(x: rect.minX, y: rect.minY - topBleed, width: rect.width, height: rect.height + topBleed + Self.bleed)
        guard let origin else { return Path(full) }
        let frame = CGRect(
            x: Self.mix(origin.minX, full.minX, progress),
            y: Self.mix(origin.minY, full.minY, progress),
            width: max(0, Self.mix(origin.width, full.width, progress)),
            height: max(0, Self.mix(origin.height, full.height, progress))
        )
        let radius = max(0, Self.mix(originRadius, 0, progress))
        return Path(roundedRect: frame, cornerRadius: radius, style: .continuous)
    }

    private static func mix(_ from: CGFloat, _ to: CGFloat, _ progress: CGFloat) -> CGFloat {
        from + (to - from) * progress
    }
}

/// The timings MOTION.md's "A card grows into a screen" names, beyond the
/// `PillieMotion` curves.
enum GrowingSurfaceMotion {
    /// The card's own content, and a screen's content on the way back.
    static let contentOut: Animation = .linear(duration: 0.12)
    static let contentOutDuration: Double = 0.12
    /// The new screen's content starts rising this long after the surface starts.
    static let contentInDelay: Double = 0.16
    static let contentStagger: Double = 0.05
    static let rise: CGFloat = 10
    /// After landing on the new row the surface fades out where it stopped.
    static let landedFade: Animation = .linear(duration: 0.16)
    /// A row in a card's menu grows the card only once UIKit's menu has faded away, so
    /// the two never move at once (missed dose openings board, row 2). Read off the
    /// simulator recording of the pack menu: the menu is gone 0.3 s after the tap.
    static let afterMenuCloses: Double = 0.3
}

/// A screen's content arriving on Entrance, one element after another from
/// the top, and leaving in 120 ms. Reduce Motion: a fade, nothing rises.
struct SurfaceEntrance: ViewModifier {
    let shown: Bool
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || accessibilityReduceMotion ? 0 : GrowingSurfaceMotion.rise)
            .animation(animation, value: shown)
    }

    private var animation: Animation {
        guard shown else { return GrowingSurfaceMotion.contentOut }
        let entrance = PillieMotion.animation(for: .entrance, accessibilityReduceMotion: accessibilityReduceMotion)
        guard !accessibilityReduceMotion else { return entrance }
        return entrance.delay(
            GrowingSurfaceMotion.contentInDelay + Double(order) * GrowingSurfaceMotion.contentStagger
        )
    }
}

extension View {
    func surfaceEntrance(_ shown: Bool, order: Int) -> some View {
        modifier(SurfaceEntrance(shown: shown, order: order))
    }
}
