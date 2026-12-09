import Foundation

extension HeadKit {
    static let tulip = HeadKit(
        count: 5, petals: ["tuP2", "tuP2", "tuP3", "tuP3", "tuP1"], petalWidth: 0.37, sepals: [], sepalAngles: [],
        lift: 0, r0: 0, petalLength: 0.98, jitter: 0.5, hit: 0.5,
        placed: [.init(phi: -0.46, front: false, flip: 1, width: 0.74), .init(phi: 0.46, front: false, flip: -1, width: 0.74),
                 .init(phi: -0.2, front: false, flip: 1, width: 0.62), .init(phi: 0.2, front: false, flip: -1, width: 0.62),
                 .init(phi: 0, front: true, flip: 1, width: 1.04)],
        bud: UnripeColor(id: "tu", lo: .init(r: 122, g: 150, b: 52), hi: .init(r: 206, g: 216, b: 128), mid: nil)
    )
}

extension PlantRecipe {
    @Sendable
    static func tulip(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 10, start: .bulb, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#86a558", light: "#b4c98a", shade: "#63843c")
        let s0 = b.stem(lengths: [0, 8, 66, 150, 190], lean: 0.03, curve: 0.07, w0: 6, w1: 4.8, f: 1.5, colors: g)
        b.head(on: s0, kit: .tulip, size: 1.16, bud: 2.2...3.0, opening: 3.15...3.95, tilt: 0.04)
        let s1 = b.stem(lengths: [0, 0, 36, 112, 154], lean: 0.27, curve: 0.10, w0: 5.4, w1: 4.3, f: 1.7, dx: 6, colors: g)
        b.head(on: s1, kit: .tulip, size: 1.02, bud: 2.5...3.2, opening: 3.3...3.98, tilt: 0.1)
        let s2 = b.stem(lengths: [0, 0, 26, 90, 124], lean: -0.30, curve: -0.08, w0: 5.2, w1: 4.1, f: 1.8, dx: -6, colors: g)
        b.head(on: s2, kit: .tulip, size: 0.94, bud: 2.7...3.3, opening: 3.4...4.0, tilt: -0.12)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ st: RigChain, _ part: String, _ d: Double, _ side: Double, _ a0: Double, _ len: Double,
                _ on: ClosedRange<Double>, z: Double = -1, n: Int = 4, curl: Double = 0.5, flip: Double? = nil) {
            b.leaf(on: st, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: n,
                   curl: curl, f: 3.1, flip: flip ?? side * 0.8)
        }
        lf(s0, "tuL1", 4, -1, -0.34, 122, 1.1...2.5)
        lf(s0, "tuL2", 5, 1, 0.4, 108, 1.25...2.6)
        lf(s1, "tuL1", 4, 1, 0.3, 96, 1.9...2.9, z: 1)
        lf(s2, "tuL2", 4, -1, -0.32, 82, 1.8...2.8, z: 1)
        lf(s0, "tuL3", 7, 1, 0.8, 62, 1.5...2.4, n: 3, curl: 0.4, flip: 0.7)
        lf(s0, "tuL3", 7, -1, -0.85, 56, 1.6...2.5, n: 3, curl: 0.4, flip: -0.7)
        return b
    }
}
