import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The shears in her hand, in scene points. The blades meet at `blade`, which rides above the
/// finger so the finger does not hide it.
struct GardenShears: Equatable {
    var blade: CGPoint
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
    static let intoPot: CGFloat = 0.4

    /// The blade's move from `a` to `b` cuts at the soil of a pot: it goes more sideways than up or
    /// down, and crosses the line through the soil point just above or below it. Lifting the
    /// shears up through a pot never counts. `plantScale` is the pot's rig units in scene points.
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
