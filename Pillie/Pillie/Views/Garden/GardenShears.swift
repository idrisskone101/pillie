import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The shears in her hand, in scene points. The blades meet at `blade`, which rides above the
/// finger so the finger does not hide it.
struct GardenShears: Equatable {
    private(set) var blade: CGPoint
    /// Follows the blade on a leash `leash` long, so the line from it to the blade is the way
    /// the blade has been going lately, however slowly.
    private var trail: CGPoint
    private let leash: CGFloat
    /// The blade's sideways speed in scene points a second. It tilts the shears and throws a cut
    /// piece the way the blade went.
    var swipe: CGFloat = 0
    /// Cuts made in this hold. Each one squeezes the blades.
    var snips = 0

    /// Above the soil, a cut this low is at the soil. The rig never cuts a stem lower than 5 of
    /// its units, so a blade here is not trimming anything.
    static let soilBand: CGFloat = 12
    /// Below the soil, the share of the pot's width a blade can pass through the pot and still
    /// count, so a finger can hit the soil on the wall too.
    static let intoPot: CGFloat = 0.2
    static let leashOnScreen: CGFloat = 24
    /// A sweep has gone this many times further sideways than up or down over the leash.
    static let sweepSlant: CGFloat = 2

    /// `leash` is how much of the blade's path says which way it is going: about a fingertip on screen.
    init(blade: CGPoint, leash: CGFloat) {
        self.blade = blade
        self.leash = leash
        trail = blade
    }

    mutating func move(to point: CGPoint) {
        blade = point
        let dx = blade.x - trail.x, dy = blade.y - trail.y
        let length = (dx * dx + dy * dy).squareRoot()
        guard length > leash else { return }
        trail = CGPoint(x: blade.x - dx / length * leash, y: blade.y - dy / length * leash)
    }

    /// The blade has been going sideways on purpose: a full leash of travel, far flatter than
    /// it is steep. One sideways wobble in a lift out of the tray is not a sweep.
    var isSweeping: Bool {
        let dx = abs(blade.x - trail.x), dy = abs(blade.y - trail.y)
        return dx * dx + dy * dy >= leash * leash * 0.98 && dx >= Self.sweepSlant * dy
    }

    /// The blade's move from `a` to `b` crosses a pot at the soil: it goes more sideways than up or
    /// down, and crosses the line through the soil point just above or below it. It cuts there
    /// only when the stroke is also a sweep. `plantScale` is the pot's rig units in scene points.
    static func cutsAtSoil(from a: CGPoint, to b: CGPoint, soil: CGPoint, plantScale: CGFloat, potWidth: CGFloat) -> Bool {
        let dx = b.x - a.x, dy = b.y - a.y
        guard dx != 0, abs(dx) >= abs(dy) else { return false }
        let t = (soil.x - a.x) / dx
        guard t >= 0, t <= 1 else { return false }
        let y = a.y + dy * t
        return y >= soil.y - soilBand * plantScale && y <= soil.y + intoPot * potWidth
    }
}

/// What one move of the blade did.
enum GardenCut: Equatable {
    /// A leaf or a stem was cut and fell. It grows back with the next watering.
    case trimmed(pot: Int)
    /// The blade went through the plant at the soil. Whether that clears the pot is the screen's call.
    case atSoil(pot: Int)
}
