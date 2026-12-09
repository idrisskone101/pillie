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

    /// Above the soil, the base of the plant in rig units, three quarters of the way up to the
    /// pot's rim (31). A blade here cuts at the soil or not at all, so it never leaves a stump.
    /// The lowest leaves of basil, cosmos, cucumber and sunflower start at 24 or higher. Leaves
    /// that rise from the soil are trimmed above it.
    static let soilBand: CGFloat = 24
    /// Below the soil, the share of the pot's width a blade can pass through the pot and still
    /// count, so a finger can hit the soil on the wall too.
    static let intoPot: CGFloat = 0.2
    static let leashOnScreen: CGFloat = 24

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

    /// The blade has been going sideways on purpose: a full leash of travel, more sideways than
    /// up or down. One sideways wobble in a lift out of the tray is not a sweep.
    var isSweeping: Bool {
        let dx = abs(blade.x - trail.x), dy = abs(blade.y - trail.y)
        return dx * dx + dy * dy >= leash * leash * 0.98 && dx >= dy
    }

    /// What the blade's move from `a` to `b` does to one pot. A sweep across the base of the plant
    /// cuts it at the soil. Anything else in the base cuts nothing, and only the part of the move
    /// above it can trim. Nil when no part of the move is above the base.
    static func stroke(from a: CGPoint, to b: CGPoint, sweeps: Bool, soil: CGPoint, plantScale: CGFloat, potWidth: CGFloat) -> Stroke? {
        if sweeps, cutsAtSoil(from: a, to: b, soil: soil, plantScale: plantScale, potWidth: potWidth) { return .atSoil }
        let top = soil.y - soilBand * plantScale
        switch (a.y < top, b.y < top) {
        case (true, true): return .trims(from: a, to: b)
        case (false, false): return nil
        case (true, false): return .trims(from: a, to: point(on: a, b, atY: top))
        case (false, true): return .trims(from: point(on: a, b, atY: top), to: b)
        }
    }

    /// What `stroke` found.
    enum Stroke: Equatable {
        case atSoil
        /// The part of the move above the base of the plant, which may cut a leaf or a stem.
        case trims(from: CGPoint, to: CGPoint)
    }

    /// The dashed line drawn across the base of a plant while the shears are up: the middle of the
    /// band a sweep cuts at the soil, wider than the pot so its ends show past the leaves.
    static func cutLine(soil: CGPoint, plantScale: CGFloat, potWidth: CGFloat) -> (from: CGPoint, to: CGPoint) {
        let y = soil.y - soilBand * plantScale / 2, half = potWidth * 0.6
        return (CGPoint(x: soil.x - half, y: y), CGPoint(x: soil.x + half, y: y))
    }

    private static func point(on a: CGPoint, _ b: CGPoint, atY y: CGFloat) -> CGPoint {
        CGPoint(x: a.x + (b.x - a.x) * (y - a.y) / (b.y - a.y), y: y)
    }

    /// The blade's move from `a` to `b` crosses a pot at the soil: it goes more sideways than up or
    /// down, and crosses the line through the soil point in the base of the plant or just below
    /// it. `plantScale` is the pot's rig units in scene points.
    private static func cutsAtSoil(from a: CGPoint, to b: CGPoint, soil: CGPoint, plantScale: CGFloat, potWidth: CGFloat) -> Bool {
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
