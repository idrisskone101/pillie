import Foundation

extension Leaflet {
    static let frond = [
        Leaflet(part: "caF2", frac: 0.3, side: -1, a0: -1.0, length: 34), Leaflet(part: "caF1", frac: 0.3, side: 1, a0: 0.98, length: 34),
        Leaflet(part: "caF1", frac: 0.5, side: -1, a0: -0.92, length: 33), Leaflet(part: "caF2", frac: 0.5, side: 1, a0: 0.9, length: 33),
        Leaflet(part: "caF5", frac: 0.68, side: -1, a0: -0.84, length: 28), Leaflet(part: "caF3", frac: 0.68, side: 1, a0: 0.82, length: 30),
        Leaflet(part: "caF6", frac: 0.85, side: -1, a0: -0.76, length: 19), Leaflet(part: "caF6", frac: 0.85, side: 1, a0: 0.76, length: 19),
        Leaflet(part: "caF4", frac: 1, side: 0, a0: 0.04, length: 26),
    ]
    static let frondSmall = [
        Leaflet(part: "caF6", frac: 0.42, side: -1, a0: -1.0, length: 19), Leaflet(part: "caF6", frac: 0.42, side: 1, a0: 1.0, length: 19),
        Leaflet(part: "caF5", frac: 0.7, side: -1, a0: -0.85, length: 20), Leaflet(part: "caF3", frac: 0.7, side: 1, a0: 0.85, length: 21),
        Leaflet(part: "caF1", frac: 1, side: 0, a0: 0.04, length: 26),
    ]
}

extension PlantRecipe {
    @Sendable
    static func carrot(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 37, start: .seeds, sprout: .grass, habit: .soft)
        let cr = b.stem(lengths: [0, 22, 12, 10, 10], lean: 0, curve: 0, w0: 6.5, w1: 5.5, f: 2.6, n: 3, kink: 0)
        b.root = RigRoot(part: b.part("caRoot"), length: 82, up: 46, on: 2.7...3.9)
        b.sprouts(on: cr, off: 1.3...1.9)
        func fr(_ a0: Double, _ length: Double, _ on: ClosedRange<Double>, z: Double = 1, kit: [Leaflet] = Leaflet.frond) {
            b.compound(on: cr, at: .distance(5), side: a0 < 0 ? -1 : 1, a0: a0, length: length, on: on, z: z, kit: kit,
                       w0: 2.3, w1: 1.5, f: 3.2)
        }
        fr(-0.05, 128, 1.1...2.3, z: -1)
        fr(-0.36, 112, 1.25...2.4, z: -1)
        fr(0.32, 116, 1.4...2.5, z: -1)
        fr(-0.66, 92, 1.8...2.8)
        fr(0.62, 96, 1.9...2.9)
        fr(-0.98, 62, 2.3...3.2, kit: Leaflet.frondSmall)
        fr(0.95, 66, 2.4...3.3, kit: Leaflet.frondSmall)
        fr(0.12, 100, 2.6...3.5)
        return b
    }
}
