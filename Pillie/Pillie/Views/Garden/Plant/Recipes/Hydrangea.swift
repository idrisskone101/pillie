import Foundation

extension HeadKit {
    static let hydrangea = HeadKit(
        count: 11, petals: ["hdF1", "hdF2", "hdF3", "hdF1", "hdF2"], petalWidth: 0.3, centre: "hdPom", centreRadius: 0.8,
        sepals: ["hdBud"], sepalAngles: [0], sepalLength: 1.3, sepalsStay: true, lift: 0.62, r0: 0.74, petalLength: 0.32,
        radius: 44, mass: 1.2, jitter: 0.3, keep: 2
    )
}

extension PlantRecipe {
    static func hydrangea(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 112, start: .plug, sprout: .none, habit: .shrub)
        let g = TubeColors(body: "#8a9a58", light: "#b6c488", shade: "#66763c")
        let s0 = b.stem(lengths: [0, 30, 70, 112, 138], lean: 0.03, curve: -0.06, w0: 6.6, w1: 4.8, f: 1.5, kink: 0.1, kb: 6e7,
                        colors: g)
        b.head(on: s0, kit: .hydrangea, size: 1.06, bud: 2.2...3.0, opening: 3.1...3.95, tilt: 0.08)
        let s1 = b.stem(lengths: [0, 0, 44, 86, 110], lean: -0.5, curve: -0.04, w0: 5.4, w1: 4, f: 1.7, dx: -5, n: 5, kb: 6e7,
                        colors: g)
        b.head(on: s1, kit: .hydrangea, size: 0.9, bud: 2.5...3.2, opening: 3.3...4.0, tilt: -0.2)
        let s2 = b.stem(lengths: [0, 0, 40, 80, 104], lean: 0.54, curve: 0.04, w0: 5.2, w1: 3.8, f: 1.8, dx: 5, n: 5, kb: 6e7,
                        colors: g)
        b.head(on: s2, kit: .hydrangea, size: 0.84, bud: 2.7...3.3, opening: 3.4...4.05, tilt: 0.22)
        func pair(_ s: RigChain, _ d: Double, _ left: String, _ right: String, _ len: Double, _ on: ClosedRange<Double>,
                  z: Double = 1) {
            b.pair(on: s, at: d, left, right, length: len, on: on, angle: 1.08, curl: 0.3, z: z)
        }
        pair(s0, 26, "hdL1", "hdL2", 46, 0.5...1.4, z: -1)
        pair(s0, 56, "hdL2", "hdL1", 54, 1.2...2.1, z: -1)
        pair(s0, 86, "hdL1", "hdL2", 50, 1.7...2.6)
        pair(s0, 114, "hdL3", "hdL3", 34, 2.2...3.0)
        pair(s1, 34, "hdL2", "hdL1", 48, 1.6...2.5, z: -1)
        pair(s1, 64, "hdL1", "hdL2", 42, 2.1...2.9)
        pair(s1, 90, "hdL3", "hdL3", 30, 2.5...3.2)
        pair(s2, 30, "hdL1", "hdL2", 46, 1.7...2.6, z: -1)
        pair(s2, 60, "hdL2", "hdL1", 40, 2.2...3.0)
        pair(s2, 86, "hdL3", "hdL3", 28, 2.6...3.3)
        return b
    }
}
