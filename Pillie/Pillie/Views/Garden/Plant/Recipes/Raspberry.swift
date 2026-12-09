import Foundation

extension FruitKit {
    static let raspberry = FruitKit(
        body: "rsBody", cap: nil, isBall: false, w0: 1.4, w1: 1.1, a0: 1.1, a1: 0.6,
        unripe: UnripeColor(id: "rs", lo: .init(r: 150, g: 180, b: 90), hi: .init(r: 236, g: 240, b: 190),
                            mid: .init(r: 240, g: 170, b: 150))
    )
}

extension PlantRecipe {
    static func raspberry(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 205, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#a08c58", light: "#c8b684", shade: "#72603a")
        func stage(_ lengths: [Double], _ lean: Double, _ curve: Double, _ dx: Double, _ arch: Double, _ h: Double,
                   _ n: Int, _ late: Double, early: Bool = false) -> RigChain {
            let st = b.stem(lengths: lengths, lean: lean, curve: curve, w0: 4.6, w1: 2.8, f: 1.6, dx: dx, kink: 0.1,
                            arch: arch, kb: 2.2e8, colors: g)
            for j in 0..<n {
                let jd = Double(j), side = j % 2 == 1 ? 1.0 : -1.0, part = j % 3 == 2 ? "rsL1" : "rsL4"
                let on = early && j < 3 ? (0.4 + 0.2 * jd)...(1.3 + 0.2 * jd)
                                        : (1.05 + late + 0.22 * jd)...(1.9 + late + 0.22 * jd)
                b.leaf(on: st, part, at: .distance(h * (0.14 + 0.76 * jd / Double(n))), side: side,
                       a0: side * (0.95 - 0.03 * jd),
                       size: b.size(part, length: (part == "rsL4" ? 44 : 34) - 10 * jd / Double(n)), on: on,
                       z: j % 2 == 1 ? -1 : 1, n: 2, curl: 0.25, f: 3.2)
            }
            b.leaf(on: st, "rsL3", at: .tip, side: 1, a0: 0.1, size: b.size("rsL3", length: 22),
                   on: ((early ? 0.4 : 1.3) + late)...((early ? 1.2 : 2.2) + late), n: 2, curl: 0.1)
            return st
        }
        let s0 = stage([0, 30, 90, 140, 172], 0.03, 0.05, 0, 0, 172, 8, 0, early: true)
        let s1 = stage([0, 0, 46, 104, 134], -0.36, -0.1, -4, -0.3, 134, 7, 0.6)
        let s2 = stage([0, 0, 40, 96, 124], 0.42, 0.12, 4, 0.3, 124, 6, 0.7)
        func fl(_ st: RigChain, _ d: Double, _ side: Double, _ late: Double) {
            b.leaf(on: st, "rsBud", at: .distance(d), side: side, a0: side * 1.2, size: b.size("rsBud", length: 15),
                   on: (2.3 + late)...(2.8 + late), off: (2.9 + late)...(3.2 + late), n: 2, curl: 0.1)
            b.leaf(on: st, "rsFlower", at: .distance(d), side: side, a0: side * 1.3, size: b.size("rsFlower", length: 19),
                   on: (2.9 + late)...(3.3 + late), off: (3.45 + late)...(3.8 + late), n: 2, curl: 0.1)
        }
        fl(s0, 130, 1, 0)
        fl(s0, 156, -1, 0.1)
        fl(s1, 108, -1, 0.14)
        fl(s2, 100, 1, 0.2)
        func fr(_ st: RigChain, _ d: Double, _ side: Double, _ out: Double, _ len: Double, _ late: Double,
                body: String? = nil) {
            b.fruit(on: st, kit: .raspberry, body: body, at: d, side: side, out: out, length: len,
                    green: (2.9 + late)...(3.5 + late), ripe: (3.4 + late)...(3.9 + late))
        }
        fr(s0, 128, 1, 10, 19, 0)
        fr(s0, 136, 1, 16, 16, 0.08, body: "rsBody2")
        fr(s0, 154, -1, 10, 18, 0.04, body: "rsBody2")
        fr(s0, 162, -1, 15, 16, 0.14)
        fr(s0, 110, -1, 9, 17, 0.2)
        fr(s1, 106, -1, 10, 19, 0.05)
        fr(s1, 114, -1, 15, 16, 0.12, body: "rsBody2")
        fr(s1, 86, 1, 9, 17, 0.18)
        fr(s2, 98, 1, 10, 19, 0.08, body: "rsBody2")
        fr(s2, 106, 1, 15, 16, 0.16)
        fr(s2, 80, -1, 9, 17, 0.22)
        return b
    }
}
