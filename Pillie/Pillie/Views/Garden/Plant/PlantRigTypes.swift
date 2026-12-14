import Foundation

struct Vec2: Hashable, Sendable {
    var x: Double
    var y: Double

    static let zero = Vec2(x: 0, y: 0)

    static func + (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x + b.x, y: a.y + b.y) }
    static func - (a: Vec2, b: Vec2) -> Vec2 { Vec2(x: a.x - b.x, y: a.y - b.y) }
    static func * (a: Vec2, k: Double) -> Vec2 { Vec2(x: a.x * k, y: a.y * k) }
    static func / (a: Vec2, k: Double) -> Vec2 { Vec2(x: a.x / k, y: a.y / k) }
}

/// Where a rig sits in the scene. A rig simulates at unit scale with its soil point at the origin,
/// x right and y down, so physics never depends on how big the plant is drawn.
struct RigPlacement: Sendable {
    var soil: Vec2
    var scale: Double
    var potWidth: Double
    var shelfY: Double

    /// Where loose pieces land, in rig space: just under the top of the plank.
    var floor: Double { (shelfY + 3 - soil.y) / scale }

    func rigPoint(_ scene: Vec2) -> Vec2 { (scene - soil) / scale }
    func scenePoint(_ rig: Vec2) -> Vec2 { rig * scale + soil }
}

/// A fingertip in rig space. One that lands on the plant holds the spot it landed on; one that
/// lands in the air is a solid ball that whatever it meets bends out of the way of.
struct RigFinger: Sendable {
    var position: Vec2
    var velocity: Vec2
    var radius: Double
    /// The finger touched down this frame.
    var landed = false
}

/// What a finger that is down is doing to a rig.
enum RigHold {
    /// It landed in the air, and brushes past as a solid ball.
    case brushing
    /// It landed on the plant and carries that spot with it.
    case holding(RigGrip)
    /// The plant could not follow and slipped out. The finger touches nothing until it lifts.
    case letGo
}

/// A spot on the plant held by the finger.
struct RigGrip {
    let chain: Int
    var distance: Double
    /// Where along the chain the spot can slide under the finger. Nil for a head or fruit, which the finger holds whole.
    let slide: ClosedRange<Double>?
    /// The spot minus the finger, when it was taken.
    let offset: Vec2
    /// The finger at the end of the last frame.
    var finger: Vec2
}

/// One entry of a rig's display list, in rig space, back to front.
enum PoseItem {
    case tube(PoseTube)
    case leaf(PoseLeaf)
    case rigid(PoseRigid)
    case cup(PoseCup)

    /// The chain this piece hangs from.
    var chain: Int {
        switch self {
        case .tube(let t): t.chain
        case .leaf(let l): l.chain
        case .rigid(let r): r.chain
        case .cup(let c): c.chain
        }
    }
}

/// A stalk drawn as a tapered ribbon through `samples` (x, y, angle triples).
struct PoseTube {
    var samples: [Double]
    var w0: Double
    var w1: Double
    var dryness: Double
    var seed: Double
    var colors: TubeColors
    /// A cut stalk ends in a pale oval.
    var cutEnd: Bool
    /// The length drawn, short of the chain's own when it was cut.
    var visible: Double
    var chain: Int

    var count: Int { samples.count / 3 }
}

/// A leaf part warped along a 13-sample spine (`spine` holds x, y, angle triples).
struct PoseLeaf {
    var part: PlantPart
    var spine: [Double]
    var scale: Double
    var flip: Double
    /// The share of the leaf drawn: a trimmed leaf stops at `u1`, a cut piece starts at `u0`.
    var u0 = 0.0
    var u1 = 1.0
    var dryness: Double
    /// Strap leaves yellow from the tip: the tip's dryness, or 0 when the whole leaf is one colour.
    var tipDryness = 0.0
    var length: Double
    var bend: Double
    var chain: Int

    var isWhole: Bool { u0 <= 0 && u1 >= 1 }
    /// Barely bent leaves draw as a rigid part; short ones tolerate more bend before warping.
    var drawsRigid: Bool { isWhole && bend < (length < 34 ? 0.3 : 0.04) }
}

struct PoseRigid {
    var part: PlantPart
    var position: Vec2
    var rotation: Double
    var sx: Double
    var sy: Double
    var dryness: Double
    var ripeness: Double?
    var unripe: UnripeColor?
    var offsetX = 0.0
    /// A root is hidden below this line, where the soil is.
    var floor: Double?
    var owner: Owner = .plain
    var chain: Int

    enum Owner: Equatable {
        case plain
        case petal(head: Int, petal: Int)
        case head(Int)
        case fruitBody(Int)
        case fruitCap(Int)
    }
}

/// The green cup under a flower head.
struct PoseCup {
    var center: Vec2
    var radius: Double
    var dryness: Double
    var chain: Int
}

/// The seed, bulb or young plant sinking into the soil, ready to draw.
struct StartMark {
    var part: PlantPart
    var opacity: Double
    var center: Vec2
    var scale: Double
}

/// A cane for a climber, from the soil up.
struct CaneMark {
    var base: Vec2
    var top: Vec2
    var width: Double
    /// Where the ties sit along it.
    var ties: [Vec2]
}

/// A water bead resting on a leaf, ready to draw.
struct BeadMark {
    var center: Vec2
    var radius: Double
    var angle: Double
}

struct SoilCrumb {
    var center: Vec2
    var radius: Double
    var dark: Bool
}

/// The prototype's seeded generator: seed = seed * 16807 % 2147483647.
struct RigRandom {
    private var state: Int64

    init(seed: Int64) { state = seed }

    mutating func next() -> Double {
        state = (state * 16807) % 2147483647
        return Double(state) / 2147483647
    }
}

let rigGravity = 1500.0
let rigTau = 6.2832

func clamp(_ v: Double, _ a: Double, _ b: Double) -> Double { v < a ? a : v > b ? b : v }
func lerp(_ a: Double, _ b: Double, _ t: Double) -> Double { a + (b - a) * t }

func ramp(_ g: Double, _ a: Double, _ b: Double) -> Double {
    let t = clamp((g - a) / (b - a), 0, 1)
    return t * t * (3 - 2 * t)
}

func interp4(_ a: [Double], _ d: Double) -> Double {
    let i = Int(clamp(floor(d), 0, Double(a.count - 2)))
    return lerp(a[i], a[i + 1], clamp(d - Double(i), 0, 1))
}

func hash01(_ n: Double) -> Double {
    let s = sin(n * 12.9898) * 43758.5453
    return s - floor(s)
}

/// floor(f) as an index in 0...upper, safe for NaN and infinities.
func rigIndex(_ f: Double, upper: Int) -> Int {
    guard f.isFinite else { return f > 0 ? upper : 0 }
    return Int(clamp(floor(f), 0, Double(upper)))
}

/// A row of joints with an angle each. Every joint feels gravity from everything it carries,
/// a spring back to its rest angle, and damping.
final class RigChain {
    enum Kind {
        case stem(Stem)
        case leaf(Leaf)
        case rachis(Rachis)
        case branch(Branch)
    }

    enum Anchor {
        case tip
        case distance(Double)
        case fraction(Double)
    }

    struct Stem {
        var lengths: [Double]
        var lean: Double
        var curve: Double
        var hook: Double?
        var kink: Double
        var dx: Double
        var arch: Double
        /// Where a side stalk leaves its parent.
        var at: Double
    }

    struct Leaf {
        var part: PlantPart
        var anchor: Anchor
        var side: Double
        var a0: Double
        var size: Double
        var on: ClosedRange<Double>
        var off: ClosedRange<Double>?
        var curl: Double
        var flip: Double
        var flop: Flop?
    }

    /// Tops that fall over when the bulb is ready.
    struct Flop {
        var over: ClosedRange<Double>
        var lean: Double
        var curl: Double
    }

    struct Rachis {
        var length: Double
        var anchor: Anchor
        var side: Double
        var a0: Double
        var on: ClosedRange<Double>
    }

    struct Branch {
        var distance: Double
        var side: Double
        var out: Double
        var green: ClosedRange<Double>
        var a0: Double
        var a1: Double
    }

    /// How a chain bounces. Defaults are engine.js's for a bare chain, damped past the prototype's (see engine.js addChain).
    struct Spring {
        var n = 3
        /// Natural frequency in Hz.
        var f = 1.6
        var zeta = 0.5
        var lim = 1.5
        var soft = 0.85
        var kmul = 1.0
        var drag = 0.6
        var kb = 2.5e7
    }

    let kind: Kind
    let id: Int
    let n: Int
    unowned let parent: RigChain?
    var children: [RigChain] = []

    let spring: Spring
    /// Natural frequency in rad/s.
    let w: Double
    let w0: Double
    let w1: Double
    let z: Double
    let seed: Double
    let colors: TubeColors
    let isStem: Bool
    let isLeaf: Bool
    let isBranch: Bool
    var head: Int?
    var fruit: Int?

    var th: [Double]
    var om: [Double]
    /// The fastest any joint turned over the last frame, in radians a second.
    var swing = 0.0
    var rest: [Double]
    var px: [Double]
    var py: [Double]
    var ang: [Double]
    var acc: [Double]
    var inertia: [Double]
    var aM: [Double]
    var aSx: [Double]
    var aSy: [Double]
    var aS2: [Double]

    var len = 0.0
    var seg = 1.0
    var at = 0.0
    var vis = false
    var mpl = 1.0
    var sc = 0.0
    var amt = 0.0
    var gA = 0.0
    var payloadMass = 0.0
    var beads: [Bead] = []

    /// Everything past this distance was cut off. Far beyond any length when the chain is whole.
    var cutAt = RigChain.uncut
    var growsBack = false
    /// Cut away with the stalk it grew on.
    var gone = false
    /// 0...1 as a part that was cut or dropped grows back.
    var re = 1.0
    /// A leaf's age among its plant's leaves, 1 the oldest. Seed leaves have none.
    var age: Double?
    /// The dryness at which this leaf falls.
    var dropAt = Double.infinity
    var fell = false

    var first = true
    var bax = 0.0, bay = 0.0, bvx = 0.0, bvy = 0.0, bx0 = 0.0, by0 = 0.0

    static let uncut = 1e9
    var isCut: Bool { cutAt < 1e8 }
    var shown: Double { min(len, cutAt) }

    struct Bead {
        var u: Double
        var v: Double
        var m: Double
        var r: Double
        var off: Double
        var age: Double
    }

    /// The tube a chain is drawn as: its width at each end and its colours. A leaf has none.
    struct Tube {
        var w0 = 0.0
        var w1 = 0.0
        var colors = TubeColors.green
    }

    init(kind: Kind, id: Int, parent: RigChain?, spring: Spring, tube: Tube = Tube(), z: Double = 1) {
        self.kind = kind
        self.id = id
        self.parent = parent
        self.spring = spring
        n = spring.n
        w = spring.f * rigTau
        w0 = tube.w0
        w1 = tube.w1
        self.z = z
        colors = tube.colors
        seed = Double(id) * 7.3 + 1
        if case .stem = kind { isStem = true } else { isStem = false }
        if case .leaf = kind { isLeaf = true } else { isLeaf = false }
        if case .branch = kind { isBranch = true } else { isBranch = false }
        th = Array(repeating: 0, count: n)
        om = th
        rest = th
        ang = th
        acc = th
        aM = th
        aSx = th
        aSy = th
        aS2 = th
        inertia = Array(repeating: 1, count: n)
        px = Array(repeating: 0, count: n + 1)
        py = px
    }
}

final class RigHead {
    let chain: RigChain
    let kit: HeadKit
    let size: Double
    let bud: ClosedRange<Double>
    let opening: ClosedRange<Double>
    let tilt: Double
    var petals: [Petal]
    let sepals: [Sepal]
    let centre: PlantPart?
    let pod: PlantPart?

    var x = 0.0, y = 0.0, rot = 0.0, radius = 1.0, open = 0.0, budAmount = 0.0, catchRadius = 0.0
    var vis = false
    var gone = false
    var re = 1.0

    struct Petal {
        var phi: Double
        var part: PlantPart
        var flip: Double
        var front: Bool
        var len: Double
        var wd: Double
        var st: Double
        var dropAt: Double
        var o = 0.0, v = 0.0, lift = 0.0, lv = 0.0
        var gone = false
        var tx = 0.0, ty = 0.0
    }

    struct Sepal {
        var a: Double
        var part: PlantPart
        var out: Double
    }

    /// The art a kit resolves to for one head: each petal and sepal with its own draw of the dice.
    struct Parts {
        var petals: [Petal]
        var sepals: [Sepal]
        var centre: PlantPart?
        var pod: PlantPart?
    }

    init(chain: RigChain, kit: HeadKit, size: Double, bud: ClosedRange<Double>, opening: ClosedRange<Double>, tilt: Double,
         parts: Parts) {
        self.chain = chain
        self.kit = kit
        self.size = size
        self.bud = bud
        self.opening = opening
        self.tilt = tilt
        petals = parts.petals
        sepals = parts.sepals
        centre = parts.centre
        pod = parts.pod
    }
}

final class RigFruit {
    let branch: RigChain
    let kit: FruitKit
    let body: PlantPart
    let cap: PlantPart?
    /// The body's scale at full size.
    let bodyScale: Double
    let ripening: ClosedRange<Double>

    var psi = 0.0, pv = 0.0, r = 1.0, hr = 1.0, ripeness = 0.0
    var x = 0.0, y = 0.0, cx = 0.0, cy = 0.0
    var vis = false
    var gone = false

    init(branch: RigChain, kit: FruitKit, body: PlantPart, cap: PlantPart?, bodyScale: Double, ripening: ClosedRange<Double>) {
        self.branch = branch
        self.kit = kit
        self.body = body
        self.cap = cap
        self.bodyScale = bodyScale
        self.ripening = ripening
    }
}

/// A root that pushes the plant up out of the soil as it swells, such as a carrot's.
struct RigRoot {
    var part: PlantPart
    var length: Double
    var up: Double
    var on: ClosedRange<Double>
}

/// Something for a climber to climb.
struct RigCane {
    var height: Double
    var dx: Double
    var lean: Double
    var on: ClosedRange<Double>
}
