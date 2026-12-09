import Foundation

extension PlantRecipe {
    @Sendable
    static func rosemary(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 73, start: .plug, sprout: .none, habit: .woody)
        let g = TubeColors(body: "#8a8a5c", light: "#b3b088", shade: "#66683f")
        func tuft(_ st: RigChain, _ d: Double, _ side: Double, _ i: Int, _ on: ClosedRange<Double>, _ length: Double) {
            let part = ["rmT1", "rmT2", "rmT3", "rmT4"][i % 4], alternate: Double = i % 2 == 1 ? -1 : 1
            b.leaf(on: st, part, at: .distance(d), side: side, a0: side * (0.7 + 0.12 * Double(i % 3)),
                   size: b.size(part, length: length), on: on, z: alternate, n: 2, curl: 0.08, f: 4.5,
                   flip: part == "rmT3" ? side : alternate)
        }
        @discardableResult
        func stalk(_ lengths: [Double], lean: Double, curve: Double, dx: Double = 0, on parent: RigChain? = nil,
                   at: Double = 0, w0: Double = 4.2, w1: Double = 2.6, n: Int = 6, _ h: Double, _ count: Int,
                   _ late: Double, early: Bool = false, step: Double = 0.22) -> RigChain {
            let st = b.stem(lengths: lengths, lean: lean, curve: curve, w0: w0, w1: w1, f: 1.7, dx: dx, n: n, kink: 0.08,
                            kb: 3e8, colors: g, on: parent, at: at)
            let from = early ? 0.5 : 1.05, to = early ? 1.3 : 1.9, tufts = Double(count)
            for index in 0..<count {
                for side in [-1.0, 1.0] {
                    let j = Double(index)
                    tuft(st, h * (0.1 + 0.8 * j / (tufts - 1)) + (side > 0 ? 4 : 0), side, index + (side > 0 ? 2 : 0),
                         (from + late + step * j)...(to + late + step * j), 20 - 5 * j / tufts)
                }
            }
            b.leaf(on: st, "rmTip", at: .tip, side: 1, a0: 0, size: b.size("rmTip", length: 22),
                   on: ((early ? 0.4 : 1.2) + late)...((early ? 1.2 : 2.0) + late), n: 2, curl: 0, f: 4.5)
            return st
        }
        let s0 = stalk([0, 26, 84, 138, 172], lean: 0.02, curve: 0.04, 172, 8, 0, early: true)
        let s1 = stalk([0, 0, 40, 104, 140], lean: -0.3, curve: -0.06, dx: -4, 140, 7, 0.8)
        let s2 = stalk([0, 0, 34, 98, 132], lean: 0.32, curve: 0.08, dx: 4, 132, 7, 0.9)
        stalk([0, 0, 0, 50, 80], lean: 0.55, curve: -0.3, on: s0, at: 60, w0: 3, w1: 2.2, n: 4, 80, 5, 1.6, step: 0.1)
        stalk([0, 0, 0, 36, 60], lean: -0.55, curve: 0.3, on: s0, at: 92, w0: 2.8, w1: 2.1, n: 4, 60, 4, 1.8, step: 0.1)
        let flowers: [(st: RigChain, d: Double, side: Double)] = [
            (s0, 120, 1), (s0, 146, -1), (s0, 164, 1), (s1, 110, -1), (s1, 128, 1), (s2, 104, 1), (s2, 122, -1),
        ]
        for (index, flower) in flowers.enumerated() {
            b.leaf(on: flower.st, index % 2 == 1 ? "rmF1" : "rmF2", at: .distance(flower.d), side: flower.side,
                   a0: flower.side * 0.9, size: b.size("rmF1", length: 9.5), on: (3.4 + 0.05 * Double(index))...3.95, n: 2,
                   curl: 0.05, f: 5)
        }
        return b
    }
}
