import Foundation

extension PlantRecipe {
    @Sendable
    static func lettuce(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 58, start: .seeds, sprout: .tiny, habit: .tender)
        let cr = b.stem(lengths: [0, 18, 8, 8, 9], lean: 0, curve: 0, w0: 6, w1: 5, f: 2.6, n: 3, kink: 0,
                        colors: TubeColors(body: "#bcd27a", light: "#dbe6a8", shade: "#93b354"))
        b.sprouts(on: cr, off: 1.3...1.9)
        func lf(_ part: String, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, off: ClosedRange<Double>? = nil,
                z: Double = -1, n: Int = 3, curl: Double = 0.3) {
            b.leaf(on: cr, part, at: .distance(4), side: a0 < 0 ? -1 : 1, a0: a0, size: b.size(part, length: len * 1.08),
                   on: on, off: off, z: z, n: n, curl: curl, f: 4.6)
        }
        lf("leYoung", -0.5, 28, 1.05...1.7, off: 2.2...2.8)
        lf("leYoung", 0.5, 28, 1.1...1.8, off: 2.2...2.8)
        lf("leL2", -1.08, 50, 2.5...3.4)
        lf("leL3", 1.05, 50, 2.6...3.5)
        lf("leL1", -0.8, 62, 1.6...2.6)
        lf("leL2", 0.78, 64, 1.7...2.7)
        lf("leL3", -0.5, 68, 1.9...2.9)
        lf("leL1", 0.5, 66, 2.0...3.0)
        lf("leL4", -0.26, 64, 2.3...3.2, z: 1)
        lf("leL5", 0.26, 62, 2.4...3.3, z: 1)
        lf("leHeart", 0, 52, 2.7...3.7, z: 1, n: 2, curl: 0)
        lf("leL6", -0.14, 42, 2.9...3.8, z: 1)
        lf("leL6", 0.16, 40, 3.0...3.9, z: 1)
        return b
    }
}
