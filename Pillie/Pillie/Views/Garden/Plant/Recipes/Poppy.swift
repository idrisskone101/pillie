import Foundation

extension HeadKit {
    static let poppy = HeadKit(
        count: 5, petals: ["poP1", "poP2", "poP1", "poP2", "poP3"], petalWidth: 0.6, centre: "poCen", centreRadius: 0.27,
        sepals: ["sepalB"], sepalAngles: [-0.45, 0.45], lift: 0.25, r0: 0.05, petalLength: 1.02, mass: 0.6, jitter: 0.6,
        pod: "sdPod", podLength: 0.74
    )
}

extension PlantRecipe {
    @Sendable
    static func poppy(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 16, start: .seeds, sprout: .grass, habit: .soft)
        let g = TubeColors(body: "#8fa75a", light: "#bccb8c", shade: "#6c8540")
        func thin(_ lengths: [Double], lean: Double, curve: Double, f: Double, dx: Double = 0, arch: Double = 0,
                  w0: Double = 3.8, w1: Double = 3, lim: Double = 0.55) -> RigChain {
            b.stem(lengths: lengths, lean: lean, curve: curve, w0: w0, w1: w1, f: f, dx: dx, kink: 0.13, arch: arch, lim: lim,
                   kb: 1.3e8, colors: g)
        }
        let s0 = thin([0, 24, 58, 150, 198], lean: 0.06, curve: -0.14, f: 1.5)
        b.head(on: s0, kit: .poppy, size: 1, bud: 2.2...3.0, opening: 3.12...3.95, tilt: -0.12)
        let s1 = thin([0, 0, 0, 98, 154], lean: -0.36, curve: -0.08, f: 1.7, dx: -3)
        b.head(on: s1, kit: .poppy, size: 0.86, bud: 2.55...3.2, opening: 3.3...3.98, tilt: -0.2)
        let s2 = thin([0, 0, 0, 66, 112], lean: 0.34, curve: 0.12, f: 1.85, dx: 3)
        b.head(on: s2, kit: .poppy, size: 0.74, bud: 2.75...3.3, opening: 3.4...4.0, tilt: 0.18)
        let s3 = thin([0, 0, 0, 50, 90], lean: 0.14, curve: 0, f: 1.9, dx: 1, arch: 1.9, w0: 3.2, w1: 2.4, lim: 0.8)
        b.leaf(on: s3, "poBud", at: .tip, side: 1, a0: 0.15, size: b.size("poBud", length: 21), on: 2.6...3.3, n: 2, curl: 0.05)
        b.sprouts(on: s0, off: 1.4...2.0)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1, n: Int = 3) {
            b.leaf(on: s0, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: n,
                   curl: 0.3)
        }
        lf("poL1", 3, -1, -1.0, 82, 1.05...2.0, z: -1)
        lf("poL2", 3, 1, 0.92, 76, 1.15...2.1, z: -1)
        lf("poL1", 2, 1, 1.36, 60, 1.7...2.7, z: -1)
        lf("poL2", 2, -1, -1.4, 58, 1.8...2.8, z: -1)
        lf("poL3", 6, -1, -0.5, 44, 1.4...2.3)
        lf("poL3", 6, 1, 0.56, 40, 1.5...2.4)
        lf("poL3", 72, 1, 0.7, 26, 2.5...3.2, n: 2)
        lf("poL3", 104, -1, -0.66, 22, 2.8...3.5, n: 2)
        return b
    }
}
