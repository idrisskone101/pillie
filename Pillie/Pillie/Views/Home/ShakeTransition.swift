//
//  ShakeTransition.swift
//  Pillie
//
//  ENG-266: the Home card grows into the shake screen and back
//  (MOTION.md "A card grows into a screen", board "A2 · Motion specs", section 1).
//

import SwiftUI

/// Where the shake screen opens from and lands back on, in global points.
struct ShakeOrigin: Equatable {
    var card: CGRect
    /// Today's blister or the dish, the one thing that travels. Nil when the card shows neither.
    var pill: CGRect?
    /// The dish's photo. Nil draws today's pack blister.
    var photo: String?
    /// The card's colour: coral, or amber on a late day.
    var fill: Color
}

/// How the shake screen was left.
enum ShakeLeave: Equatable {
    case cancelled
    case checkedIn
}

/// The shake screen's life as Home sees it. Each case says what the card under the cover shows.
enum ShakeStage: Equatable {
    case idle
    /// The cover is up. The card keeps the state it was opened from.
    case covered
    /// Checked in under the cover: the taken layout, still coral, today's pill popped with no ring yet.
    case landed
    /// The surface is shrinking back onto the card.
    case returning
    /// The ring closes, the badge pops and sage spreads from the pill.
    case washing

    /// The cover is up or on its way back: Home's slot and colour changes wait.
    var isActive: Bool { self != .idle }

    /// The card keeps showing the due pill while a log happens under the cover.
    var holdsTodayLog: Bool { self == .covered }

    /// The taken card is still coral under the wash.
    var keepsCoral: Bool { self == .landed || self == .returning || self == .washing }

    /// What follows on its own, and after how long. The other steps are the cover's calls.
    var next: (stage: ShakeStage, after: Duration)? {
        switch self {
        case .returning: (.washing, ShakeMotion.ringAfterLeave)
        case .washing: (.idle, ShakeMotion.washLength + ShakeMotion.washAfterRing)
        case .idle, .covered, .landed: nil
        }
    }
}

/// The spec table's numbers. Springs come from `PillieMotion`.
enum ShakeMotion {
    /// The card's other content fades out in place.
    static let veilIn = Animation.easeOut(duration: 0.12)
    /// On the way back it fades in from 180 to 380 ms.
    static let veilOut = Animation.linear(duration: 0.2).delay(0.18)
    static let contentOut = Animation.linear(duration: 0.12)
    static let contentRise: CGFloat = 10
    /// Title, streak tile, tap button, Cancel.
    static let contentDelays: [Double] = [0.16, 0.22, 0.26, 0.30]
    static func contentIn(delay: Double) -> Animation {
        .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.32).delay(delay)
    }
    static let halftoneIn = Animation.timingCurve(0.2, 0.8, 0.2, 1, duration: 0.4).delay(0.12)
    static let halftoneFrom: CGFloat = 0.7
    /// The foil blister fades in over the small pill from 50 to 180 ms.
    static let plateIn = Animation.linear(duration: 0.13).delay(0.05)
    /// And back to the small pill from 140 to 240 ms.
    static let plateOut = Animation.linear(duration: 0.1).delay(0.14)
    static let smallPillHidesAt = 0.18
    static let smallPillShowsAt = 0.14
    /// Shake detection starts when the plate has landed.
    static let detectionAfterOpen = Duration.milliseconds(365)
    static let calmFade = PillieMotion.animation(for: .entrance, accessibilityReduceMotion: true)
    static let calmDetectionAfterOpen = Duration.milliseconds(220)

    static let ringAfterLeave = Duration.milliseconds(240)
    static let washAfterRing = Duration.milliseconds(20)
    static let washLength = Duration.milliseconds(450)
    static var wash: Animation {
        .timingCurve(0.2, 0.8, 0.2, 1, duration: 0.45).delay(0.02)
    }
    static let ringIn = Animation.easeOut(duration: 0.2)
    static let ringFrom: CGFloat = 1.2
    static let badgeAfterRing = 0.06

    static let capsuleDrop: CGFloat = 12
    static let capsuleOut: TimeInterval = 0.16
    static let capsuleIn: TimeInterval = 0.2
    static let capsuleInDelay: TimeInterval = 0.2

    static let cardRadius = PillieTheme.cardRadius
    /// The board's phone corner.
    static let screenRadius: CGFloat = 48
    /// The full surface reaches past the screen so its round corners clear a square display.
    static let screenOverrun: CGFloat = 16
}

/// The coral surface between the card's frame and the full screen. `cutout` leaves the
/// card's own place open, so the card's content can fade under a patch of its own.
struct ShakeSurfaceShape: Shape {
    var frame: CGRect
    var radius: CGFloat
    var cutout: CGRect?

    var animatableData: AnimatablePair<CGRect.AnimatableData, CGFloat> {
        get { AnimatablePair(frame.animatableData, radius) }
        set {
            frame.animatableData = newValue.first
            radius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(roundedRect: frame, cornerRadius: radius, style: .continuous)
        if let cutout {
            path.addPath(Path(roundedRect: cutout, cornerRadius: ShakeMotion.cardRadius, style: .continuous))
        }
        return path
    }

    static func resting(on origin: ShakeOrigin, grown: Bool, screen: CGRect, cutsOutCard: Bool) -> ShakeSurfaceShape {
        ShakeSurfaceShape(
            frame: grown ? screen.insetBy(dx: -ShakeMotion.screenOverrun, dy: -ShakeMotion.screenOverrun) : origin.card,
            radius: grown ? ShakeMotion.screenRadius : ShakeMotion.cardRadius,
            cutout: cutsOutCard ? origin.card : nil
        )
    }
}

/// One element of the shake screen arriving: it fades in and rises on its own delay,
/// and fades out where it stands.
struct ShakeEntrance: ViewModifier {
    let shown: Bool
    /// Stays true once arrived, so leaving never moves the element.
    let risen: Bool
    let delay: Double

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .offset(y: risen ? 0 : ShakeMotion.contentRise)
            .animation(shown ? ShakeMotion.contentIn(delay: delay) : ShakeMotion.contentOut, value: shown)
            .animation(ShakeMotion.contentIn(delay: delay), value: risen)
    }
}

/// The plate travelling between today's pill and its place on the shake screen.
/// Scale and offset run on the caller's spring, so size and centre move together.
struct ShakePlateTravel: ViewModifier {
    /// Today's pill and the plate at rest, both in global points. Nil keeps the plate where it is.
    let pill: CGRect?
    let rest: CGRect?
    let grown: Bool
    /// The plate's side in its own space. `rest` can be smaller where the stage is scaled down.
    let designSide: CGFloat

    func body(content: Content) -> some View {
        if let pill, let rest, rest.width > 0 {
            let stageScale = rest.width / designSide
            content
                .scaleEffect(grown ? 1 : pill.width / rest.width)
                .offset(
                    x: grown ? 0 : (pill.midX - rest.midX) / stageScale,
                    y: grown ? 0 : (pill.midY - rest.midY) / stageScale
                )
        } else {
            // A travelling plate stays out of sight until its place is measured.
            content.opacity(pill == nil ? 1 : 0)
        }
    }
}

extension EnvironmentValues {
    /// The floating tab capsule, for the screen that grows over it.
    @Entry var tabCapsule: TabCapsuleControl?
}
