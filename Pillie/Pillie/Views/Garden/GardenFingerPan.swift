import SwiftUI
import UIKit

/// A finger brushing the plants while the wall can still scroll. From iOS 18 a SwiftUI drag on
/// scrolling content holds the scroll still, so there a pan recognizes alongside it. Points are in
/// the space of the view this is attached to.
struct GardenFingerTouch: ViewModifier {
    let onMove: (CGPoint, CGVector) -> Void
    let onLift: () -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(GardenFingerPan(onMove: onMove, onLift: onLift))
        } else {
            content.simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { onMove($0.location, CGVector(dx: $0.velocity.width, dy: $0.velocity.height)) }
                    .onEnded { _ in onLift() }
            )
        }
    }
}

@available(iOS 18.0, *)
private struct GardenFingerPan: UIGestureRecognizerRepresentable {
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
