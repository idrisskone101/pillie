import Foundation

extension PlantRecipe {
    @Sendable
    static func radish(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 61, start: .seeds, sprout: .heart, habit: .tender)
        let cr = b.stem(lengths: [0, 20, 10, 9, 9], lean: 0, curve: 0, w0: 5.5, w1: 4.6, f: 2.6, n: 3, kink: 0,
                        colors: TubeColors(body: "#b8cf70", light: "#d8e4a0", shade: "#8fae4c"))
        b.root = RigRoot(part: b.part("raRoot"), length: 58, up: 38, on: 2.5...3.9)
        b.sprouts(on: cr, off: 1.5...2.2)
        func lf(_ part: String, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, off: ClosedRange<Double>? = nil,
                z: Double = -1) {
            b.leaf(on: cr, part, at: .distance(5), side: a0 < 0 ? -1 : 1, a0: a0, size: b.size(part, length: len * 1.12),
                   on: on, off: off, z: z, n: 3, curl: 0.3, f: 4.2)
        }
        lf("raL4", -0.3, 30, 1.4...2.0, off: 2.6...3.2)
        lf("raL3", -1.0, 58, 2.2...3.1)
        lf("raL1", 1.0, 62, 2.3...3.2)
        lf("raL1", -0.5, 74, 1.8...2.8)
        lf("raL2", 0.46, 78, 1.9...2.9)
        lf("raL2", -0.08, 84, 2.5...3.4, z: 1)
        lf("raL3", 0.78, 50, 2.8...3.6, z: 1)
        lf("raL4", -0.75, 36, 3.0...3.7, z: 1)
        return b
    }
}
