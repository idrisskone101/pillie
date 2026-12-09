import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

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
    /// the left goes to the next pot on the right.
    func landing(fromSlide slide: CGFloat, velocity: CGFloat) -> Int {
        guard abs(velocity) > Self.flick else { return column(atSlide: slide) }
        let columns = 0..<Garden.potsPerShelf
        if velocity < 0 {
            return columns.first { stop(column: $0) > slide + 1 } ?? Garden.potsPerShelf - 1
        }
        return columns.last { stop(column: $0) < slide - 1 } ?? 0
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

    /// A touch that starts on the pots or the board slides the shelf. One that starts above the
    /// soil is on the plants.
    func slides(fromScreenY y: CGFloat, slide: CGFloat) -> Bool {
        y >= camera(slide: slide).screen(layout.soilPoint(pot(column: 0))).y
    }
}
