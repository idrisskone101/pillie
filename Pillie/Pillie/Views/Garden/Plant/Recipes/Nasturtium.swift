import Foundation

extension HeadKit {
    static let nasturtium = HeadKit(
        count: 5, petals: ["naP1", "naP2", "naP3", "naP1", "naP2"], petalWidth: 0.5, centre: "naEye", centreRadius: 0.3,
        sepals: ["naSepal"], sepalAngles: [-0.8, 0, 0.8], lift: 0.15, r0: 0.04, petalLength: 0.95, radius: 23, mass: 0.5,
        jitter: 0.4, keep: 1
    )
}

extension PlantRecipe {
    static func nasturtium(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 106, start: .pea, sprout: .round, habit: .tender)
        let g = TubeColors(body: "#93b85a", light: "#c0d68e", shade: "#6c9040")
        let cr = b.stem(lengths: [0, 22, 14, 13, 13], lean: 0, curve: 0, w0: 5.6, w1: 4.8, f: 2.6, n: 3, kink: 0, colors: g)
        b.sprouts(on: cr, off: 1.3...1.9)
        func pad(_ a0: Double, _ length: Double, _ part: String, _ len: Double, _ on: ClosedRange<Double>, z: Double = 1) {
            let side: Double = a0 < 0 ? -1 : 1
            let r = b.rachis(on: cr, at: .distance(6), side: side, a0: a0, length: length, on: on, z: z, w0: 2.8, w1: 2, f: 3.8,
                             colors: g)
            b.leaf(on: r, part, at: .tip, side: side, a0: side * 0.5, size: b.size(part, length: len),
                   on: (on.lowerBound + 0.1)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.1, f: 3.2)
        }
        pad(-0.3, 66, "naL1", 46, 1.1...2.0, z: -1)
        pad(0.34, 72, "naL2", 48, 1.2...2.1, z: -1)
        pad(-0.8, 56, "naL2", 44, 1.5...2.4, z: -1)
        pad(0.84, 60, "naL1", 44, 1.6...2.5, z: -1)
        pad(0.02, 88, "naL1", 46, 1.9...2.8, z: -1)
        pad(-1.25, 46, "naL3", 32, 2.2...3.0)
        pad(1.22, 50, "naL3", 34, 2.3...3.1)
        pad(0.58, 44, "naL2", 38, 2.5...3.3)
        pad(-0.56, 42, "naL1", 36, 2.6...3.4)
        pad(-1.5, 60, "naL2", 36, 2.8...3.6)
        pad(1.5, 64, "naL1", 36, 2.9...3.7)
        func stalk(_ lean: Double, _ h: Double, _ dx: Double, _ late: Double, _ size: Double, _ tilt: Double) {
            let st = b.stem(lengths: [0, 0, h * 0.25, h * 0.7, h], lean: lean, curve: lean * 0.4, w0: 2.6, w1: 2, f: 1.9, dx: dx,
                            n: 4, kink: 0.1, kb: 1.6e8, colors: g)
            b.head(on: st, kit: .nasturtium, size: size, bud: (2.3 + late)...(2.9 + late),
                   opening: (3.0 + late)...(3.8 + late), tilt: tilt)
        }
        stalk(0.14, 108, 1, 0, 1.12, 0.1)
        stalk(-0.46, 92, -4, 0.1, 1, -0.2)
        stalk(0.66, 86, 5, 0.14, 0.96, 0.2)
        stalk(-1.05, 66, -7, 0.2, 0.9, -0.3)
        stalk(1.1, 62, 8, 0.24, 0.88, 0.3)
        return b
    }
}
