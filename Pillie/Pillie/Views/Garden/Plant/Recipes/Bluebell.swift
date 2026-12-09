import Foundation

extension FruitKit {
    /// A flower that hangs like a fruit and opens as it "ripens".
    static let bell = FruitKit(
        body: "bbB1", cap: nil, isBall: false, w0: 1.7, w1: 1.4, a0: 1.25, a1: 0.55,
        unripe: UnripeColor(id: "bb", lo: .init(r: 120, g: 150, b: 84), hi: .init(r: 206, g: 214, b: 170), mid: nil)
    )
}

extension PlantRecipe {
    @Sendable
    static func bluebell(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 25, start: .bulb, sprout: .spear, habit: .bulb)
        let g = TubeColors(body: "#7a9c48", light: "#a8c274", shade: "#577a30")
        func bells(_ st: RigChain, _ h: Double, _ side: Double, _ count: Int) {
            let n = Double(count)
            for index in 0..<count {
                let j = Double(index), body = ["bbB1", "bbB2", "bbB3"][index % 3]
                b.fruit(on: st, kit: .bell, body: body, at: h - 12 - 16 * (n - 1 - j), side: side, out: 16 - 1.7 * j,
                        length: (26 - 1.6 * j) * b.part(body).length / 404, green: (2.45 + 0.1 * j)...(3.1 + 0.1 * j),
                        ripe: (3.0 + 0.12 * j)...(3.6 + 0.1 * j))
            }
            b.fruit(on: st, kit: .bell, body: "bbBud", at: h - 2, side: side, out: 5, length: 15, green: 2.6...3.3, ripe: 3.5...4.2)
        }
        let s0 = b.stem(lengths: [0, 8, 70, 156, 204], lean: -0.12, curve: 0.06, w0: 4.8, w1: 3, f: 1.45, n: 7, arch: 1.1,
                        kb: 3.2e8, colors: g)
        bells(s0, 204, 1, 6)
        let s1 = b.stem(lengths: [0, 0, 0, 108, 158], lean: 0.2, curve: -0.06, w0: 4.2, w1: 2.8, f: 1.6, dx: -3, arch: -1.1,
                        kb: 3.2e8, colors: g)
        bells(s1, 158, -1, 4)
        b.sprouts(on: s0, off: 1.3...1.9)
        func lf(_ part: String, _ d: Double, _ side: Double, _ a0: Double, _ len: Double, _ on: ClosedRange<Double>,
                z: Double = -1, n: Int = 4, curl: Double = 1.0, flip: Double? = nil) {
            b.leaf(on: s0, part, at: .distance(d), side: side, a0: a0, size: b.size(part, length: len), on: on, z: z, n: n,
                   curl: curl, f: 3.2, flip: flip ?? side * 0.5)
        }
        lf("bbL1", 3, -1, -0.42, 126, 1.1...2.5)
        lf("bbL2", 4, 1, 0.5, 114, 1.25...2.6)
        lf("bbL1", 3, 1, 0.16, 104, 1.6...2.8, z: 1, curl: 0.5)
        lf("bbL3", 5, -1, -0.8, 84, 1.5...2.5, n: 3, flip: -0.6)
        lf("bbL3", 5, 1, 0.86, 76, 1.7...2.7, n: 3, flip: 0.6)
        lf("bbL2", 4, -1, -0.14, 96, 1.9...2.9, z: 1, curl: 0.6)
        return b
    }
}
