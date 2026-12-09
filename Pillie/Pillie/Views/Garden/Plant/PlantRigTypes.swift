import Foundation

enum PlantSpecies: String, Codable, CaseIterable, Sendable {
    case daisy, tomato
}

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

    func rigPoint(_ scene: Vec2) -> Vec2 { (scene - soil) / scale }
    func scenePoint(_ rig: Vec2) -> Vec2 { rig * scale + soil }
}

/// A fingertip in rig space: a solid ball that whatever it meets bends out of the way of.
struct RigFinger: Sendable {
    var position: Vec2
    var velocity: Vec2
    var radius: Double
}

/// One entry of a rig's display list, in rig space, back to front.
enum PoseItem {
    case tube(PoseTube)
    case leaf(PoseLeaf)
    case rigid(PoseRigid)
    case cup(PoseCup)
}

/// A stalk drawn as a tapered ribbon through `samples` (x, y, angle triples).
struct PoseTube {
    var samples: [Double]
    var w0: Double
    var w1: Double
    var dryness: Double
    var seed: Double

    var count: Int { samples.count / 3 }
}

/// A leaf part warped along a 13-sample spine (`spine` holds x, y, angle triples).
struct PoseLeaf {
    var part: PartName
    var spine: [Double]
    var scale: Double
    var flip: Double
    var dryness: Double
    var length: Double
    var bend: Double
    var chain: Int

    /// Barely bent leaves draw as a rigid part; short ones tolerate more bend before warping.
    var drawsRigid: Bool { bend < (length < 34 ? 0.3 : 0.04) }
}

struct PoseRigid {
    var part: PartName
    var position: Vec2
    var rotation: Double
    var sx: Double
    var sy: Double
    var dryness: Double
    var ripeness: Double?
    var offsetX: Double
    var owner: Owner

    enum Owner: Equatable {
        case plain
        case petal(head: Int)
        case fruit(Int)
    }
}

/// The green cup under a daisy head.
struct PoseCup {
    var center: Vec2
    var radius: Double
    var dryness: Double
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
    }

    struct Leaf {
        var part: PartName
        var partLength: Double
        var partHalf: Double
        var anchor: Anchor
        var side: Double
        var a0: Double
        var size: Double
        var on: ClosedRange<Double>
        var off: ClosedRange<Double>?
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
    }

    let kind: Kind
    let id: Int
    let n: Int
    unowned let parent: RigChain?
    var children: [RigChain] = []

    let zeta: Double
    /// Natural frequency in rad/s.
    let w: Double
    let lim: Double
    let soft: Double
    let w0: Double
    let w1: Double
    let z: Double
    let seed: Double
    let isStem: Bool
    let isLeaf: Bool
    let drag = 0.6
    let kb = 2.5e7

    var th: [Double]
    var om: [Double]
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
    var gA = 0.0
    var payloadMass = 0.0
    var beads: [Bead] = []

    var first = true
    var bax = 0.0, bay = 0.0, bvx = 0.0, bvy = 0.0, bx0 = 0.0, by0 = 0.0

    struct Bead {
        var u: Double
        var v: Double
        var m: Double
        var r: Double
        var off: Double
        var age: Double
    }

    init(kind: Kind, id: Int, parent: RigChain?, n: Int, frequency: Double, zeta: Double, lim: Double,
         soft: Double = 0.85, w0: Double = 0, w1: Double = 0, z: Double = 1) {
        self.kind = kind
        self.id = id
        self.parent = parent
        self.n = n
        self.zeta = zeta
        self.w = frequency * rigTau
        self.lim = lim
        self.soft = soft
        self.w0 = w0
        self.w1 = w1
        self.z = z
        self.seed = Double(id) * 7.3 + 1
        if case .stem = kind { isStem = true } else { isStem = false }
        if case .leaf = kind { isLeaf = true } else { isLeaf = false }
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
    let size: Double
    let bud: ClosedRange<Double>
    let opening: ClosedRange<Double>
    let tilt: Double
    var petals: [Petal]
    let sepals: [Sepal]

    var x = 0.0, y = 0.0, rot = 0.0, radius = 1.0, open = 0.0, budAmount = 0.0, catchRadius = 0.0
    var vis = false

    struct Petal {
        var phi: Double
        var part: PartName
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
        var part: PartName
        var out: Double
    }

    init(chain: RigChain, size: Double, bud: ClosedRange<Double>, opening: ClosedRange<Double>, tilt: Double,
         petals: [Petal], sepals: [Sepal]) {
        self.chain = chain
        self.size = size
        self.bud = bud
        self.opening = opening
        self.tilt = tilt
        self.petals = petals
        self.sepals = sepals
    }
}

final class RigFruit {
    let branch: RigChain
    let size: Double
    let ripening: ClosedRange<Double>

    var psi = 0.0, pv = 0.0, r = 1.0, ripeness = 0.0
    var x = 0.0, y = 0.0, cx = 0.0, cy = 0.0
    var vis = false

    init(branch: RigChain, size: Double, ripening: ClosedRange<Double>) {
        self.branch = branch
        self.size = size
        self.ripening = ripening
    }
}
