//
//  ReminderSoundSurface.swift
//  Pillie
//

import SwiftUI

/// A card that grows into a screen (MOTION.md, "A card grows into a screen").
/// The screen is laid out at full size from the first frame and clipped to a
/// rounded rect that travels from the card's frame to the whole sheet, so the
/// card keeps its colour all the way. `progress` 0 is the card, 1 the screen.
struct ReminderSoundSurface<Content: View>: View {
    /// The card's frame in the sheet's coordinate space. Nil: there is no card
    /// (yet), and the screen stays full size whatever the progress.
    let origin: CGRect?
    let originRadius: CGFloat
    let progress: CGFloat
    let fill: Color
    @ViewBuilder let content: Content

    var body: some View {
        let shape = ReminderSoundSurfaceShape(progress: progress, origin: origin, originRadius: originRadius)
        content
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(fill.ignoresSafeArea())
            .clipShape(shape)
            .contentShape(shape)
    }
}

/// One animatable number drives the whole rect, so a spring that overshoots
/// moves every edge together. At 1 the rect runs past the bottom edge to
/// cover the home indicator area that the fill reaches into.
struct ReminderSoundSurfaceShape: Shape {
    var progress: CGFloat
    let origin: CGRect?
    let originRadius: CGFloat

    private static let bottomBleed: CGFloat = 120

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let full = CGRect(x: rect.minX, y: rect.minY, width: rect.width, height: rect.height + Self.bottomBleed)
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
enum ReminderSoundSurfaceMotion {
    /// The card's own content, and a screen's content on the way back.
    static let contentOut: Animation = .linear(duration: 0.12)
    static let contentOutDuration: Double = 0.12
    /// The new screen's content starts rising this long after the surface starts.
    static let contentInDelay: Double = 0.16
    static let contentStagger: Double = 0.05
    static let rise: CGFloat = 10
    /// After landing on the new row the surface fades out where it stopped.
    static let landedFade: Animation = .linear(duration: 0.16)
}

/// A screen's content arriving on Entrance, one element after another from
/// the top, and leaving in 120 ms. Reduce Motion: a fade, nothing rises.
struct ReminderSoundEntrance: ViewModifier {
    let shown: Bool
    let order: Int

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: shown || accessibilityReduceMotion ? 0 : ReminderSoundSurfaceMotion.rise)
            .animation(animation, value: shown)
    }

    private var animation: Animation {
        guard shown else { return ReminderSoundSurfaceMotion.contentOut }
        let entrance = PillieMotion.animation(for: .entrance, accessibilityReduceMotion: accessibilityReduceMotion)
        guard !accessibilityReduceMotion else { return entrance }
        return entrance.delay(
            ReminderSoundSurfaceMotion.contentInDelay + Double(order) * ReminderSoundSurfaceMotion.contentStagger
        )
    }
}

extension View {
    func reminderSoundEntrance(_ shown: Bool, order: Int) -> some View {
        modifier(ReminderSoundEntrance(shown: shown, order: order))
    }
}

/// A small thing that pops when `trigger` changes: it snaps to `from` and
/// springs back to full size (the prototype's effect chip on Commit, and the
/// new sound's check on Reward). Only the view with `isActive` moves.
/// Reduce Motion: no pop.
struct ReminderSoundPop<Trigger: Equatable>: ViewModifier {
    let trigger: Trigger
    let isActive: Bool
    let from: CGFloat
    let spring: PillieMotion.Semantic

    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion

    func body(content: Content) -> some View {
        let profile = PillieMotion.profile(for: spring)
        let motion = Spring(response: profile.response ?? profile.duration, dampingRatio: profile.dampingFraction ?? 1)
        let from = from
        content.keyframeAnimator(initialValue: CGFloat(1), trigger: trigger) { view, scale in
            view.scaleEffect(isActive && !accessibilityReduceMotion ? scale : 1)
        } keyframes: { _ in
            KeyframeTrack {
                MoveKeyframe(from)
                SpringKeyframe(CGFloat(1), spring: motion)
            }
        }
    }
}
