import Foundation

extension HeadKit {
    static let anemone = HeadKit(
        count: 7, petals: ["anP1", "anP2", "anP3", "anP1", "anP2"], petalWidth: 0.56, centre: "anEye", centreRadius: 0.42,
        sepals: ["anRuff"], sepalAngles: [-0.9, 0, 0.9], sepalLength: 1.1, lift: 0.22, r0: 0.06, petalLength: 1, radius: 40,
        mass: 0.7, jitter: 0.4
    )
}

extension PlantRecipe {
    static func anemone(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 157, start: .corm, sprout: .none, habit: .soft)
        let g = TubeColors(body: "#86a850", light: "#b6cd86", shade: "#62843a")
        func hd(_ st: RigChain, _ size: Double, _ bud: ClosedRange<Double>, _ opn: ClosedRange<Double>, _ tilt: Double) {
            b.head(on: st, kit: .anemone, size: size, bud: bud, opening: opn, tilt: tilt)
        }
        let s0 = b.stem(lengths: [0, 14, 50, 104, 134], lean: 0.03, curve: -0.07, w0: 4.2, w1: 3, f: 1.6, n: 6, kink: 0.08,
                        kb: 1.2e8, colors: g)
        hd(s0, 1.04, 2.2...3.0, 3.1...3.95, 0.1)
        let s1 = b.stem(lengths: [0, 0, 26, 80, 108], lean: -0.44, curve: -0.05, w0: 3.8, w1: 2.8, f: 1.7, dx: -4, n: 5,
                        kb: 1.2e8, colors: g)
        hd(s1, 0.9, 2.5...3.2, 3.3...4.0, -0.2)
        let s2 = b.stem(lengths: [0, 0, 20, 68, 92], lean: 0.5, curve: 0.05, w0: 3.6, w1: 2.6, f: 1.8, dx: 4, n: 5,
                        kb: 1.2e8, colors: g)
        hd(s2, 0.8, 2.8...3.4, 3.5...4.1, 0.24)
        let s3 = b.stem(lengths: [0, 0, 0, 38, 64], lean: 0.16, curve: 0.2, w0: 3, w1: 2.4, f: 2, dx: 2, n: 4, kb: 1.2e8,
                        colors: g)
        b.leaf(on: s3, "anBud", at: .tip, side: 1, a0: 0.5, size: b.size("anBud", length: 30), on: 3.0...3.7, n: 2,
               curl: 0.05)
        func pad(_ a0: Double, _ length: Double, _ part: String, _ len: Double, _ on: ClosedRange<Double>, z: Double = 1) {
            let side = a0 < 0 ? -1.0 : 1.0
            let r = b.rachis(on: s0, at: .distance(5), side: side, a0: a0, length: length, on: on, z: z, w0: 2.2, w1: 1.6,
                             f: 3, colors: g)
            b.leaf(on: r, part, at: .tip, side: side, a0: side * 0.3, size: b.size(part, length: len),
                   on: (on.lowerBound + 0.1)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.14, f: 3.2)
        }
        pad(-0.5, 40, "anL1", 46, 1.1...2.0, z: -1)
        pad(0.55, 44, "anL1", 48, 1.2...2.1, z: -1)
        pad(-1.0, 34, "anL2", 42, 1.5...2.4, z: -1)
        pad(1.02, 36, "anL2", 42, 1.6...2.5, z: -1)
        pad(-0.1, 54, "anL1", 44, 1.9...2.8, z: -1)
        pad(1.35, 30, "anL2", 34, 2.3...3.1)
        pad(-1.36, 30, "anL2", 34, 2.4...3.2)
        return b
    }
}
