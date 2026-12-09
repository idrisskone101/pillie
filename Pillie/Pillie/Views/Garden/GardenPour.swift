import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// The can in her hand. `point` is her fingertip in the scene, and the water comes down on it:
/// the can hangs above and to the right so the rose is over the finger.
struct PouringCan: Equatable {
    var point: CGPoint
    /// How fast the finger carries it, in scene points a second.
    var velocity = Vec2.zero
    var held: TimeInterval = 0
    var tilt: Double = 0
    var tiltVelocity: Double = 0
    var owed: Double = 0
    let hasWater: Bool
    let width: CGFloat
    /// The shelf the water is for. It falls in front of the others.
    var shelf = 0

    var size: CGSize { CGSize(width: width, height: width * 230 / 349) }
    /// The pouring numbers were tuned for a can 132 wide.
    var scale: CGFloat { width / 132 }

    var center: CGPoint {
        let rose = Self.turned(Self.roseHoles[1], in: size, by: Self.lean)
        return CGPoint(x: point.x - rose.x + Self.drift * scale, y: point.y - Self.lift * scale - size.height / 2)
    }

    var isPouring: Bool { hasWater && tilt < -0.3 }

    /// A point on the can picture, given as a share of its width and height.
    func point(atShare share: CGPoint) -> CGPoint {
        let turned = Self.turned(share, in: size, by: tilt)
        return CGPoint(x: center.x + turned.x, y: center.y + turned.y)
    }

    /// One frame in the hand: the can leans over, and once it has, 64 drops a second leave the rose.
    mutating func pour(_ dt: TimeInterval, into water: GardenWater, using random: inout some RandomNumberGenerator) {
        held += dt
        let lean = hasWater ? Self.lean : -0.16
        let target = lean * ramp(held, 0, 0.2) + clamp(velocity.x * 0.0005, -0.18, 0.18)
        tiltVelocity += (180 * (target - tilt) - 17 * tiltVelocity) * dt
        tilt += tiltVelocity * dt
        guard isPouring else { return }
        let size = Double(scale)
        owed += dt * 64
        while owed > 1 {
            owed -= 1
            let hole = Int.random(in: Self.roseHoles.indices, using: &random)
            let mouth = point(atShare: Self.roseHoles[hole])
            water.emit(
                at: Vec2(x: Double(mouth.x) + Double.random(in: -0.75...0.75, using: &random), y: Double(mouth.y)),
                velocity: Vec2(
                    x: (-52 + Double(hole) * 7 + Double.random(in: -4.5...4.5, using: &random)) * size + velocity.x * 0.3,
                    y: (78 + Double(hole) * 6 + Double.random(in: 0...26, using: &random)) * size + velocity.y * 0.2
                ),
                radius: (1.9 + Double.random(in: 0...1.1, using: &random)) * 0.8,
                shelf: shelf
            )
        }
    }

    /// How far the can leans to pour.
    private static let lean = -0.52
    /// How far the can's foot rides above the finger, on a can 132 wide. High enough that the rose
    /// clears the soil of a pot whose board the finger is just under.
    private static let lift: CGFloat = 64
    /// The stream leaves the rose heading left and lands about this far left of it, on a can 132 wide.
    private static let drift: CGFloat = 12

    private static let roseHoles: [CGPoint] = [
        CGPoint(x: 0.07, y: 0.14), CGPoint(x: 0.105, y: 0.20), CGPoint(x: 0.14, y: 0.26),
        CGPoint(x: 0.085, y: 0.25), CGPoint(x: 0.13, y: 0.16),
    ]

    /// A share of the can picture as an offset from its centre, with the can turned by `tilt`.
    private static func turned(_ share: CGPoint, in size: CGSize, by tilt: Double) -> CGPoint {
        let x = (share.x - 0.5) * size.width, y = (share.y - 0.5) * size.height
        return CGPoint(x: x * cos(tilt) - y * sin(tilt), y: x * sin(tilt) + y * cos(tilt))
    }
}
