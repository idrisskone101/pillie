// CoreGraphics' CGVector, which Foundation on Linux lacks, for GardenFingerSpeed.swift.
#if !canImport(CoreGraphics)
import Foundation

struct CGVector: Equatable {
    var dx: CGFloat
    var dy: CGFloat

    static let zero = CGVector(dx: 0, dy: 0)
}
#endif
