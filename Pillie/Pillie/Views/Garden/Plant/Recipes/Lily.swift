import Foundation

extension HeadKit {
    static let lily = HeadKit(
        count: 6, petals: ["liP1", "liP2", "liP3", "liP1", "liP2", "liP3"], petalWidth: 0.27, centre: "liCen",
        centreRadius: 0.46, sepals: [], sepalAngles: [], lift: 0.22, r0: 0.06, petalLength: 1, radius: 44, mass: 0.9,
        jitter: 0.5,
        bud: UnripeColor(id: "li", lo: .init(r: 140, g: 170, b: 70), hi: .init(r: 226, g: 222, b: 160), mid: nil)
    )
}

extension PlantRecipe {
    static func lily(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 88, start: .bulb, sprout: .spear, habit: .soft)
        let g = TubeColors(body: "#7ea548", light: "#b0cb7e", shade: "#5a7f30")
        let st = b.stem(lengths: [0, 10, 84, 164, 204], lean: -0.02, curve: 0.06, w0: 6.4, w1: 4.4, f: 1.3, n: 7, kink: 0.05,
                        colors: g)
        b.head(on: st, kit: .lily, size: 1.04, bud: 2.3...3.05, opening: 3.15...3.95, tilt: 0.2)
        let b1 = b.stem(lengths: [0, 0, 0, 34, 56], lean: 0.75, curve: -0.3, w0: 3.8, w1: 3, f: 1.9, n: 4, kb: 5e7, colors: g,
                        on: st, at: 160)
        b.head(on: b1, kit: .lily, size: 0.86, bud: 2.6...3.2, opening: 3.35...4.0, tilt: 0.3)
        let b2 = b.stem(lengths: [0, 0, 0, 30, 50], lean: -0.8, curve: 0.3, w0: 3.6, w1: 2.8, f: 2, n: 4, kb: 5e7, colors: g,
                        on: st, at: 142)
        b.head(on: b2, kit: .lily, size: 0.78, bud: 2.8...3.4, opening: 3.45...4.05, tilt: -0.3)
        let b3 = b.stem(lengths: [0, 0, 0, 14, 26], lean: -0.55, curve: 0.1, w0: 3, w1: 2.4, f: 2.2, n: 3, kb: 5e7, colors: g,
                        on: st, at: 178)
        b.leaf(on: b3, "liBud", at: .tip, side: -1, a0: -0.1, size: b.size("liBud", length: 30), on: 2.9...3.6, n: 2,
               curl: 0.03)
        b.sprouts(on: st, off: 1.3...1.9)
        for index in 0..<12 {
            let i = Double(index), side: Double = index % 2 == 1 ? 1 : -1, part = index % 2 == 1 ? "liL2" : "liL1"
            b.leaf(on: st, part, at: .distance(22 + 12.2 * i), side: side, a0: side * (1.05 - 0.02 * i),
                   size: b.size(part, length: 48 - 1.7 * i), on: (1.1 + 0.16 * i)...(1.9 + 0.16 * i), z: index < 4 ? -1 : 1,
                   n: 3, curl: 0.3, f: 3.2)
        }
        b.leaf(on: b1, "liL3", at: .distance(22), side: 1, a0: 0.9, size: b.size("liL3", length: 22), on: 2.9...3.5, n: 2,
               curl: 0.2)
        b.leaf(on: b2, "liL3", at: .distance(20), side: -1, a0: -0.9, size: b.size("liL3", length: 20), on: 3.0...3.6, n: 2,
               curl: 0.2)
        return b
    }
}
