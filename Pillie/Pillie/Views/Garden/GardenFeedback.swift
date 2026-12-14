import CoreHaptics
import UIKit

/// The garden's touch language, by the prototype's names (`HAP` in the engine): a tick when a
/// finger meets a leaf, a tap for every drop that lands, and when a plant drinks a soft knock as it
/// perks up, a medium one as it grows, and the success beat as a bloom opens. The shears snip
/// with a rigid knock. Stepping back from a shelf is a soft tap as it sets off and a light one
/// as it settles on the wall. The wall scrolling on one shelf is a light tap too.
@MainActor
final class GardenFeedback {
    private let selection = UISelectionFeedbackGenerator()
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let notification = UINotificationFeedbackGenerator()
    private var lastBrush: TimeInterval = 0

    /// Plays the drops. Nil on hardware without it, where the soft generator stands in.
    private var engine: CHHapticEngine?

    func prepare() {
        selection.prepare()
        soft.prepare()
        light.prepare()
        startEngine()
    }

    private func startEngine() {
        guard engine == nil, CHHapticEngine.capabilitiesForHardware().supportsHaptics, let engine = try? CHHapticEngine() else { return }
        engine.playsHapticsOnly = true
        engine.isAutoShutdownEnabled = true
        engine.resetHandler = { [weak engine] in try? engine?.start() }
        guard (try? engine.start()) != nil else { return }
        self.engine = engine
    }

    func brush() {
        let now = CACurrentMediaTime()
        guard now - lastBrush > 0.06 else { return }
        lastBrush = now
        selection.selectionChanged()
    }

    /// The wall has moved on one shelf.
    func shelfStep() {
        light.impactOccurred(intensity: 0.8)
        light.prepare()
    }

    func lift() {
        soft.impactOccurred()
    }

    /// The shelf sets off home. Readies the tap for its landing, a third of a second on.
    func stepsBack() {
        soft.impactOccurred()
        light.prepare()
    }

    /// The shelf is seated on the wall again.
    func seated() {
        light.impactOccurred()
    }

    /// One tap for each drop that landed this frame, spread over the frame so two never land as
    /// one. A drop on a leaf is crisp, one in the soil dull, one on the board a light click, and a
    /// bigger drop lands harder. Rain lands more drops than a hand can tell apart, so a frame
    /// plays four at most.
    func patter(_ landings: [WaterEvents.Landing], over frame: TimeInterval) {
        let landings = landings.prefix(4)
        guard !landings.isEmpty else { return }
        guard let engine else {
            soft.impactOccurred(intensity: 0.35)
            return
        }
        let events = landings.enumerated().map { index, landing in
            let size = Float(min(1, max(0, (landing.radius - 1.2) / 1.2)))
            let (intensity, sharpness): (Float, Float) = switch landing.on {
            case .plant: (0.42 + 0.28 * size, 0.55)
            case .soil: (0.5 + 0.3 * size, 0.15)
            case .shelf: (0.3 + 0.15 * size, 0.85)
            }
            return CHHapticEvent(
                eventType: .hapticTransient,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: intensity),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: sharpness),
                ],
                relativeTime: frame * Double(index) / Double(landings.count)
            )
        }
        do {
            let player = try engine.makePlayer(with: CHHapticPattern(events: events, parameters: []))
            do {
                try player.start(atTime: CHHapticTimeImmediate)
            } catch {
                // The engine stops when it has been idle and when the app leaves the foreground.
                try engine.start()
                try player.start(atTime: CHHapticTimeImmediate)
            }
        } catch {
            soft.impactOccurred(intensity: 0.35)
        }
    }

    /// What one drink did to a plant.
    enum Drink {
        case perkedUp, grew, bloomed
    }

    func drank(_ drink: Drink) {
        switch drink {
        case .perkedUp: soft.impactOccurred()
        case .grew: medium.impactOccurred()
        case .bloomed: notification.notificationOccurred(.success)
        }
    }

    func rainStarts() {
        soft.impactOccurred()
    }

    func planted() {
        medium.impactOccurred()
    }

    func shelfOpened() {
        notification.notificationOccurred(.success)
    }

    func prepareSnip() {
        rigid.prepare()
        medium.prepare()
    }

    func snip() {
        rigid.impactOccurred()
    }

    /// A pot cut clear at the soil.
    func cleared() {
        medium.impactOccurred()
    }

    func refused() {
        notification.notificationOccurred(.warning)
    }
}
