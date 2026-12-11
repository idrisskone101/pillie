import SwiftUI
import UIKit

/// A finger on the plants while the wall can still scroll. From iOS 18 a SwiftUI drag on
/// scrolling content holds the scroll still, so there a UIKit press recognizes alongside it. Points are in
/// the space of the view this is attached to.
struct GardenFingerTouch: ViewModifier {
    let onMove: (CGPoint, CGVector) -> Void
    /// The finger's speed as it lifts.
    let onLift: (CGVector) -> Void

    func body(content: Content) -> some View {
        if #available(iOS 18.0, *) {
            content.gesture(GardenFingerPress(onMove: onMove, onLift: onLift))
        } else {
            content.simultaneousGesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { onMove($0.location, CGVector(dx: $0.velocity.width, dy: $0.velocity.height)) }
                    .onEnded { onLift(CGVector(dx: $0.velocity.width, dy: $0.velocity.height)) }
            )
        }
    }
}

@available(iOS 18.0, *)
private struct GardenFingerPress: UIGestureRecognizerRepresentable {
    let onMove: (CGPoint, CGVector) -> Void
    let onLift: (CGVector) -> Void

    func makeCoordinator(converter: CoordinateSpaceConverter) -> Coordinator { Coordinator() }

    /// A press that begins at once, so the plants feel the finger where it lands. A pan would only
    /// begin once the finger had moved, and then on top of a leaf.
    func makeUIGestureRecognizer(context: Context) -> UILongPressGestureRecognizer {
        let press = UILongPressGestureRecognizer()
        press.minimumPressDuration = 0
        press.delegate = context.coordinator
        press.cancelsTouchesInView = false
        return press
    }

    func handleUIGestureRecognizerAction(_ recognizer: UILongPressGestureRecognizer, context: Context) {
        let coordinator = context.coordinator
        switch recognizer.state {
        case .began, .changed:
            let point = context.converter.localLocation, now = CACurrentMediaTime()
            if recognizer.state == .began {
                coordinator.velocity = .zero
                coordinator.speed.reset()
            } else if let last = coordinator.last, now > last.time {
                let dt = now - last.time
                let raw = CGVector(dx: (point.x - last.point.x) / dt, dy: (point.y - last.point.y) / dt)
                coordinator.velocity = CGVector(dx: (coordinator.velocity.dx + raw.dx) / 2, dy: (coordinator.velocity.dy + raw.dy) / 2)
            }
            coordinator.last = (point, now)
            coordinator.speed.add(point, at: now)
            onMove(point, coordinator.velocity)
        case .ended, .cancelled, .failed:
            let now = CACurrentMediaTime()
            coordinator.last = nil
            coordinator.speed.add(context.converter.localLocation, at: now)
            onLift(coordinator.speed.velocity(at: now))
        default:
            break
        }
    }

    @MainActor
    final class Coordinator: NSObject, UIGestureRecognizerDelegate {
        var last: (point: CGPoint, time: CFTimeInterval)?
        var velocity = CGVector.zero
        var speed = GardenFingerSpeed()

        func gestureRecognizer(_ recognizer: UIGestureRecognizer, shouldRecognizeSimultaneouslyWith other: UIGestureRecognizer) -> Bool {
            true
        }
    }
}
