import Foundation

extension PlantRecipe {
    @Sendable
    static func onion(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 64, start: .set, sprout: .none, habit: .bulb)
        let g = TubeColors(body: "#6f9f6a", light: "#a5c79a", shade: "#4d7c50")
        let cr = b.stem(lengths: [0, 8, 10, 10, 10], lean: 0, curve: 0, w0: 7, w1: 6, f: 2.8, n: 3, kink: 0, colors: g)
        b.root = RigRoot(part: b.part("onBulb"), length: 70, up: 50, on: 2.3...3.8)
        func lf(_ part: String, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>, z: Double = -1, flops: Bool = true) {
            let side: Double = a0 < 0 ? -1 : 1
            b.leaf(on: cr, part, at: .distance(6), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: 4,
                   curl: 0.14, f: 3.4, flip: side * 1.0, flop: flops ? .init(over: 3.55...4.0, lean: 0.5, curl: 0.9) : nil)
        }
        lf("onL3", 0.05, 84, 0.45...1.6, flops: false)
        lf("onL1", -0.16, 132, 1.2...2.5)
        lf("onL2", 0.3, 124, 1.4...2.7)
        lf("onL1", 0.1, 140, 1.9...3.0, z: 1, flops: false)
        lf("onL2", -0.42, 112, 2.1...3.1)
        lf("onL3", 0.56, 92, 2.4...3.3)
        lf("onL3", -0.66, 80, 2.7...3.5, z: 1)
        return b
    }
}
