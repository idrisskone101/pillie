import Foundation

extension FruitKit {
    static let lemon = FruitKit(
        body: "lmBody", cap: nil, isBall: false, w0: 2, w1: 1.6, a0: 1.15, a1: 0.55,
        unripe: UnripeColor(id: "lm", lo: .init(r: 80, g: 150, b: 50), hi: .init(r: 200, g: 226, b: 130),
                            mid: .init(r: 190, g: 214, b: 70))
    )
}

extension PlantRecipe {
    static func lemon(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 208, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#a08a5a", light: "#c8b488", shade: "#72603a")
        let h = 172.0, lean = 0.03, leafLen = 46.0, flower = 21.0
        let st = b.stem(lengths: [0, 24, h * 0.48, h * 0.82, h], lean: lean, curve: -lean * 3, w0: 7.4, w1: 4.6, f: 1.3,
                        n: 7, kink: 0.12, colors: g)
        let b1 = b.stem(lengths: [0, 0, 10, h * 0.3, h * 0.46], lean: 0.72, curve: -0.26, w0: 4.8, w1: 3.6, f: 1.8,
                        n: 5, kb: 5e7, colors: g, on: st, at: h * 0.36)
        let b2 = b.stem(lengths: [0, 0, 0, h * 0.23, h * 0.37], lean: -0.74, curve: 0.3, w0: 4.4, w1: 3.4, f: 1.9,
                        n: 5, kb: 5e7, colors: g, on: st, at: h * 0.54)
        b.sprouts(on: st, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ at: RigChain.Anchor, _ side: Double, _ len: Double,
                _ on: ClosedRange<Double>, z: Double = 1, a0: Double? = nil) {
            b.leaf(on: s, part, at: at, side: side, a0: a0 ?? side * 1.02, size: b.size(part, length: len), on: on,
                   z: z, curl: 0.3, f: 3)
        }
        lf(st, "lmL1", .distance(h * 0.16), -1, leafLen, 1.1...2.0, z: -1)
        lf(st, "lmL2", .distance(h * 0.27), 1, leafLen * 1.04, 1.3...2.2, z: -1)
        lf(st, "lmL3", .distance(h * 0.44), -1, leafLen * 0.96, 1.7...2.6, z: -1)
        lf(st, "lmL2", .distance(h * 0.63), 1, leafLen * 0.9, 2.1...3.0)
        lf(st, "lmL1", .distance(h * 0.78), -1, leafLen * 0.82, 2.5...3.3)
        lf(st, "lmL4", .distance(h * 0.9), 1, leafLen * 0.62, 2.8...3.5)
        lf(st, "lmL4", .tip, -1, leafLen * 0.55, 1.6...2.5, a0: -0.3)
        lf(b1, "lmL3", .distance(h * 0.14), 1, leafLen * 0.8, 2.5...3.2)
        lf(b1, "lmL1", .distance(h * 0.27), -1, leafLen * 0.72, 2.8...3.4)
        lf(b1, "lmL4", .tip, 1, leafLen * 0.55, 2.9...3.5, a0: 0.2)
        lf(b2, "lmL2", .distance(h * 0.12), -1, leafLen * 0.74, 2.7...3.3)
        lf(b2, "lmL4", .tip, -1, leafLen * 0.5, 3.0...3.6, a0: -0.2)
        b.leaf(on: st, "lmFlower", at: .distance(h * 0.85), side: 1, a0: 0.9, size: b.size("lmFlower", length: flower),
               on: 2.4...3.0, off: 3.5...3.9, n: 2, curl: 0.2)
        b.leaf(on: b1, "lmFlower", at: .distance(h * 0.36), side: -1, a0: -0.8,
               size: b.size("lmFlower", length: flower * 0.92), on: 2.7...3.2, n: 2, curl: 0.2)
        b.leaf(on: b2, "lmBud", at: .distance(h * 0.3), side: 1, a0: 0.8, size: b.size("lmBud", length: flower * 0.72),
               on: 2.9...3.5, n: 2, curl: 0.1)
        let stems = [st, b1, b2]
        let fruit: [(si: Int, d: Double, side: Double, out: Double, len: Double, g0: Double, r0: Double)] = [
            (0, 0.5, 1, 12, 40, 2.6, 3.3), (0, 0.7, -1, 11, 36, 2.8, 3.45), (1, 0.22, 1, 10, 34, 2.9, 3.55),
            (2, 0.2, -1, 10, 32, 3.0, 3.6),
        ]
        for f in fruit {
            b.fruit(on: stems[f.si], kit: .lemon, at: h * f.d, side: f.side, out: f.out, length: f.len,
                    green: f.g0...(f.g0 + 0.7), ripe: f.r0...(f.r0 + 0.55))
        }
        return b
    }
}
