import Foundation

/// How a plant takes a drought. Numbers are the prototype's.
struct PlantHabit: Sendable {
    var limp: Double
    var stemLimp: Double
    var hookK: Double
    var dropBase: Double
    var dropSpan: Double
    var ageK: Double
    var tip: Double
    var sag: Double

    /// Soft annuals hang, then shrivel.
    static let soft = PlantHabit(limp: 1, stemLimp: 1, hookK: 1, dropBase: 4.3, dropSpan: 0.55, ageK: 0.9, tip: 0, sag: 0)
    /// Thin leaves with no reserve: flat on the first dry day.
    static let tender = PlantHabit(limp: 1.6, stemLimp: 1.35, hookK: 1.25, dropBase: 4.5, dropSpan: 0.4, ageK: 0.7, tip: 0, sag: 1)
    /// Wood stays up; leaves brown and fall, oldest first.
    static let woody = PlantHabit(limp: 0.35, stemLimp: 0.12, hookK: 0.18, dropBase: 3.55, dropSpan: 1.45, ageK: 1, tip: 0, sag: 0)
    /// Low bedding plants: the flowers shrivel on the stem and it arches over the rim.
    static let mound = PlantHabit(limp: 0.7, stemLimp: 0.3, hookK: 0.5, dropBase: 4.7, dropSpan: 0.25, ageK: 0.8, tip: 0, sag: 0.2)
    /// A leafy shrub: the wood stays up while the big leaves hang flat, then brown.
    static let shrub = PlantHabit(limp: 1.15, stemLimp: 0.15, hookK: 0.2, dropBase: 4.2, dropSpan: 0.8, ageK: 0.9, tip: 0, sag: 0.45)
    /// Strap leaves yellow from the tip and lie down.
    static let bulb = PlantHabit(limp: 1.25, stemLimp: 0.9, hookK: 0.9, dropBase: 9, dropSpan: 0, ageK: 0.5, tip: 1.1, sag: 0.4)
}

/// What goes into the soil. `size` is its height in points, `nest` and `sink` how deep it sits before and after.
struct PlantStart: Sendable {
    var part: String
    var size: Double
    var nest: Double
    var sink: Double
    /// A set, crown or young plant stays in view a little longer than a seed.
    var keeps = false

    static let seeds = PlantStart(part: "goSeeds", size: 13, nest: 0.3, sink: 1)
    static let sun = PlantStart(part: "goSun", size: 17, nest: 0.25, sink: 1)
    static let pea = PlantStart(part: "goPea", size: 11, nest: 0.3, sink: 1)
    static let needle = PlantStart(part: "goNeedle", size: 17, nest: 0.3, sink: 1)
    static let bulb = PlantStart(part: "goBulb", size: 32, nest: 0.18, sink: 1)
    static let set = PlantStart(part: "goSet", size: 25, nest: 0.2, sink: 0.62, keeps: true)
    static let corm = PlantStart(part: "goBulb", size: 26, nest: 0.18, sink: 1)
    static let tuber = PlantStart(part: "goTuber", size: 30, nest: 0.25, sink: 1)
    static let clove = PlantStart(part: "goClove", size: 22, nest: 0.22, sink: 1)
    static let root = PlantStart(part: "goRoot", size: 36, nest: 0.3, sink: 0.7, keeps: true)
    static let kernel = PlantStart(part: "goKernel", size: 13, nest: 0.3, sink: 1)
    static let flat = PlantStart(part: "goFlat", size: 17, nest: 0.3, sink: 1)
    static let rhizome = PlantStart(part: "goTuber", size: 30, nest: 0.25, sink: 1)
    static let pip = PlantStart(part: "goBulb", size: 22, nest: 0.2, sink: 1)
    static let spud = PlantStart(part: "goTuber", size: 30, nest: 0.25, sink: 1)
    static let crown = PlantStart(part: "goCrown", size: 34, nest: 0.3, sink: 0.55, keeps: true)
    static let plug = PlantStart(part: "goPlug", size: 38, nest: 0.1, sink: 0.5, keeps: true)
}

/// What comes up first.
enum PlantSprout: Sendable {
    /// Two seed leaves. `size` wins over `length` when both are given.
    case pair(left: String, right: String, angle: Double, size: Double? = nil, length: Double? = nil)
    /// Plants that come up as a single shoot.
    case shoot(part: String, length: Double)
    case none

    static let round = PlantSprout.pair(left: "sprout", right: "sprout", angle: 0.8, size: 0.15)
    static let narrow = PlantSprout.pair(left: "sdNarrow", right: "sdNarrow", angle: 0.95, length: 21)
    static let oval = PlantSprout.pair(left: "sdOval", right: "sdOval", angle: 0.9, length: 19)
    static let grass = PlantSprout.pair(left: "sdGrass", right: "sdGrass", angle: 0.5, length: 25)
    static let heart = PlantSprout.pair(left: "raCot1", right: "raCot2", angle: 0.9, length: 17)
    static let tiny = PlantSprout.pair(left: "sdRound", right: "sdRound", angle: 0.95, length: 11)
    static let lavender = PlantSprout.pair(left: "lvL3", right: "lvL3", angle: 0.7, length: 22)
    static let rose = PlantSprout.pair(left: "roL3", right: "roL3", angle: 0.95, length: 16)
    static let strawberry = PlantSprout.pair(left: "stL4", right: "stL4", angle: 0.85, length: 17)
    static let spear = PlantSprout.shoot(part: "sdSpear", length: 36)
    static let loop = PlantSprout.shoot(part: "sdLoop", length: 30)
    static let pea = PlantSprout.shoot(part: "sdPea", length: 28)
}

/// The colours a fruit or bud has before it ripens: `lo` in shade, `hi` in highlight, through `mid` on the way to ripe.
struct UnripeColor: Hashable, Sendable {
    var id: String
    var lo: PlantColor.RGB
    var hi: PlantColor.RGB
    var mid: PlantColor.RGB?
}

/// The three washes of a stalk: body, highlight, shade.
struct TubeColors: Hashable, Sendable {
    var body: String
    var light: String
    var shade: String

    static let green = TubeColors(body: "#8ea83a", light: "#b9c95c", shade: "#6c8a2a")
}

/// What a flower head is made of. Sizes are in units of the head radius.
struct HeadKit: Sendable {
    struct Placed: Sendable {
        var phi: Double
        var front: Bool
        var flip: Double
        var width: Double
    }

    var count: Int
    var petals: [String]
    var petalWidth: Double
    var centre: String?
    var centreRadius = 0.0
    var sepals: [String]
    var sepalAngles: [Double]
    var sepalLength = 1.0
    var sepalsStay = false
    var lift: Double
    var r0: Double
    var petalLength: Double
    var radius = 46.0
    var mass = 1.0
    var jitter = 1.0
    var hit = 0.0
    /// Petals that last longer in a drought drop this much later.
    var keep = 0.0
    /// Petals placed by hand instead of round the centre, such as a tulip's cup.
    var placed: [Placed]?
    var bud: UnripeColor?
    /// A seed pod left behind when the petals have dropped.
    var pod: String?
    var podLength = 0.0

    static let daisy = HeadKit(
        count: 15, petals: ["petalA", "petalB", "petalA", "petalC", "petalD", "petalA", "petalB"], petalWidth: 0.185,
        centre: "centre", centreRadius: 0.3, sepals: ["sepalB", "sepalA"], sepalAngles: [-1.05, -0.62, -0.2, 0.2, 0.62, 1.05],
        lift: 0.3, r0: 0.2, petalLength: 1
    )
}

/// A body hanging under a cap.
struct FruitKit: Sendable {
    var body: String
    var cap: String?
    var capWidth = 0.0
    var capK = 0.0
    var isBall: Bool
    var w0 = 3.0
    var w1 = 2.5
    var a0 = 1.2
    var a1 = 0.32
    var unripe: UnripeColor?

    static let tomato = FruitKit(body: "tbody", cap: "calyx", capWidth: 1.06, capK: 0.36, isBall: true)
}

/// A leaflet along a stalk: how far along, which side (0 is the end one), its angle and its length in points.
struct Leaflet: Sendable {
    var part: String
    var frac: Double
    var side: Double
    var a0: Double
    var length: Double

    static let tomato = [
        Leaflet(part: "tl2", frac: 0.42, side: -1, a0: -1.15, length: 20.3),
        Leaflet(part: "tl4", frac: 0.42, side: 1, a0: 1.1, length: 21.1),
        Leaflet(part: "tl3", frac: 0.74, side: -1, a0: -0.95, length: 23.9),
        Leaflet(part: "tl2", frac: 0.74, side: 1, a0: 0.98, length: 19),
        Leaflet(part: "tl1", frac: 1, side: 0, a0: 0.05, length: 32.1),
    ]
}
