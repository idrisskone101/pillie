import Foundation

extension HeadKit {
    static let cornflower = HeadKit(
        count: 12, petals: ["cfP1", "cfP2", "cfP3", "cfP2"], petalWidth: 0.26, centre: "cfDisc", centreRadius: 0.44,
        sepals: ["cfBase"], sepalAngles: [0], sepalLength: 1.9, sepalsStay: true, lift: 0.8, r0: 0.2, petalLength: 0.72,
        radius: 34, mass: 0.7, jitter: 0.5
    )
}

extension PlantRecipe {
    static func cornflower(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 103, start: .needle, sprout: .narrow, habit: .soft)
        let g = TubeColors(body: "#8cab6a", light: "#bcd09a", shade: "#66854a")
        let s0 = b.stem(lengths: [0, 24, 84, 160, 200], lean: -0.04, curve: 0.1, w0: 4.2, w1: 2.8, f: 1.4, n: 7, kink: 0.1,
                        kb: 1.5e8, colors: g)
        b.head(on: s0, kit: .cornflower, size: 1.1, bud: 2.3...3.0, opening: 3.12...3.95, tilt: 0.1)
        let b1 = b.stem(lengths: [0, 0, 0, 70, 108], lean: -0.5, curve: 0.3, w0: 3.2, w1: 2.4, f: 1.8, n: 5, kink: 0.1,
                        kb: 1.5e8, colors: g, on: s0, at: 80)
        b.head(on: b1, kit: .cornflower, size: 0.9, bud: 2.6...3.2, opening: 3.3...3.98, tilt: -0.15)
        let b2 = b.stem(lengths: [0, 0, 0, 48, 80], lean: 0.55, curve: -0.32, w0: 3, w1: 2.3, f: 1.9, n: 5, kink: 0.1,
                        kb: 1.5e8, colors: g, on: s0, at: 112)
        b.head(on: b2, kit: .cornflower, size: 0.78, bud: 2.8...3.4, opening: 3.45...4.0, tilt: 0.2)
        b.sprouts(on: s0, off: 1.4...2.0)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 0.8, size: b.size(part, length: len), on: on, z: z,
                   n: 3, curl: 0.3, f: 3.2)
        }
        lf(s0, "cfL1", 22, -1, 58, 1.05...2.0, z: -1)
        lf(s0, "cfL2", 38, 1, 56, 1.2...2.1, z: -1)
        lf(s0, "cfL1", 62, -1, 52, 1.6...2.5)
        lf(s0, "cfL2", 92, 1, 46, 1.9...2.8)
        lf(s0, "cfL3", 128, -1, 34, 2.3...3.1)
        lf(s0, "cfL3", 158, 1, 28, 2.6...3.3)
        lf(b1, "cfL3", 36, -1, 30, 2.8...3.4)
        lf(b1, "cfL3", 70, 1, 24, 3.0...3.6)
        lf(b2, "cfL3", 30, 1, 26, 3.0...3.6)
        return b
    }
}
