import Foundation

extension PlantRecipe {
    @Sendable
    static func basil(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 40, start: .seeds, sprout: .round, habit: .tender)
        let g = TubeColors(body: "#9bb83c", light: "#c7d66a", shade: "#77962a")
        let st = b.stem(lengths: [0, 24, 82, 128, 160], lean: 0.02, curve: -0.06, w0: 6.2, w1: 4, f: 1.5, colors: g)
        let b1 = b.stem(lengths: [0, 0, 0, 48, 76], lean: 0.72, curve: -0.4, w0: 4.2, w1: 3.2, f: 1.9, n: 4, kb: 5e7, colors: g,
                        on: st, at: 50)
        let b2 = b.stem(lengths: [0, 0, 0, 40, 64], lean: -0.74, curve: 0.42, w0: 4, w1: 3, f: 2, n: 4, kb: 5e7, colors: g,
                        on: st, at: 78)
        b.sprouts(on: st, off: 1.4...2.0)
        func pair(_ s: RigChain, _ d: Double, _ left: String, _ right: String, _ len: Double, _ on: ClosedRange<Double>,
                  z: Double = 1) {
            b.pair(on: s, at: d, left, right, length: len, on: on, angle: 1.18, curl: 0.38, z: z)
        }
        func tuft(_ s: RigChain, _ len: Double, _ on: ClosedRange<Double>) {
            b.leaf(on: s, "baTuft", at: .tip, side: 1, a0: 0, size: b.size("baTuft", length: len), on: on, n: 2, curl: 0)
        }
        pair(st, 26, "baL1", "baL2", 40, 1.05...1.9, z: -1)
        pair(st, 52, "baL2", "baL1", 50, 1.3...2.2, z: -1)
        pair(st, 80, "baL3", "baL4", 46, 1.6...2.5)
        pair(st, 108, "baL4", "baL3", 40, 2.0...2.9)
        pair(st, 134, "baL5", "baL6", 30, 2.4...3.2)
        tuft(st, 17, 1.5...2.4)
        pair(b1, 28, "baL3", "baL4", 36, 2.7...3.3)
        pair(b1, 54, "baL5", "baL6", 26, 3.0...3.5)
        tuft(b1, 14, 2.8...3.4)
        pair(b2, 24, "baL4", "baL3", 32, 2.8...3.4)
        pair(b2, 46, "baL6", "baL5", 24, 3.1...3.6)
        tuft(b2, 13, 2.9...3.5)
        b.leaf(on: st, "baSpike", at: .tip, side: 1, a0: 0.04, size: b.size("baSpike", length: 34), on: 3.45...4.0, n: 3,
               curl: 0.1)
        return b
    }
}
