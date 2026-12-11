import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// How fast a finger goes as it lifts, from where it was over the last tenth of a second up to
/// the moment it lifts. A finger that stopped before it lifted is not a flick.
struct GardenFingerSpeed {
    static let window: TimeInterval = 0.1

    private var samples: [(point: CGPoint, time: TimeInterval)] = []

    mutating func add(_ point: CGPoint, at time: TimeInterval) {
        samples.removeAll { time - $0.time > Self.window }
        samples.append((point, time))
    }

    mutating func reset() {
        samples.removeAll()
    }

    func velocity(at time: TimeInterval) -> CGVector {
        let recent = samples.filter { time - $0.time <= Self.window }
        guard let first = recent.first, let last = recent.last, time > first.time else { return .zero }
        let elapsed = CGFloat(time - first.time)
        return CGVector(dx: (last.point.x - first.point.x) / elapsed, dy: (last.point.y - first.point.y) / elapsed)
    }
}
