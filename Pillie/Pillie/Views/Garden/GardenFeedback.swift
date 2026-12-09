import UIKit

/// The garden's touch language, by the prototype's names (`HAP` in the engine): a tick when a
/// finger meets a leaf, a patter while water lands, and when a plant drinks a soft knock as it
/// perks up, a medium one as it grows, and the success beat as a bloom opens. The shears snip
/// with a rigid knock. Stepping back from a shelf is a soft tap as it sets off and a light one
/// as it settles on the wall.
@MainActor
final class GardenFeedback {
    private let selection = UISelectionFeedbackGenerator()
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let light = UIImpactFeedbackGenerator(style: .light)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
    private let rigid = UIImpactFeedbackGenerator(style: .rigid)
    private let notification = UINotificationFeedbackGenerator()
    private var lastBrush: TimeInterval = 0

    func prepare() {
        selection.prepare()
        soft.prepare()
    }

    func brush() {
        let now = CACurrentMediaTime()
        guard now - lastBrush > 0.06 else { return }
        lastBrush = now
        selection.selectionChanged()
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

    func patter() {
        soft.impactOccurred(intensity: 0.35)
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
