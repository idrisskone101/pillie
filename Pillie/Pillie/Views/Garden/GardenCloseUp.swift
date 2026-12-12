import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// One shelf stepped closer to, from board section 7 (`phC` and the step closer player in
/// `plants-r5/board/app.js`). The board draws the close shelf 858 wide on a 390 pt phone, so it
/// is the wall's shelf at a little over twice the size and 2.2 screens wide. It slides sideways
/// and rests with a pot in the middle, or as near the middle as the ends of the shelf allow.
struct GardenCloseUp: Equatable {
    static let boardWidth: CGFloat = 858
    /// Touch down dips the shelf to this.
    static let dip: CGFloat = 0.97
    /// Under the shelf, bottom up: the tools, the dots, the pot labels, and the gap between the
    /// labels and the board (`.tray.big`, `.cdots`, `.plab`, `labY`).
    static let bottomInset: CGFloat = 44
    static let trayHeight: CGFloat = 104
    static let dotsHeight: CGFloat = 17
    static let labelHeight: CGFloat = 24
    static let labelGap: CGFloat = 7
    /// The can in the hand up close (`canAt` in the close watering scene), on a 390 pt phone.
    static let canWidth: CGFloat = 134
    /// A release faster than this goes to the next pot that way (MOTION.md, a fold driven by the finger).
    static let flick: CGFloat = 500

    let layout: GardenLayout
    let shelf: Int
    /// The screen the shelf comes forward on.
    let screen: CGSize

    /// The close shelf against the same shelf on the wall.
    var scale: CGFloat {
        guard layout.unit > 0 else { return 1 }
        return screen.width / GardenLayout.boardPhoneWidth * Self.boardWidth / GardenLayout.boardPhoneWidth / layout.unit
    }

    /// The can's width in the scene, which the close view draws `scale` times larger.
    var canWidth: CGFloat { Self.canWidth * screen.width / GardenLayout.boardPhoneWidth / scale }

    var maxSlide: CGFloat { max(0, layout.rowWidth * scale - screen.width) }

    /// Where the bottom of the board rests on screen.
    var floor: CGFloat {
        screen.height - Self.bottomInset - Self.trayHeight - Self.dotsHeight - Self.labelHeight - Self.labelGap
    }

    func pot(column: Int) -> Int { shelf * Garden.potsPerShelf + column }

    /// The pot nearest a point on the wall.
    func column(atSceneX x: CGFloat) -> Int {
        (0..<Garden.potsPerShelf).min { abs(layout.potCenterX(column: $0) - x) < abs(layout.potCenterX(column: $1) - x) } ?? 0
    }

    /// How far the shelf is slid when `column` rests in the middle.
    func stop(column: Int) -> CGFloat {
        let middle = (layout.potCenterX(column: column) - layout.rowX) * scale - screen.width / 2
        return min(max(middle, 0), maxSlide)
    }

    /// The pot whose resting place is nearest.
    func column(atSlide slide: CGFloat) -> Int {
        (0..<Garden.potsPerShelf).min { abs(stop(column: $0) - slide) < abs(stop(column: $1) - slide) } ?? 0
    }

    /// Where a slide let go at `slide` comes to rest. `velocity` is the finger's, so a flick to
    /// the left goes on to the right. A flick goes at least one pot on, and as far as the shelf
    /// would glide at the finger's speed, as a scroll view's fast deceleration carries it.
    func landing(fromSlide slide: CGFloat, velocity: CGFloat) -> Int {
        guard abs(velocity) > Self.flick else { return column(atSlide: slide) }
        let columns = 0..<Garden.potsPerShelf
        let glided = column(atSlide: slide - velocity * Self.glide)
        if velocity < 0 {
            let next = columns.first { stop(column: $0) > slide + 1 } ?? Garden.potsPerShelf - 1
            return max(next, glided)
        }
        let next = columns.last { stop(column: $0) < slide - 1 } ?? 0
        return min(next, glided)
    }

    /// Seconds of the finger's speed a flick glides on: UIScrollView's fast deceleration rate,
    /// 0.99 a millisecond, carries a scroll `v × 0.99 / (1 − 0.99) / 1000` points.
    static let glide: CGFloat = 0.099

    /// How far the shelf is slid under a finger that dragged it `dragged`. Past either end it
    /// gives less and less, as a scroll view's edge does, and settles back on release.
    func slide(dragged: CGFloat) -> CGFloat {
        let width = max(screen.width, 1)
        func give(_ over: CGFloat) -> CGFloat { (1 - 1 / (over * 0.55 / width + 1)) * width }
        if dragged < 0 { return -give(-dragged) }
        if dragged > maxSlide { return maxSlide + give(dragged - maxSlide) }
        return dragged
    }

    /// The spring that settles a let-go shelf: Surface close (`docs/design/MOTION.md`), starting
    /// from the finger's speed. The shelf fills the screen, so it settles without a visible bounce:
    /// the start is no faster than lands on the pot without passing it.
    static func settle(fingerVelocity: CGFloat, distance: CGFloat) -> (stiffness: Double, damping: Double, initialVelocity: Double) {
        let response = 0.42, dampingRatio = 0.9
        let stiffness = pow(2 * .pi / response, 2)
        let calm = stiffness.squareRoot()
        let toward = distance == 0 ? 0 : Double(-fingerVelocity / distance)
        return (stiffness, 2 * dampingRatio * calm, min(max(toward, -calm), calm))
    }

    /// The shelf up close, slid `slide` to the left.
    func camera(slide: CGFloat) -> GardenCamera {
        let scale = scale
        let bottom = layout.rowTop(shelf) + layout.rowHeight
        return GardenCamera(scale: scale, offset: CGPoint(x: -layout.rowX * scale - slide, y: floor - bottom * scale))
    }

    /// The shelf on its way: `travel` 0 is its place on the wall, whose scene starts at `wallOrigin`,
    /// and 1 is up close. It grows about the soil of the pot in `column`, which moves in a straight
    /// line between its two places. `press` is how far a finger has dipped it.
    func camera(travel: CGFloat, press: CGFloat, slide: CGFloat, column: Int, wallOrigin: CGPoint) -> GardenCamera {
        let near = camera(slide: slide)
        let pressed = 1 - (1 - Self.dip) * press
        let scale = pressed + (near.scale - pressed) * travel
        let anchor = layout.soilPoint(pot(column: column))
        let from = CGPoint(x: wallOrigin.x + anchor.x, y: wallOrigin.y + anchor.y)
        let to = near.screen(anchor)
        return GardenCamera(scale: scale, offset: CGPoint(
            x: from.x + (to.x - from.x) * travel - anchor.x * scale,
            y: from.y + (to.y - from.y) * travel - anchor.y * scale
        ))
    }

    /// Where a pot stands on screen up close.
    func potFrame(column: Int, slide: CGFloat) -> CGRect {
        let near = camera(slide: slide)
        let frame = layout.potFrame(pot(column: column))
        let origin = near.screen(frame.origin)
        return CGRect(x: origin.x, y: origin.y, width: frame.width * near.scale, height: frame.height * near.scale)
    }

    /// The middle of a pot's label, under the board.
    func labelCenter(column: Int, slide: CGFloat) -> CGPoint {
        let x = camera(slide: slide).screen(CGPoint(x: layout.potCenterX(column: column), y: 0)).x
        return CGPoint(x: x, y: floor + Self.labelGap + Self.labelHeight / 2)
    }
}

/// How the scene is put on screen: a scene point is scaled, then moved.
struct GardenCamera: Equatable {
    var scale: CGFloat = 1
    var offset: CGPoint = .zero

    func screen(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x * scale + offset.x, y: point.y * scale + offset.y)
    }

    func scene(_ point: CGPoint) -> CGPoint {
        CGPoint(x: (point.x - offset.x) / scale, y: (point.y - offset.y) / scale)
    }
}
