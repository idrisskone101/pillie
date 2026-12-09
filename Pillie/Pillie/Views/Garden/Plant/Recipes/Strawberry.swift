import Foundation

extension FruitKit {
    static let strawberry = FruitKit(
        body: "stBody", cap: "stCap", capWidth: 1.0, capK: 0.42, isBall: true,
        unripe: UnripeColor(id: "st", lo: .init(r: 176, g: 190, b: 92), hi: .init(r: 244, g: 242, b: 206), mid: .init(r: 246, g: 170, b: 130))
    )
}

extension Leaflet {
    static let strawberry = [
        Leaflet(part: "stL1", frac: 1, side: -1, a0: -1.22, length: 30), Leaflet(part: "stL3", frac: 1, side: 1, a0: 1.2, length: 30),
        Leaflet(part: "stL2", frac: 1, side: 0, a0: 0.04, length: 34),
    ]
    static let strawberrySmall = [
        Leaflet(part: "stL4", frac: 1, side: -1, a0: -1.2, length: 20), Leaflet(part: "stL4", frac: 1, side: 1, a0: 1.2, length: 20),
        Leaflet(part: "stL4", frac: 1, side: 0, a0: 0.04, length: 24),
    ]
}

extension PlantRecipe {
    @Sendable
    static func strawberry(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 31, start: .crown, sprout: .strawberry, habit: .soft)
        let cr = b.stem(lengths: [0, 22, 14, 13, 13], lean: 0, curve: 0, w0: 6, w1: 5.2, f: 2.6, n: 3, kink: 0)
        b.sprouts(on: cr, off: 1.3...1.9)
        func tri(_ a0: Double, _ length: Double, _ on: ClosedRange<Double>, z: Double = 1, size: Double = 1.2,
                 kit: [Leaflet] = Leaflet.strawberry) {
            b.compound(on: cr, at: .distance(7), side: a0 < 0 ? -1 : 1, a0: a0, length: length, on: on, z: z, size: size,
                       kit: kit, w0: 2.4, w1: 1.9, f: 3.1)
        }
        tri(-0.36, 70, 1.1...2.0, z: -1)
        tri(0.3, 76, 1.2...2.1, z: -1)
        tri(-0.82, 56, 1.5...2.4, z: -1)
        tri(0.8, 60, 1.6...2.5, z: -1)
        tri(-0.03, 86, 1.9...2.8, z: -1)
        tri(-1.2, 40, 2.2...3.0, kit: Leaflet.strawberrySmall)
        tri(1.18, 42, 2.3...3.1, kit: Leaflet.strawberrySmall)
        tri(0.56, 48, 2.5...3.3, size: 1)
        tri(-0.58, 44, 2.6...3.4, size: 0.95)
        func fl(_ a0: Double, _ length: Double, _ on: ClosedRange<Double>) {
            let r = b.rachis(on: cr, at: .distance(8), side: a0 < 0 ? -1 : 1, a0: a0, length: length, on: on, w0: 1.8, w1: 1.4,
                             f: 3)
            b.leaf(on: r, "stFlower", at: .tip, side: 1, a0: 0.1, size: b.size("stFlower", length: 17),
                   on: (on.lowerBound + 0.2)...(on.upperBound + 0.2), n: 2, curl: 0.05)
        }
        fl(-0.16, 96, 2.3...3.0)
        fl(0.5, 74, 2.5...3.2)
        func fr(_ side: Double, _ out: Double, _ length: Double, _ green: ClosedRange<Double>, _ ripe: ClosedRange<Double>,
                a0: Double = 1.0, a1: Double = 0.75) {
            b.fruit(on: cr, kit: .strawberry, at: 8, side: side, out: out, length: length, green: green, ripe: ripe, a0: a0,
                    a1: a1)
        }
        fr(1, 60, 27, 2.6...3.3, 3.3...3.85)
        fr(-1, 64, 25, 2.75...3.4, 3.4...3.92)
        fr(1, 40, 21, 2.95...3.6, 3.6...4.05)
        fr(-1, 42, 23, 2.85...3.5, 3.5...3.98)
        fr(1, 78, 24, 3.0...3.6, 3.6...4.02, a0: 0.8, a1: 0.9)
        fr(-1, 82, 23, 3.05...3.65, 3.65...4.04, a0: 0.8, a1: 0.9)
        fr(1, 24, 20, 3.1...3.7, 3.7...4.05, a0: 0.5, a1: 1.1)
        return b
    }
}
