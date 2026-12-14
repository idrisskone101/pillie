import CoreHaptics
import UIKit

/// Plays the shake screen's haptics the moment a shake lands. The engine runs and every
/// pattern is built before the first shake, so a shake only starts a player.
final class ShakeHaptics {
    private var engine: CHHapticEngine?
    private var players: [CHHapticPatternPlayer] = []
    private let impact = UIImpactFeedbackGenerator(style: .heavy)
    private let success = UINotificationFeedbackGenerator()

    func prepare(shakes total: Int) {
        impact.prepare()
        guard engine == nil, CHHapticEngine.capabilitiesForHardware().supportsHaptics,
              let engine = try? CHHapticEngine() else { return }
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = false
        engine.resetHandler = { [weak engine] in try? engine?.start() }
        guard (try? engine.start()) != nil else { return }
        let built = (1...max(total, 1)).compactMap { shakes in
            try? engine.makePlayer(with: CHHapticPattern(
                events: ShakeHapticPattern(ShakeProgress(shakes: shakes, total: total)).taps.map { tap in
                    CHHapticEvent(
                        eventType: .hapticTransient,
                        parameters: [
                            CHHapticEventParameter(parameterID: .hapticIntensity, value: tap.intensity),
                            CHHapticEventParameter(parameterID: .hapticSharpness, value: tap.sharpness),
                        ],
                        relativeTime: tap.time
                    )
                },
                parameters: []
            ))
        }
        guard built.count == max(total, 1) else { return }
        self.engine = engine
        players = built
    }

    func shakeLanded(_ progress: ShakeProgress) {
        guard progress.shakes > 0 else { return }
        if progress.isDone { success.prepare() }
        guard players.indices.contains(progress.shakes - 1) else {
            impact.impactOccurred(intensity: CGFloat(ShakeHapticPattern(progress).taps[0].intensity))
            return
        }
        let player = players[progress.shakes - 1]
        do {
            try player.start(atTime: CHHapticTimeImmediate)
        } catch {
            // The engine stops when the app leaves the foreground.
            try? engine?.start()
            try? player.start(atTime: CHHapticTimeImmediate)
        }
    }

    /// The week has filled in.
    func revealed() {
        success.notificationOccurred(.success)
    }

    func stop() {
        engine?.stop()
        engine = nil
        players = []
    }
}

/// What one shake feels like: a jolt, then the contents settling.
struct ShakeHapticPattern: Equatable {
    struct Tap: Equatable {
        /// Seconds after the shake landed.
        let time: TimeInterval
        let intensity: Float
        let sharpness: Float
    }

    let taps: [Tap]

    /// The settle fits inside `ShakeDetectionManager`'s cooldown, so one shake never runs into the next.
    private static let settle: [(time: TimeInterval, share: Float)] = [(0.045, 0.55), (0.095, 0.38), (0.15, 0.22)]

    /// Each shake lands harder than the one before. The last is the pop: full strength and crisp.
    init(_ progress: ShakeProgress) {
        let jolt = progress.isDone ? 1 : 0.6 + 0.3 * Float(progress.shakes) / Float(max(progress.total, 1))
        taps = [Tap(time: 0, intensity: jolt, sharpness: progress.isDone ? 0.7 : 0.4)]
            + Self.settle.map { Tap(time: $0.time, intensity: jolt * $0.share, sharpness: 0.8) }
    }
}
