import Foundation

extension HeadKit {
    static let marigold = HeadKit(
        count: 13, petals: ["mgP1", "mgP2", "mgP3", "mgP2"], petalWidth: 0.3, centre: "mgPom", centreRadius: 0.64,
        sepals: ["mgBase"], sepalAngles: [0], sepalLength: 1.7, sepalsStay: true, lift: 0.95, r0: 0.24, petalLength: 0.6,
        radius: 34, mass: 0.9, jitter: 0.5
    )
}

extension PlantRecipe {
    @Sendable
    static func marigold(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 46, start: .needle, sprout: .narrow, habit: .soft)
        let g = TubeColors(body: "#6f9440", light: "#a3bd6c", shade: "#4f722c")
        let st = b.stem(lengths: [0, 22, 70, 118, 146], lean: 0.03, curve: -0.08, w0: 6, w1: 4.2, f: 1.5, kink: 0.1, colors: g)
        b.head(on: st, kit: .marigold, size: 1.08, bud: 2.2...3.0, opening: 3.1...3.9, tilt: 0.05)
        let b1 = b.stem(lengths: [0, 0, 8, 60, 92], lean: 0.75, curve: -0.5, w0: 4.4, w1: 3.4, f: 1.9, n: 4, kb: 5e7, colors: g,
                        on: st, at: 46)
        b.head(on: b1, kit: .marigold, size: 0.88, bud: 2.6...3.2, opening: 3.3...3.98, tilt: 0.2)
        let b2 = b.stem(lengths: [0, 0, 0, 48, 78], lean: -0.78, curve: 0.52, w0: 4.2, w1: 3.2, f: 2, n: 4, kb: 5e7, colors: g,
                        on: st, at: 66)
        b.head(on: b2, kit: .marigold, size: 0.8, bud: 2.8...3.4, opening: 3.45...4.0, tilt: -0.2)
        b.sprouts(on: st, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 1.0, size: b.size(part, length: len), on: on, z: z,
                   curl: 0.3, f: 3)
        }
        lf(st, "mgL1", 24, -1, 46, 1.05...1.9, z: -1)
        lf(st, "mgL2", 34, 1, 48, 1.2...2.1, z: -1)
        lf(st, "mgL1", 56, 1, 44, 1.6...2.5, z: -1)
        lf(st, "mgL2", 80, -1, 42, 1.9...2.8)
        lf(st, "mgL3", 104, 1, 34, 2.3...3.1)
        lf(st, "mgL3", 124, -1, 28, 2.6...3.3)
        lf(b1, "mgL2", 30, 1, 36, 2.6...3.3)
        lf(b1, "mgL3", 58, -1, 28, 2.9...3.5)
        lf(b2, "mgL1", 26, -1, 34, 2.8...3.4)
        lf(b2, "mgL3", 50, 1, 26, 3.0...3.6)
        return b
    }
}
