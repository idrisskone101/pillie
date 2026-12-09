import Foundation

extension HeadKit {
    static let zinnia = HeadKit(
        count: 16, petals: ["znP1", "znP2", "znP3", "znP1", "znP2"], petalWidth: 0.2, centre: "znDisc", centreRadius: 0.36,
        sepals: ["znBract"], sepalAngles: [-1.0, -0.5, 0, 0.5, 1.0], lift: 0.3, r0: 0.2, petalLength: 0.84, radius: 38,
        mass: 0.9
    )
}

extension PlantRecipe {
    @Sendable
    static func zinnia(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 49, start: .needle, sprout: .oval, habit: .soft)
        let g = TubeColors(body: "#7da33a", light: "#b3cc6c", shade: "#5a7d26")
        let st = b.stem(lengths: [0, 24, 84, 146, 180], lean: -0.02, curve: 0.06, w0: 6.2, w1: 4.4, f: 1.4, kink: 0.06, colors: g)
        b.head(on: st, kit: .zinnia, size: 1.06, bud: 2.2...3.0, opening: 3.1...3.9, tilt: 0.12)
        let b1 = b.stem(lengths: [0, 0, 0, 56, 92], lean: 0.6, curve: -0.42, w0: 4.2, w1: 3.3, f: 1.9, n: 4, kb: 5e7, colors: g,
                        on: st, at: 74)
        b.head(on: b1, kit: .zinnia, size: 0.8, bud: 2.7...3.3, opening: 3.4...4.0, tilt: 0.2)
        let b2 = b.stem(lengths: [0, 0, 0, 38, 66], lean: -0.62, curve: 0.44, w0: 4, w1: 3.1, f: 2, n: 4, kb: 5e7, colors: g,
                        on: st, at: 104)
        b.head(on: b2, kit: .zinnia, size: 0.68, bud: 2.9...3.5, opening: 3.5...4.05, tilt: -0.2)
        b.sprouts(on: st, off: 1.4...2.0)
        func pair(_ s: RigChain, _ d: Double, _ left: String, _ right: String, _ len: Double, _ on: ClosedRange<Double>,
                  z: Double = 1) {
            b.pair(on: s, at: d, left, right, length: len, on: on, angle: 1.1, curl: 0.32, z: z)
        }
        pair(st, 30, "znL1", "znL2", 50, 1.05...1.9, z: -1)
        pair(st, 62, "znL2", "znL1", 52, 1.35...2.2, z: -1)
        pair(st, 96, "znL1", "znL2", 46, 1.8...2.7)
        pair(st, 128, "znL3", "znL3", 36, 2.3...3.1)
        pair(st, 156, "znL3", "znL3", 26, 2.7...3.4)
        pair(b1, 36, "znL3", "znL3", 28, 2.9...3.5)
        pair(b2, 26, "znL3", "znL3", 24, 3.0...3.6)
        return b
    }
}
