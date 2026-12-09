import Foundation

extension HeadKit {
    static let dahlia = HeadKit(
        count: 18, petals: ["daP1", "daP2", "daP3", "daP1", "daP2"], petalWidth: 0.2, centre: "daDisc", centreRadius: 0.52,
        sepals: ["daBud"], sepalAngles: [-1.0, -0.5, 0, 0.5, 1.0], lift: 0.3, r0: 0.2, petalLength: 0.84, radius: 42,
        mass: 1.1
    )
}

extension PlantRecipe {
    static func dahlia(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 91, start: .tuber, sprout: .none, habit: .soft)
        let g = TubeColors(body: "#7a9a46", light: "#aac27a", shade: "#56762e")
        let st = b.stem(lengths: [0, 22, 80, 138, 172], lean: 0.02, curve: -0.06, w0: 6.6, w1: 4.6, f: 1.4, kink: 0.06, colors: g)
        b.head(on: st, kit: .dahlia, size: 1.1, bud: 2.2...3.0, opening: 3.1...3.9, tilt: 0.1)
        let b1 = b.stem(lengths: [0, 0, 0, 56, 92], lean: -0.62, curve: 0.42, w0: 4.4, w1: 3.4, f: 1.9, n: 4, kb: 5e7,
                        colors: g, on: st, at: 70)
        b.head(on: b1, kit: .dahlia, size: 0.84, bud: 2.7...3.3, opening: 3.4...4.0, tilt: -0.2)
        let b2 = b.stem(lengths: [0, 0, 0, 40, 68], lean: 0.64, curve: -0.44, w0: 4.2, w1: 3.2, f: 2, n: 4, kb: 5e7,
                        colors: g, on: st, at: 98)
        b.head(on: b2, kit: .dahlia, size: 0.72, bud: 2.9...3.5, opening: 3.5...4.05, tilt: 0.2)
        b.sprouts(on: st, off: 1.4...2.0)
        func pair(_ s: RigChain, _ d: Double, _ left: String, _ right: String, _ len: Double, _ on: ClosedRange<Double>,
                  z: Double = 1) {
            b.pair(on: s, at: d, left, right, length: len, on: on, angle: 1.05, curl: 0.3, z: z)
        }
        pair(st, 30, "daL1", "daL1", 50, 1.05...1.9, z: -1)
        pair(st, 60, "daL1", "daL2", 54, 1.35...2.2, z: -1)
        pair(st, 92, "daL2", "daL1", 46, 1.8...2.7)
        pair(st, 124, "daL2", "daL2", 36, 2.3...3.1)
        pair(st, 150, "daL2", "daL2", 26, 2.7...3.4)
        pair(b1, 36, "daL2", "daL2", 28, 2.9...3.5)
        pair(b2, 26, "daL2", "daL2", 24, 3.0...3.6)
        return b
    }
}
