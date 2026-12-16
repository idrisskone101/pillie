import Foundation

extension Leaflet {
    static let parsley = [
        Leaflet(part: "psF2", frac: 0.6, side: -1, a0: -1.0, length: 24), Leaflet(part: "psF5", frac: 0.6, side: 1, a0: 1.0, length: 24),
        Leaflet(part: "psF1", frac: 1, side: 0, a0: 0.04, length: 30),
    ]
    static let parsleyCurly = [
        Leaflet(part: "psF3", frac: 0.62, side: -1, a0: -1.0, length: 22), Leaflet(part: "psF3", frac: 0.62, side: 1, a0: 1.0, length: 22),
        Leaflet(part: "psF4", frac: 1, side: 0, a0: 0.04, length: 33),
    ]
    static let parsleySmall = [
        Leaflet(part: "psF6", frac: 1, side: -1, a0: -1.1, length: 18), Leaflet(part: "psF6", frac: 1, side: 1, a0: 1.1, length: 18),
        Leaflet(part: "psF1", frac: 1, side: 0, a0: 0.04, length: 22),
    ]
}

extension PlantRecipe {
    static func parsley(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 139, start: .seeds, sprout: .narrow, habit: .soft)
        let g = TubeColors(body: "#86b24a", light: "#b6d27e", shade: "#5e8a30")
        let cr = b.stem(lengths: [0, 22, 12, 10, 10], lean: 0, curve: 0, w0: 6.2, w1: 5.2, f: 2.6, n: 3, kink: 0, colors: g)
        b.sprouts(on: cr, off: 1.3...1.9)
        func fr(_ a0: Double, _ length: Double, _ on: ClosedRange<Double>, z: Double = 1, kit: [Leaflet] = Leaflet.parsley) {
            b.compound(on: cr, at: .distance(5), side: a0 < 0 ? -1 : 1, a0: a0, length: length, on: on, z: z, kit: kit,
                       w0: 2.3, w1: 1.6, f: 3.2, colors: g)
        }
        fr(-0.05, 104, 1.1...2.3, z: -1)
        fr(-0.38, 92, 1.25...2.4, z: -1, kit: Leaflet.parsleyCurly)
        fr(0.34, 96, 1.4...2.5, z: -1)
        fr(-0.7, 78, 1.8...2.8, kit: Leaflet.parsleyCurly)
        fr(0.66, 82, 1.9...2.9)
        fr(-1.02, 56, 2.3...3.2, kit: Leaflet.parsleySmall)
        fr(1.0, 58, 2.4...3.3, kit: Leaflet.parsleySmall)
        fr(0.14, 84, 2.6...3.5, kit: Leaflet.parsleyCurly)
        fr(-0.2, 70, 2.8...3.6)
        fr(0.5, 64, 3.0...3.8, kit: Leaflet.parsleySmall)
        fr(-0.52, 60, 3.1...3.9, kit: Leaflet.parsleySmall)
        return b
    }
}
