import Foundation

extension HeadKit {
    static let crocus = HeadKit(
        count: 6, petals: ["crP2", "crP2", "crP3", "crP3", "crP1", "crP1"], petalWidth: 0.36, sepals: [], sepalAngles: [],
        lift: 0, r0: 0, petalLength: 0.98, radius: 36, mass: 0.5, jitter: 0.5, hit: 0.5,
        placed: [.init(phi: -0.62, front: false, flip: 1, width: 0.78), .init(phi: 0.62, front: false, flip: -1, width: 0.78),
                 .init(phi: -0.32, front: false, flip: 1, width: 0.68), .init(phi: 0.32, front: false, flip: -1, width: 0.68),
                 .init(phi: -0.1, front: true, flip: 1, width: 0.95), .init(phi: 0.12, front: true, flip: -1, width: 0.9)],
        bud: UnripeColor(id: "cr", lo: .init(r: 168, g: 150, b: 196), hi: .init(r: 232, g: 224, b: 240), mid: nil)
    )
}

extension PlantRecipe {
    static func crocus(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 79, start: .corm, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#cfd6a8", light: "#e6ead0", shade: "#a9b47e")
        let s0 = b.stem(lengths: [0, 6, 26, 58, 72], lean: 0.02, curve: 0.04, w0: 4.4, w1: 3.8, f: 1.9, n: 4, colors: g)
        b.head(on: s0, kit: .crocus, size: 1.1, bud: 2.2...3.0, opening: 3.15...3.95, tilt: 0.03)
        let s1 = b.stem(lengths: [0, 0, 14, 44, 60], lean: 0.36, curve: 0.08, w0: 4, w1: 3.4, f: 2, dx: 5, n: 4, colors: g)
        b.head(on: s1, kit: .crocus, size: 0.96, bud: 2.5...3.2, opening: 3.3...3.98, tilt: 0.1)
        let s2 = b.stem(lengths: [0, 0, 10, 36, 50], lean: -0.4, curve: -0.08, w0: 4, w1: 3.4, f: 2.1, dx: -5, n: 4, colors: g)
        b.head(on: s2, kit: .crocus, size: 0.9, bud: 2.7...3.3, opening: 3.4...4.0, tilt: -0.12)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = -1) {
            b.leaf(on: s0, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: 4,
                   curl: 0.35, f: 3.6, flip: side * 0.6)
        }
        lf("crL1", 2, -1, -0.3, 92, 1.2...2.6)
        lf("crL2", 3, 1, 0.34, 86, 1.3...2.7)
        lf("crL1", 2, 1, 0.1, 80, 1.6...2.8, z: 1)
        lf("crL3", 3, -1, -0.62, 62, 1.5...2.5)
        lf("crL3", 3, 1, 0.66, 58, 1.7...2.7)
        lf("crL2", 2, -1, -0.12, 74, 1.9...2.9, z: 1)
        lf("crL1", 2, 1, 0.5, 70, 2.2...3.1)
        return b
    }
}
