import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Every pause, stagger and duration the garden demo uses, in one place to tune. Motion names
/// are `docs/design/MOTION.md`'s.
enum GardenDemoTiming {
    /// The step-closer hint: after she touches a plant but stays on the wall, one shelf rings
    /// once and the chip says to tap a shelf. Off leaves the chip as it was.
    static let asksForAShelf = true

    /// Shelves arrive top first on Entrance, each this long after the one above, rising this far.
    static let shelfStagger = 0.05
    static let shelfRise: CGFloat = 10
    static var wallSettles: Double {
        PillieMotion.profile(for: .entrance).duration + shelfStagger * Double(GardenDemoSample.shelves - 1)
    }

    /// After the wall settles, how long before the sunflower first asks to be touched.
    static let pauseBeforeFirstAsk = 2.5
    static let pauseBetweenAsks = 4.0
    static let maxAsks = 3
    /// One ask, from the lean to the plant swinging back still.
    static let askLasts = 1.4
    /// The lean: a push swept across the flower in this long, as a finger brushing it would.
    static let leanSweep = 0.15
    /// The ring opens at the flower's size, grows by this share and fades on Drift.
    static var ringLife: Double { PillieMotion.profile(for: .drift).duration }
    static let ringGrowth: CGFloat = 0.5
    /// The ring round a shelf grows only a little: a shelf is already wide.
    static let shelfRingGrowth: CGFloat = 0.06
    static let pauseBeforeShelfAsk = 1.5

    /// The name over a plant she touched stays this long after her finger lifts.
    static let plantLabelLinger = 2.5

    /// "Show me mine": every plant steps back a stage this often, the top shelf first and each
    /// shelf below this much later. A plant at its seed waits this long, shrinking into the soil,
    /// before it goes. Then the upper shelves fade to `upperShelvesAtRest`.
    static let rewindStageStep = 0.1
    static let rewindShelfLag = 0.15
    static let rewindSeedLinger = 0.6
    static let rewindShelvesFade = 0.4
    static let upperShelvesAtRest = 0.0
    /// Under Reduce Motion the wall cross-fades to her shelf.
    static var rewindCalmFade: Double { PillieMotion.profile(for: .quick).duration }
}

/// The sample garden going back to day one: each plant steps back a stage at a time, top shelf
/// first, until only her empty shelf is left.
enum GardenDemoRewind {
    /// The sample wall `elapsed` seconds into the rewind.
    static func garden(at elapsed: TimeInterval) -> Garden {
        GardenDemoSample.growing { planting in
            let begins = start(of: planting.pot / Garden.potsPerShelf)
            guard elapsed >= begins else { return GardenDemoSample.stage(of: planting) }
            guard elapsed < gone(planting) else { return nil }
            let steps = Int(((elapsed - begins) / GardenDemoTiming.rewindStageStep).rounded(.down)) + 1
            return max(GardenDemoSample.stage(of: planting) - steps, 0)
        }
    }

    /// When the upper shelves start to fade: once the shelf under them has emptied.
    static var upperShelvesFade: TimeInterval {
        GardenDemoSample.plantings.filter { $0.pot / Garden.potsPerShelf >= 1 }.map(gone).max() ?? 0
    }

    static func total(calm: Bool) -> TimeInterval {
        guard !calm else { return GardenDemoTiming.rewindCalmFade }
        let plantsGone = GardenDemoSample.plantings.map(gone).max() ?? 0
        return max(plantsGone, upperShelvesFade + GardenDemoTiming.rewindShelvesFade)
    }

    private static func start(of shelf: Int) -> TimeInterval {
        Double(GardenDemoSample.shelves - 1 - shelf) * GardenDemoTiming.rewindShelfLag
    }

    private static func gone(_ planting: GardenDemoSample.Planting) -> TimeInterval {
        let atSeed = start(of: planting.pot / Garden.potsPerShelf)
            + Double(max(GardenDemoSample.stage(of: planting) - 1, 0)) * GardenDemoTiming.rewindStageStep
        return atSeed + GardenDemoTiming.rewindSeedLinger
    }
}

/// The garden demo's own screens and its first-touch hint. Events go in, effects come out, and
/// time enters only as a timer the view sleeps through.
struct GardenDemoState: Equatable {
    enum Phase: Equatable {
        case wall
        /// Up close to one shelf.
        case near
        case rewinding
        /// Her own empty shelf.
        case yours
    }

    enum Hint: Equatable {
        /// Waiting to ask for the `asked + 1`th time.
        case waiting(asked: Int)
        /// The sunflower leans and its flower rings.
        case asking(Int)
        /// Asked as often as it may. It waits for her.
        case resting
        /// She touched a plant. The shelf may still ask.
        case touched
        case askingForAShelf(ringShows: Bool)
        case done
    }

    enum Ring: Hashable {
        case bloom(ask: Int)
        case shelf
    }

    enum Chip: Equatable {
        case sample
        case shelf
    }

    private(set) var phase: Phase
    private(set) var hint: Hint
    private let asksForAShelf: Bool

    /// VoiceOver skips the hint: `hints` false.
    init(opensOnYours: Bool = false, hints: Bool = true, asksForAShelf: Bool = GardenDemoTiming.asksForAShelf) {
        phase = opensOnYours ? .yours : .wall
        hint = opensOnYours || !hints ? .done : .waiting(asked: 0)
        self.asksForAShelf = asksForAShelf
    }

    var timer: GardenDemoTimer? {
        switch phase {
        case .rewinding: return .rewound
        case .near, .yours: return nil
        case .wall: break
        }
        switch hint {
        case .waiting(let asked): return .ask(asked + 1)
        case .asking(let ask): return .askEnds(ask)
        case .touched: return asksForAShelf ? .shelfAsk : nil
        case .askingForAShelf(ringShows: true): return .shelfRingEnds
        case .askingForAShelf(ringShows: false), .resting, .done: return nil
        }
    }

    var ring: Ring? {
        guard phase == .wall else { return nil }
        switch hint {
        case .asking(let ask): return .bloom(ask: ask)
        case .askingForAShelf(ringShows: true): return .shelf
        default: return nil
        }
    }

    var chip: Chip? {
        switch (phase, hint) {
        case (.yours, _): nil
        case (.wall, .askingForAShelf): .shelf
        default: .sample
        }
    }

    /// The plants take a finger, and the shelves a tap, only on the sample wall.
    var takesTouch: Bool { phase == .wall }

    mutating func handle(_ event: GardenDemoEvent) -> [GardenDemoEffect] {
        switch event {
        case .plantTouched:
            guard phase == .wall else { return [] }
            switch hint {
            case .asking:
                hint = .touched
                return [.closeRing]
            case .waiting, .resting:
                hint = .touched
                return []
            case .touched, .askingForAShelf, .done:
                return []
            }

        case .steppedCloser:
            guard phase == .wall else { return [] }
            phase = .near
            hint = .done
            return []

        case .steppedBack:
            guard phase == .near else { return [] }
            phase = .wall
            return []

        case .showMineTapped:
            guard phase == .wall || phase == .near else { return [] }
            phase = .rewinding
            hint = .done
            return [.rewind]

        case .timerFired(let fired):
            guard fired == timer else { return [] }
            switch fired {
            case .ask(let ask):
                hint = .asking(ask)
                return [.lean]
            case .askEnds(let ask):
                hint = ask < GardenDemoTiming.maxAsks ? .waiting(asked: ask) : .resting
            case .shelfAsk:
                hint = .askingForAShelf(ringShows: true)
            case .shelfRingEnds:
                hint = .askingForAShelf(ringShows: false)
            case .rewound:
                phase = .yours
            }
            return []
        }
    }
}

enum GardenDemoTimer: Hashable {
    case ask(Int)
    case askEnds(Int)
    case shelfAsk
    case shelfRingEnds
    case rewound

    func duration(calm: Bool) -> TimeInterval {
        switch self {
        case .ask(1): GardenDemoTiming.wallSettles + GardenDemoTiming.pauseBeforeFirstAsk
        case .ask: GardenDemoTiming.pauseBetweenAsks
        case .askEnds: GardenDemoTiming.askLasts
        case .shelfAsk: GardenDemoTiming.pauseBeforeShelfAsk
        case .shelfRingEnds: GardenDemoTiming.ringLife
        case .rewound: GardenDemoRewind.total(calm: calm)
        }
    }
}

enum GardenDemoEvent: Equatable {
    /// Her finger is among a plant's leaves.
    case plantTouched
    case steppedCloser
    case steppedBack
    case showMineTapped
    case timerFired(GardenDemoTimer)
}

enum GardenDemoEffect: Equatable {
    /// The sunflower is pushed the way a finger brushing it would push it.
    case lean
    /// The ring showing closes into her finger.
    case closeRing
    /// The plants start stepping back.
    case rewind
}
