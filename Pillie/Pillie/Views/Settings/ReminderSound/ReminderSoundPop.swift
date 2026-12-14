//
//  ReminderSoundPop.swift
//  Pillie
//

import SwiftUI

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
