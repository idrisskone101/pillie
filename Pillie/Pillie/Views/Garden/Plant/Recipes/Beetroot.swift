import Foundation

extension PlantRecipe {
    static func beetroot(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 127, start: .seeds, sprout: .narrow, habit: .tender)
        let cr = b.stem(lengths: [0, 20, 10, 9, 9], lean: 0, curve: 0, w0: 5.5, w1: 4.6, f: 2.6, n: 3, kink: 0,
                        colors: TubeColors(body: "#c23a6e", light: "#e07a9c", shade: "#8e2048"))
        b.root = RigRoot(part: b.part("beRoot"), length: 76, up: 48, on: 2.5...3.9)
        b.sprouts(on: cr, off: 1.5...2.2)
        func lf(_ part: String, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, off: ClosedRange<Double>? = nil,
                z: Double = -1) {
            b.leaf(on: cr, part, at: .distance(5), side: a0 < 0 ? -1 : 1, a0: a0, size: b.size(part, length: len), on: on,
                   off: off, z: z, n: 3, curl: 0.3, f: 4)
        }
        lf("beYoung", -0.3, 30, 1.4...2.0, off: 2.6...3.2)
        lf("beL3", -1.0, 66, 2.2...3.1)
        lf("beL1", 1.0, 72, 2.3...3.2)
        lf("beL1", -0.5, 88, 1.5...2.6)
        lf("beL2", 0.46, 92, 1.6...2.7)
        lf("beL2", -0.08, 98, 2.5...3.4, z: 1)
        lf("beL4", 0.76, 64, 2.8...3.6, z: 1)
        lf("beL5", -0.74, 62, 3.0...3.7, z: 1)
        lf("beL6", 0.2, 48, 3.1...3.8, z: 1)
        return b
    }
}
