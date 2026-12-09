import Foundation

extension Leaflet {
    static let coriander = [
        Leaflet(part: "ciL1", frac: 0.55, side: -1, a0: -1.0, length: 22),
        Leaflet(part: "ciL2", frac: 0.55, side: 1, a0: 1.0, length: 22),
        Leaflet(part: "ciL2", frac: 1, side: 0, a0: 0.04, length: 28),
    ]
    static let corianderSmall = [
        Leaflet(part: "ciL3", frac: 1, side: -1, a0: -1.1, length: 16),
        Leaflet(part: "ciL3", frac: 1, side: 1, a0: 1.1, length: 16),
        Leaflet(part: "ciL1", frac: 1, side: 0, a0: 0.04, length: 21),
    ]
}

extension PlantRecipe {
    static func coriander(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 211, start: .seeds, sprout: .narrow, habit: .soft)
        let g = TubeColors(body: "#86b24a", light: "#b6d27e", shade: "#5e8a30")
        let cr = b.stem(lengths: [0, 22, 12, 10, 10], lean: 0, curve: 0, w0: 6, w1: 5, f: 2.6, n: 3, kink: 0, colors: g)
        b.sprouts(on: cr, off: 1.3...1.9)
        func fr(_ a0: Double, _ length: Double, _ on: ClosedRange<Double>, z: Double = 1,
                kit: [Leaflet] = Leaflet.coriander) {
            b.compound(on: cr, at: .distance(5), side: a0 < 0 ? -1 : 1, a0: a0, length: length, on: on, z: z, kit: kit,
                       w0: 2.2, w1: 1.5, f: 3.2, colors: g)
        }
        fr(-0.1, 84, 1.1...2.3, z: -1)
        fr(-0.44, 76, 1.25...2.4, z: -1)
        fr(0.4, 80, 1.4...2.5, z: -1)
        fr(-0.8, 64, 1.8...2.8)
        fr(0.76, 66, 1.9...2.9)
        fr(-1.12, 48, 2.3...3.2, kit: Leaflet.corianderSmall)
        fr(1.1, 50, 2.4...3.3, kit: Leaflet.corianderSmall)
        fr(0.14, 66, 2.6...3.5)
        b.leaf(on: cr, "ciL4", at: .distance(5), side: -1, a0: -0.26, size: b.size("ciL4", length: 52), on: 2.7...3.5,
               z: 1, n: 3, curl: 0.2, f: 3.2)
        b.leaf(on: cr, "ciL4", at: .distance(5), side: 1, a0: 0.6, size: b.size("ciL4", length: 46), on: 2.9...3.7,
               z: 1, n: 3, curl: 0.2, f: 3.2)
        func stalk(_ lean: Double, _ h: Double, _ dx: Double, _ late: Double) {
            let st = b.stem(lengths: [0, 0, 0, h * 0.55, h], lean: lean, curve: -lean * 0.3, w0: 2.8, w1: 2, f: 1.7,
                            dx: dx, kink: 0.08, kb: 1.6e8, colors: g)
            b.leaf(on: st, "ciL5", at: .distance(h * 0.36), side: lean < 0 ? 1 : -1, a0: (lean < 0 ? 1 : -1) * 0.8,
                   size: b.size("ciL5", length: 36), on: (2.6 + late)...(3.3 + late), n: 2, curl: 0.2)
            b.leaf(on: st, "ciL5", at: .distance(h * 0.62), side: lean < 0 ? -1 : 1, a0: (lean < 0 ? -1 : 1) * 0.8,
                   size: b.size("ciL5", length: 28), on: (2.9 + late)...(3.6 + late), n: 2, curl: 0.2)
            let angles = [-0.62, 0.0, 0.62]
            for (k, a) in angles.enumerated() {
                let kd = Double(k), part = k == 1 ? "ciF1" : "ciF2", side = a < 0 ? -1.0 : 1.0
                let r = b.rachis(on: st, at: .tip, side: side, a0: a, length: k == 1 ? 16 : 14,
                                 on: (2.9 + late)...(3.5 + late), z: k == 1 ? 1 : -1, w0: 1.6, w1: 1.3, f: 4.2, colors: g)
                b.leaf(on: r, part, at: .tip, side: side, a0: -a * 0.4, size: b.size(part, length: k == 1 ? 26 : 21),
                       on: (3.05 + late + 0.06 * kd)...(3.7 + late + 0.06 * kd), z: k == 1 ? 1 : -1, n: 2, curl: 0, f: 4.6)
            }
        }
        stalk(0.08, 158, 1, 0)
        stalk(-0.4, 128, -5, 0.14)
        stalk(0.48, 116, 5, 0.24)
        return b
    }
}
