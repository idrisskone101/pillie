import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Every length and distance the garden demo uses, in one place to tune on a phone. Motion names
/// are `docs/design/MOTION.md`'s.
enum GardenDemoTiming {
    /// Day 1 to day 60.
    static let playLength = 5.0
    /// Once the seed screen is up, the sprout comes up in her first pot after this long.
    static let sproutDelay = 0.5
    /// While the seed screen sits, the later plants are built one at a time, this far apart.
    static let buildSpacing = 0.05
    /// A shelf the streak opens fades in and rises this far on Entrance. Shelves opening together
    /// (Skip) follow each other by `shelfStagger`.
    static let shelfRise: CGFloat = 10
    static let shelfStagger = 0.05
    /// The coral halo round Show me: how far it reaches past the button, how far it breathes out,
    /// and how long each breath in or out takes. It holds still under Reduce Motion.
    static let haloSpread: CGFloat = 5
    static let haloScale: CGFloat = 1.04
    static let haloBreath = 0.8
    /// Under Reduce Motion, Show me cross-fades day 1 to day 60 in Quick.
    static var calmCrossFade: Double { PillieMotion.profile(for: .quick).duration }
}

/// The garden demo's three screens: the seed her check-in planted, the time-lapse, and the grown
/// wall. Events go in, effects come out; the view plays the days.
struct GardenDemoState: Equatable {
    enum Phase: Equatable {
        case seed
        case playing
        case grown
    }

    private(set) var phase: Phase

    init(opensGrown: Bool = false) {
        phase = opensGrown ? .grown : .seed
    }

    mutating func handle(_ event: GardenDemoEvent) -> [GardenDemoEffect] {
        switch (event, phase) {
        case (.showMeTapped(calm: false), .seed):
            phase = .playing
            return [.play]
        case (.showMeTapped(calm: true), .seed):
            phase = .grown
            return [.crossFadeToEnd]
        case (.skipTapped, .playing):
            phase = .grown
            return [.jumpToEnd]
        case (.playFinished, .playing):
            phase = .grown
            return []
        default:
            return []
        }
    }
}

enum GardenDemoEvent: Equatable {
    /// `calm` is Reduce Motion: no time-lapse.
    case showMeTapped(calm: Bool)
    case skipTapped
    case playFinished
}

enum GardenDemoEffect: Equatable {
    /// Plays day 1 to day 60 over `GardenDemoTiming.playLength`.
    case play
    /// Stops the time-lapse and shows day 60.
    case jumpToEnd
    /// Day 1 fades to day 60 with no days between.
    case crossFadeToEnd
}
