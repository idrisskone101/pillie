import Foundation

extension PlantRecipe {
    static func calla(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 178, start: .rhizome, sprout: .none, habit: .soft)
        let g = TubeColors(body: "#7fae50", light: "#b2d084", shade: "#5a8636")
        let cr = b.stem(lengths: [0, 10, 12, 12, 12], lean: 0, curve: 0, w0: 7, w1: 6, f: 2.6, n: 3, kink: 0, colors: g)
        func pad(_ a0: Double, _ length: Double, _ part: String, _ len: Double, _ on: ClosedRange<Double>, z: Double = 1) {
            let side = a0 < 0 ? -1.0 : 1.0
            let r = b.rachis(on: cr, at: .distance(6), side: side, a0: a0, length: length, on: on, z: z, w0: 3.4, w1: 2.4,
                             f: 2.6, colors: g)
            b.leaf(on: r, part, at: .tip, side: side, a0: side * 0.3, size: b.size(part, length: len),
                   on: (on.lowerBound + 0.1)...(on.upperBound + 0.1), z: z, n: 2, curl: 0.16, f: 3)
        }
        b.leaf(on: cr, "clL4", at: .tip, side: 1, a0: 0.05, size: b.size("clL4", length: 52), on: 0.5...1.6, off: 2.3...2.9,
               n: 2, curl: 0.03)
        pad(-0.32, 74, "clL1", 58, 1.1...2.0, z: -1)
        pad(0.36, 80, "clL2", 60, 1.2...2.1, z: -1)
        pad(-0.82, 62, "clL2", 54, 1.5...2.4, z: -1)
        pad(0.86, 64, "clL1", 54, 1.6...2.5, z: -1)
        pad(0.02, 96, "clL1", 56, 1.9...2.8, z: -1)
        pad(-1.1, 42, "clL3", 40, 2.2...3.0)
        pad(1.12, 44, "clL3", 40, 2.3...3.1)
        func stalk(_ lean: Double, _ h: Double, _ dx: Double, _ late: Double, _ part: String, _ length: Double) {
            let st = b.stem(lengths: [0, 0, h * 0.3, h * 0.8, h], lean: lean, curve: lean * 0.3, w0: 4.6, w1: 3.6, f: 1.7,
                            dx: dx, n: 5, kink: 0.04, kb: 1.6e8, colors: g)
            b.leaf(on: st, "clBud", at: .tip, side: 1, a0: 0, size: b.size("clBud", length: 36),
                   on: (2.3 + late)...(2.9 + late), off: (3.0 + late)...(3.35 + late), n: 2, curl: 0, f: 4.5)
            let flipSide: Double = lean < 0 ? -1 : 1
            b.leaf(on: st, part, at: .tip, side: flipSide, a0: lean * 0.3, size: b.size(part, length: length),
                   on: (3.0 + late)...(3.7 + late), n: 2, curl: 0, f: 4.2, flip: flipSide)
        }
        stalk(0.08, 152, 1, 0, "clF1", 50)
        stalk(-0.34, 128, -4, 0.14, "clF2", 46)
        stalk(0.38, 114, 5, 0.26, "clF3", 40)
        return b
    }
}
