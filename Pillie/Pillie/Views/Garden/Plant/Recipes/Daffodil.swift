import Foundation

extension HeadKit {
    static let daffodil = HeadKit(
        count: 6, petals: ["dfP1", "dfP2", "dfP3"], petalWidth: 0.31, centre: "dfCup", centreRadius: 0.44,
        sepals: ["dfSheath"], sepalAngles: [-0.5], sepalLength: 0.9, lift: 0.22, r0: 0.1, petalLength: 0.95, radius: 40,
        mass: 0.8, bud: UnripeColor(id: "df", lo: .init(r: 150, g: 172, b: 70), hi: .init(r: 226, g: 228, b: 140), mid: nil)
    )
}

extension PlantRecipe {
    @Sendable
    static func daffodil(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 43, start: .bulb, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#7fa05a", light: "#aec58a", shade: "#5c7c3e")
        let s0 = b.stem(lengths: [0, 8, 60, 150, 186], lean: 0.02, curve: 0.05, w0: 5.6, w1: 4.6, f: 1.5, colors: g)
        b.head(on: s0, kit: .daffodil, size: 1, bud: 2.3...3.0, opening: 3.15...3.95, tilt: 0.25)
        let s1 = b.stem(lengths: [0, 0, 30, 108, 150], lean: -0.24, curve: -0.06, w0: 5, w1: 4.2, f: 1.7, dx: -5, colors: g)
        b.head(on: s1, kit: .daffodil, size: 0.86, bud: 2.6...3.2, opening: 3.3...3.98, tilt: -0.3)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = -1) {
            b.leaf(on: s0, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: 4,
                   curl: 0.3, f: 3.5, flip: side * 0.55)
        }
        lf("dfL1", 3, -1, -0.2, 150, 1.2...2.6)
        lf("dfL2", 4, 1, 0.26, 138, 1.3...2.7)
        lf("dfL1", 3, 1, 0.06, 128, 1.6...2.8, z: 1)
        lf("dfL3", 5, -1, -0.5, 100, 1.5...2.5)
        lf("dfL3", 5, 1, 0.56, 92, 1.7...2.7)
        lf("dfL2", 4, -1, -0.1, 116, 1.9...2.9, z: 1)
        return b
    }
}
