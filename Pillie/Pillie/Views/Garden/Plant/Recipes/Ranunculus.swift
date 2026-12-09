import Foundation

extension HeadKit {
    static let ranunculus = HeadKit(
        count: 12, petals: ["rnP1", "rnP2", "rnP3", "rnP1", "rnP2"], petalWidth: 0.5, centre: "rnHeart", centreRadius: 0.74,
        sepals: ["rnSepal"], sepalAngles: [-1.0, -0.35, 0.35, 1.0], sepalLength: 1, lift: 0.3, r0: 0.08, petalLength: 0.92,
        radius: 40, mass: 1
    )
}

extension PlantRecipe {
    static func ranunculus(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 154, start: .corm, sprout: .none, habit: .soft)
        let g = TubeColors(body: "#88a84c", light: "#b8cd82", shade: "#648436")
        func hd(_ st: RigChain, _ size: Double, _ bud: ClosedRange<Double>, _ opn: ClosedRange<Double>, _ tilt: Double) {
            b.head(on: st, kit: .ranunculus, size: size, bud: bud, opening: opn, tilt: tilt)
        }
        let s0 = b.stem(lengths: [0, 18, 62, 114, 146], lean: -0.03, curve: 0.08, w0: 5.2, w1: 3.8, f: 1.6, n: 6, kink: 0.08,
                        kb: 8e7, colors: g)
        hd(s0, 1.0, 2.2...3.0, 3.12...3.95, 0.1)
        let s1 = b.stem(lengths: [0, 0, 34, 88, 116], lean: 0.42, curve: 0.05, w0: 4.6, w1: 3.4, f: 1.7, dx: 5, n: 5,
                        kb: 8e7, colors: g)
        hd(s1, 0.86, 2.6...3.25, 3.35...4.0, 0.22)
        let s2 = b.stem(lengths: [0, 0, 26, 72, 98], lean: -0.48, curve: -0.05, w0: 4.4, w1: 3.2, f: 1.8, dx: -5, n: 5,
                        kb: 8e7, colors: g)
        hd(s2, 0.74, 2.9...3.5, 3.6...4.2, -0.2)
        let b3 = b.stem(lengths: [0, 0, 0, 16, 30], lean: 0.6, curve: -0.2, w0: 2.8, w1: 2.3, f: 2.2, n: 3, kb: 8e7,
                        colors: g, on: s0, at: 96)
        b.leaf(on: b3, "rnBud", at: .tip, side: 1, a0: 0.1, size: b.size("rnBud", length: 24), on: 2.9...3.6, n: 2,
               curl: 0.03)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ length: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 1.0, size: b.size(part, length: length), on: on,
                   z: z, curl: 0.28, f: 3)
        }
        lf(s0, "rnL1", 14, -1, 48, 1.1...2.0, z: -1)
        lf(s0, "rnL1", 26, 1, 50, 1.25...2.1, z: -1)
        lf(s0, "rnL2", 48, -1, 44, 1.7...2.6)
        lf(s0, "rnL1", 74, 1, 40, 2.1...3.0)
        lf(s0, "rnL2", 112, -1, 28, 2.6...3.3)
        lf(s1, "rnL1", 22, 1, 44, 1.6...2.5, z: -1)
        lf(s1, "rnL2", 52, -1, 38, 2.1...3.0)
        lf(s1, "rnL2", 84, 1, 28, 2.7...3.4)
        lf(s2, "rnL1", 18, -1, 42, 1.8...2.7, z: -1)
        lf(s2, "rnL2", 46, 1, 34, 2.4...3.1)
        return b
    }
}
