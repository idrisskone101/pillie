import Foundation

extension PlantRecipe {
    @Sendable
    static func chives(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 76, start: .seeds, sprout: .loop, habit: .bulb)
        let g = TubeColors(body: "#6c9a4c", light: "#a2c27c", shade: "#4c7634")
        let cr = b.stem(lengths: [0, 8, 8, 8, 8], lean: 0, curve: 0, w0: 6, w1: 5, f: 2.8, n: 3, kink: 0, colors: g)
        b.sprouts(on: cr, off: 1.4...2.0)
        let count = 13
        for index in 0..<count {
            let i = Double(index), t = (i / Double(count - 1)) * 2 - 1
            let a0 = t * 0.6 + (hash01(i * 3.3) - 0.5) * 0.12, side: Double = a0 < 0 ? -1 : 1
            let part = index % 2 == 1 ? "cvL1" : "cvL2", len = 98 + hash01(i * 7.1) * 34 - abs(t) * 22
            let late = hash01(i * 1.7) * 1.2
            b.leaf(on: cr, part, at: .distance(Double(3 + index % 3)), side: side, a0: a0, size: b.size(part, length: len),
                   on: (1.1 + late)...(2.2 + late), z: index % 3 != 0 ? -1 : 1, n: 4, curl: 0.1 + 0.32 * abs(t), f: 4.3,
                   flip: side * 1.9)
        }
        func flower(_ lean: Double, _ h: Double, _ dx: Double, _ late: Double) {
            let st = b.stem(lengths: [0, 0, h * 0.3, h * 0.8, h], lean: lean, curve: lean * 0.3, w0: 2.6, w1: 2.2, f: 1.8,
                            dx: dx, n: 5, kink: 0.04, kb: 4e8, colors: g)
            b.leaf(on: st, "cvBud", at: .tip, side: 1, a0: 0, size: b.size("cvBud", length: 17), on: (2.4 + late)...(3.0 + late),
                   off: (3.25 + late)...(3.6 + late), n: 2, curl: 0, f: 5)
            b.leaf(on: st, "cvFlower", at: .tip, side: 1, a0: 0, size: b.size("cvFlower", length: 27),
                   on: (3.3 + late)...(3.95 + late), n: 2, curl: 0, f: 5)
        }
        flower(0.03, 152, 1, 0)
        flower(-0.3, 134, -3, 0.04)
        flower(0.34, 128, 3, 0.06)
        return b
    }
}
