import UIKit

/// The garden's touch language: a tick when a finger meets a leaf, a patter while water lands,
/// a soft knock when a plant drinks, and the success beat for a bloom.
@MainActor
final class GardenFeedback {
    private let selection = UISelectionFeedbackGenerator()
    private let soft = UIImpactFeedbackGenerator(style: .soft)
    private let medium = UIImpactFeedbackGenerator(style: .medium)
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

    func patter() {
        soft.impactOccurred(intensity: 0.35)
    }

    func watered(bloomed: Bool) {
        if bloomed {
            notification.notificationOccurred(.success)
        } else {
            medium.impactOccurred(intensity: 0.7)
        }
    }

    func planted() {
        medium.impactOccurred()
    }

    func shelfOpened() {
        notification.notificationOccurred(.success)
    }

    func refused() {
        notification.notificationOccurred(.warning)
    }
}
