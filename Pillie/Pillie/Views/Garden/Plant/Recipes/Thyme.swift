import Foundation

extension PlantRecipe {
    static func thyme(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 142, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#a08c60", light: "#c6b68c", shade: "#72643e")
        func tuft(_ st: RigChain, _ d: Double, _ side: Double, _ i: Int, _ on: ClosedRange<Double>, _ length: Double) {
            let part = ["thT1", "thT2", "thT3", "thT4"][i % 4], alternate: Double = i % 2 == 1 ? -1 : 1
            b.leaf(on: st, part, at: .distance(d), side: side, a0: side * (0.75 + 0.12 * Double(i % 3)),
                   size: b.size(part, length: length), on: on, z: alternate, n: 2, curl: 0.1, f: 4.5, flip: alternate)
        }
        func stalk(_ lengths: [Double], lean: Double, curve: Double, dx: Double = 0, _ h: Double, _ count: Int, _ late: Double,
                   early: Bool = false) {
            let st = b.stem(lengths: lengths, lean: lean, curve: curve, w0: 2.6, w1: 1.8, f: 1.9, dx: dx, n: 5, kink: 0.12,
                            kb: 2.4e8, colors: g)
            let from = early ? 0.5 : 1.05, to = early ? 1.3 : 1.9, tufts = Double(count)
            for index in 0..<count {
                for side in [-1.0, 1.0] {
                    let j = Double(index)
                    tuft(st, h * (0.12 + 0.76 * j / (tufts - 1)) + (side > 0 ? 3 : 0), side, index + (side > 0 ? 2 : 0),
                         (from + late + 0.2 * j)...(to + late + 0.2 * j), 20 - 4 * j / tufts)
                }
            }
            b.leaf(on: st, "thTip", at: .tip, side: 1, a0: 0, size: b.size("thTip", length: 15),
                   on: ((early ? 0.4 : 1.2) + late)...((early ? 1.2 : 2.0) + late), n: 2, curl: 0, f: 4.5)
            for index in 0..<3 {
                let k = Double(index), side: Double = index % 2 == 1 ? 1 : -1
                b.leaf(on: st, index % 2 == 1 ? "thF2" : "thF1", at: .distance(h * (0.7 + 0.12 * k)), side: side,
                       a0: side * 0.8, size: b.size("thF1", length: 10), on: (3.35 + 0.08 * k + late * 0.1)...3.95, n: 2,
                       curl: 0.05, f: 5)
            }
        }
        stalk([0, 22, 50, 78, 96], lean: 0.04, curve: 0.06, 96, 6, 0, early: true)
        stalk([0, 0, 30, 66, 88], lean: -0.42, curve: -0.12, dx: -4, 88, 6, 0.6)
        stalk([0, 0, 28, 62, 84], lean: 0.46, curve: 0.14, dx: 4, 84, 6, 0.7)
        stalk([0, 0, 16, 52, 76], lean: -0.9, curve: -0.3, dx: -8, 76, 5, 1.0)
        stalk([0, 0, 14, 50, 74], lean: 0.95, curve: 0.32, dx: 8, 74, 5, 1.1)
        stalk([0, 0, 0, 36, 60], lean: -1.3, curve: -0.4, dx: -10, 60, 4, 1.5)
        stalk([0, 0, 0, 34, 58], lean: 1.32, curve: 0.42, dx: 10, 58, 4, 1.6)
        return b
    }
}
