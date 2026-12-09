import Foundation

extension FruitKit {
    static let valley = FruitKit(
        body: "vyB1", cap: nil, isBall: false, w0: 1.3, w1: 1.1, a0: 1.25, a1: 0.55,
        unripe: UnripeColor(id: "vy", lo: .init(r: 150, g: 180, b: 110), hi: .init(r: 236, g: 240, b: 226), mid: nil)
    )
}

extension PlantRecipe {
    static func lilyvalley(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 181, start: .pip, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#7fa650", light: "#afc983", shade: "#5c8236")
        @discardableResult
        func s(_ lean: Double, _ curve: Double, _ h: Double, _ side: Double, _ late: Double, _ n: Int, dx: Double = 0) -> RigChain {
            let st = b.stem(lengths: late != 0 ? [0, 0, h * 0.3, h * 0.8, h] : [0, 6, h * 0.42, h * 0.85, h], lean: lean,
                            curve: curve, w0: 3, w1: 1.9, f: 1.6, dx: dx, n: 6, arch: side * 0.95, kb: 3.2e8, colors: g)
            for index in 0..<n {
                let j = Double(index)
                let body = index >= n - 1 ? "vyBud" : ["vyB1", "vyB2", "vyB3"][index % 3]
                let t = late + 0.07 * j
                let length = body == "vyBud" ? 14.0 : 25 - 1.3 * j
                let ripe = body == "vyBud" ? 3.9...4.6 : (3.0 + t)...(3.55 + t)
                b.fruit(on: st, kit: .valley, body: body, at: h * (0.44 + 0.5 * j / Double(n)), side: side, out: 9 - 0.4 * j,
                        length: length, green: (2.4 + t)...(3.0 + t), ripe: ripe)
            }
            b.leaf(on: st, "vyTip", at: .tip, side: side, a0: side * 0.2, size: b.size("vyTip", length: 18),
                   on: (2.3 + late)...(3.0 + late), n: 2, curl: 0, f: 4.5, flip: side)
            return st
        }
        let s0 = s(-0.08, 0.05, 124, 1, 0, 7)
        s(0.18, -0.05, 104, -1, 0.14, 6, dx: -3)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ length: Double, _ on: ClosedRange<Double>,
                off: ClosedRange<Double>? = nil, n: Int = 4, curl: Double = 0.4, z: Double = -1) {
            b.leaf(on: s0, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: length), on: on, off: off,
                   z: z, n: n, curl: curl, f: 3.3, flip: side * 0.5)
        }
        lf("vyL3", 3, 1, 0.06, 78, 0.9...1.9, off: 2.4...3.0, curl: 0.1)
        lf("vyL1", 3, -1, -0.42, 108, 1.2...2.6)
        lf("vyL2", 4, 1, 0.48, 102, 1.35...2.7)
        lf("vyL1", 4, 1, 0.9, 84, 1.8...2.8, n: 3)
        lf("vyL2", 3, -1, -0.86, 80, 2.0...3.0, n: 3)
        lf("vyL1", 3, 1, 0.14, 92, 2.2...3.1, z: 1)
        return b
    }
}
