import Foundation

extension HeadKit {
    static let rose = HeadKit(
        count: 9, petals: ["roP1", "roP2", "roP3", "roP1", "roP2"], petalWidth: 0.47, centre: "roHeart", centreRadius: 0.66,
        sepals: ["roSepal"], sepalAngles: [-1.1, -0.55, 0, 0.55, 1.1], sepalLength: 1.15, lift: 0.3, r0: 0.08,
        petalLength: 0.98, mass: 1.1
    )
}

extension Leaflet {
    static let rose = [
        Leaflet(part: "roL2", frac: 0.46, side: -1, a0: -1.12, length: 21), Leaflet(part: "roL1", frac: 0.46, side: 1, a0: 1.08, length: 22),
        Leaflet(part: "roL1", frac: 0.76, side: -1, a0: -0.98, length: 22), Leaflet(part: "roL2", frac: 0.76, side: 1, a0: 1.0, length: 21),
        Leaflet(part: "roL1", frac: 1, side: 0, a0: 0.05, length: 27),
    ]
    static let roseYoung = [
        Leaflet(part: "roL3", frac: 0.5, side: -1, a0: -1.1, length: 15), Leaflet(part: "roL3", frac: 0.5, side: 1, a0: 1.05, length: 15),
        Leaflet(part: "roL3", frac: 1, side: 0, a0: 0.05, length: 19),
    ]
}

extension PlantRecipe {
    @Sendable
    static func rose(parts: PlantParts) -> RigBody {
        var b = RigBody(parts: parts, seed: 19, start: .plug, sprout: .rose, habit: .woody)
        let g = TubeColors(body: "#7d9a40", light: "#a9bf66", shade: "#58742a")
        let s0 = b.stem(lengths: [0, 24, 78, 148, 188], lean: -0.05, curve: 0.1, w0: 6.4, w1: 4.4, f: 1.5, kink: 0.15, kb: 5e7,
                        colors: g)
        b.head(on: s0, kit: .rose, size: 0.98, bud: 2.2...3.0, opening: 3.12...3.95, tilt: 0.1)
        let s1 = b.stem(lengths: [0, 0, 0, 62, 104], lean: 0.62, curve: -0.3, w0: 4.6, w1: 3.6, f: 1.8, n: 5, kb: 6e7,
                        colors: g, on: s0, at: 58)
        b.head(on: s1, kit: .rose, size: 0.74, bud: 2.6...3.25, opening: 3.35...4.0, tilt: 0.2)
        let s2 = b.stem(lengths: [0, 0, 0, 40, 72], lean: -0.6, curve: 0.28, w0: 4.2, w1: 3.4, f: 1.9, n: 5, kb: 6e7,
                        colors: g, on: s0, at: 88)
        b.head(on: s2, kit: .rose, size: 0.6, bud: 2.9...3.5, opening: 3.75...4.5, tilt: -0.2)
        b.sprouts(on: s0, off: 1.4...2.0)
        func cl(_ st: RigChain, _ d: Double, _ side: Double, _ a0: Double, _ length: Double, _ on: ClosedRange<Double>,
                z: Double = 1, size: Double = 1, kit: [Leaflet] = Leaflet.rose) {
            b.compound(on: st, at: .distance(d), side: side, a0: a0, length: length, on: on, z: z, size: size, kit: kit,
                       w0: 2.2, w1: 1.6, colors: g)
        }
        cl(s0, 30, -1, -1.1, 34, 1.15...2.0, z: -1)
        cl(s0, 52, 1, 1.05, 36, 1.35...2.2, z: -1)
        cl(s0, 84, -1, -1.0, 32, 1.8...2.7)
        cl(s0, 116, 1, 0.95, 30, 2.2...3.0)
        cl(s0, 146, -1, -0.9, 22, 2.6...3.3, kit: Leaflet.roseYoung)
        cl(s1, 34, 1, 0.9, 24, 2.9...3.5, size: 0.8)
        cl(s2, 22, -1, -0.9, 18, 3.0...3.6, kit: Leaflet.roseYoung)
        return b
    }
}
