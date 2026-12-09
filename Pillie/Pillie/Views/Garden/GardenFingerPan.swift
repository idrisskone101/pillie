import SwiftUI
import UIKit

/// A finger brushing the plants. A SwiftUI drag on the wall holds its scroll still, so this pan
/// recognizes alongside the scroll. Points are in the space of the view it is attached to.
struct GardenFingerPan: UIGestureRecognizerRepresentable {
    let onMove: (CGPoint, CGVector) -> Void
    let onLift: () -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    func makeUIGestureRecognizer(context: Context) -> UIPanGestureRecognizer {
        let pan = UIPanGestureRecognizer()
        pan.delegate = context.coordinator
        pan.cancelsTouchesInView = false
        return pan
    }

    func handleUIGestureRecognizerAction(_ recognizer: UIPanGestureRecognizer, context: Context) {
        switch recognizer.state {
        case .began, .changed:
            let velocity = recognizer.velocity(in: recognizer.view)
            onMove(context.converter.localLocation, CGVector(dx: velocity.x, dy: velocity.y))
        case .ended, .cancelled, .failed:
            onLift()
        default:
            break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
