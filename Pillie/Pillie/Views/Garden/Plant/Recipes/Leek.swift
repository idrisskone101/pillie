import Foundation

extension PlantRecipe {
    static func leek(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 202, start: .seeds, sprout: .loop, habit: .bulb)
        let g = TubeColors(body: "#a8c878", light: "#d0e4a8", shade: "#7c9c50")
        let cr = b.stem(lengths: [0, 8, 8, 7, 7], lean: 0, curve: 0, w0: 7, w1: 6, f: 2.8, n: 3, kink: 0, colors: g)
        b.root = RigRoot(part: b.part("lkShaft"), length: 122, up: 66, on: 1.9...3.9)
        b.sprouts(on: cr, off: 1.5...2.2)
        func lf(_ part: String, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, off: ClosedRange<Double>? = nil,
                z: Double = -1, flip: Double? = nil) {
            let side = a0 < 0 ? -1.0 : 1.0
            b.leaf(on: cr, part, at: .distance(4), side: side, a0: a0, size: b.size(part, length: len), on: on, off: off,
                   z: z, n: 4, curl: 0.3, f: 3.4, flip: flip ?? side * 0.9)
        }
        lf("lkYoung", 0.04, 46, 0.9...1.6, off: 2.0...2.6, flip: 1)
        lf("lkL2", -0.34, 106, 1.3...2.6)
        lf("lkL2", 0.38, 100, 1.5...2.7)
        lf("lkL3", 0.76, 92, 2.0...3.0)
        lf("lkL6", -0.74, 88, 2.1...3.1)
        lf("lkL1", 0.04, 98, 1.8...2.9, z: 1, flip: 1)
        lf("lkL4", -0.16, 70, 2.5...3.3, z: 1)
        lf("lkL5", 0.2, 52, 2.8...3.6, z: 1)
        return b
    }
}
