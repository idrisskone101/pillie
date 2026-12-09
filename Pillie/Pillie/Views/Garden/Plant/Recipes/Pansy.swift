import Foundation

extension HeadKit {
    static let pansy = HeadKit(
        count: 5, petals: ["paUp", "paUp", "paSide", "paSide", "paLow"], petalWidth: 0.52, centre: "paEye", centreRadius: 0.13,
        sepals: ["paSepal"], sepalAngles: [-0.9, 0, 0.9], lift: 0.12, r0: 0.02, petalLength: 0.9, radius: 27, mass: 0.5,
        jitter: 0.25, keep: 3,
        placed: [.init(phi: -0.52, front: false, flip: 1, width: 1), .init(phi: 0.52, front: false, flip: -1, width: 1),
                 .init(phi: -1.8, front: false, flip: 1, width: 0.92), .init(phi: 1.8, front: false, flip: -1, width: 0.92),
                 .init(phi: 3.1416, front: true, flip: 1, width: 1.12)]
    )
}

extension PlantRecipe {
    @Sendable
    static func pansy(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 55, start: .seeds, sprout: .tiny, habit: .mound)
        let g = TubeColors(body: "#6f9a45", light: "#a6c47a", shade: "#4e7530")
        func stalk(_ lean: Double, _ h: Double, _ dx: Double, _ late: Double, _ size: Double, _ tilt: Double) -> RigChain {
            let st = b.stem(lengths: late != 0 ? [0, 0, h * 0.25, h * 0.7, h] : [0, 20, h * 0.4, h * 0.78, h], lean: lean,
                            curve: lean * 0.4, w0: 3.4, w1: 2.4, f: 1.9, dx: dx, n: 4, kink: 0.1, kb: 1.6e8, colors: g)
            b.head(on: st, kit: .pansy, size: size, bud: (2.2 + late)...(2.9 + late), opening: (3.0 + late)...(3.8 + late),
                   tilt: tilt)
            return st
        }
        let s0 = stalk(0.02, 80, 0, 0, 1.12, 0.05), s1 = stalk(-0.42, 66, -5, 0.1, 1, -0.15)
        let s2 = stalk(0.45, 62, 5, 0.14, 0.96, 0.15), s3 = stalk(-0.85, 46, -8, 0.2, 0.86, -0.25)
        let s4 = stalk(0.88, 44, 8, 0.24, 0.84, 0.25)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ s: RigChain, _ part: String, _ d: Double, _ side: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = 1) {
            b.leaf(on: s, part, at: .distance(d), side: side, a0: side * 1.15, size: b.size(part, length: len), on: on, z: z,
                   curl: 0.3, f: 3.2)
        }
        lf(s0, "paL1", 8, -1, 30, 1.05...1.9, z: -1)
        lf(s0, "paL2", 10, 1, 32, 1.15...2.0, z: -1)
        lf(s0, "paL3", 30, -1, 22, 1.8...2.6)
        lf(s0, "paL3", 44, 1, 20, 2.2...3.0)
        lf(s1, "paL2", 8, -1, 30, 1.5...2.4, z: -1)
        lf(s1, "paL3", 30, 1, 20, 2.3...3.0)
        lf(s2, "paL1", 8, 1, 30, 1.6...2.5, z: -1)
        lf(s2, "paL3", 28, -1, 20, 2.4...3.1)
        lf(s3, "paL1", 6, -1, 28, 1.9...2.7, z: -1)
        lf(s3, "paL3", 22, 1, 18, 2.6...3.2)
        lf(s4, "paL2", 6, 1, 28, 2.0...2.8, z: -1)
        lf(s4, "paL3", 22, -1, 18, 2.7...3.3)
        return b
    }
}
