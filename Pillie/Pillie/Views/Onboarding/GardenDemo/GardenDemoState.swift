import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Every length and distance the garden demo uses, in one place to tune on a phone. Motion names
/// are `docs/design/MOTION.md`'s.
enum GardenDemoTiming {
    /// Day 1 to day 60.
    static let playLength = 5.0
    /// A day lasts 83 ms, so a plant grows this many times faster than after a drink: it is at
    /// its stage in about half a second, and the wall is still when the count ends.
    static let growthPace = 4.0
    /// The growing wall is drawn every third frame, 20 times a second, as a time-lapse is. Drawn
    /// every second frame the simulator held 35 to 45 frames a second; at every third it holds 54 to 60.
    static let drawEvery = 3
    /// Once the seed screen is up, her seed comes up in her first pot after this long.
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

    // The handover from the screen before. Only the shelf travels; everything else fades where it stands.

    /// The screen she leaves fades out where it stands, linear, under the garden or over it on the way back.
    static let handoverFade = 0.12
    /// The words fade in and rise on Entrance from here, as a new screen's content does.
    static let wordsIn = 0.16
    /// The wall follows the words, and the note follows the wall, this far apart.
    static let entranceStagger = 0.05
    static var wallIn: Double { wordsIn + entranceStagger }
    /// The note, and the button when it was not already there.
    static var noteIn: Double { wallIn + entranceStagger }
    /// After picks, Continue's capsule stays and Show me fades in on it, on Quick, once the page under it has gone.
    static var labelIn: Double { handoverFade }
    /// The halo fades in on Entrance after the note, and breathes once it is in.
    static var haloIn: Double { noteIn + entranceStagger }
    static var haloBreathFrom: Double { haloIn + PillieMotion.profile(for: .entrance).duration }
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
