//
//  ShakeTransition.swift
//  Pillie
//
//  ENG-266, A3 · The circle: the Home card squeezes into the shake screen's circle and
//  stretches back (MOTION.md "A card grows into a screen").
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
    /// The card's other content fades out in place under the coral.
    static let veilIn = Animation.easeOut(duration: 0.12)
    /// The cream page fades in over Home around the card.
    static let pageIn = Animation.linear(duration: 0.2)
    /// On the way back the page and the coral fade out from 180 to 380 ms.
    static let veilOut = Animation.linear(duration: 0.2).delay(0.18)
    static let contentOut = Animation.linear(duration: 0.12)
    static let contentRise: CGFloat = 10
    /// The heading and the corner buttons, the shake dots, the tap button, Cancel.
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

    /// Board "A3 · Week fills in": a mark pops in every 55 ms from the left, today last at 620 ms.
    static func weekMarkDelay(at index: Int, of count: Int) -> Double {
        index == count - 1 ? 0.62 : Double(index) * 0.055
    }
    /// The garden's row rises in one step after today's mark (MOTION.md: 40 to 60 ms apart).
    static let gardenRowDelay = 0.68
    /// The ending holds before the way back.
    static let endingHold = Duration.milliseconds(2300)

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
    /// The page reaches past the screen, so nothing of Home shows at the edges while it
    /// wobbles with the circle (2 degrees and 5% around the circle's centre).
    static let pageOverrun: CGFloat = 80
}

/// The coral surface between the card's frame and the circle on the shake screen
/// (A3 · The circle). As a page it is the cream around the surface: the whole screen
/// with the surface left open, filled even-odd, so Home's card shows only under the coral.
struct ShakeSurfaceShape: Shape {
    var frame: CGRect
    var radius: CGFloat
    var isPage = false

    var animatableData: AnimatablePair<CGRect.AnimatableData, CGFloat> {
        get { AnimatablePair(frame.animatableData, radius) }
        set {
            frame.animatableData = newValue.first
            radius = newValue.second
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = isPage
            ? Path(rect.insetBy(dx: -ShakeMotion.pageOverrun, dy: -ShakeMotion.pageOverrun))
            : Path()
        // Continuous at the card's own radius, so it matches Home's card where the two meet;
        // circular past it, so the circle is round.
        let style: RoundedCornerStyle = radius > ShakeMotion.cardRadius + 0.5 ? .circular : .continuous
        path.addPath(Path(roundedRect: frame, cornerRadius: radius, style: style))
        return path
    }

    /// On the card, or grown into `circle`. Without a card it is the circle.
    static func resting(on card: CGRect?, grown: Bool, circle: CGRect, isPage: Bool = false) -> ShakeSurfaceShape {
        guard let card, !grown else {
            return ShakeSurfaceShape(frame: circle, radius: circle.width / 2, isPage: isPage)
        }
        return ShakeSurfaceShape(frame: card, radius: ShakeMotion.cardRadius, isPage: isPage)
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
