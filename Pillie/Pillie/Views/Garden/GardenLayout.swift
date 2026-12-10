import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#endif

/// Where the shelves, pots and plants sit, from the board "The garden wall" (`phA`, `wrow` and the
/// wall scene in `plants-r5/board/`). The board draws a shelf row 390 wide and 112 tall and shows
/// it at 105/112, so on a 390 pt phone a row is 105 pt and a pot 43 pt. `unit` is one board pixel
/// in points. Shelf 0 is the lowest. Later shelves open above it.
struct GardenLayout: Equatable {
    static let boardPhoneWidth: CGFloat = 390
    static let pitch: CGFloat = 112
    static let shownScale: CGFloat = 105 / 112
    static let shelvesInView = 4
    /// The wall scene (`gen.py` WALL, `render.js`): margin beside the board, scene height, how far
    /// the scene reaches below the row, the board's vertical squash, pot width and plant scale.
    static let margin: CGFloat = 4
    static let sceneHeight: CGFloat = 212
    static let below: CGFloat = 14
    static let squash: CGFloat = 0.8
    static let potWidth: CGFloat = 46
    static let plantScale: CGFloat = 0.27
    /// `.lockrow`, which the board does not scale with the rows.
    static let lockRowHeight: CGFloat = 58
    /// `canAt` in the watering scenes.
    static let canWidth: CGFloat = 84
    /// A shelf this far out of view still counts as in view (the board's 3 px).
    static let slack: CGFloat = 3

    /// The board picture `plank2` (1498 x 170): its back edge, front edge and top face, as shares of its height.
    enum Board {
        static let aspect: CGFloat = 170.0 / 1498
        static let back: CGFloat = 0.085
        static let front: CGFloat = 0.59
        static let surface: CGFloat = 0.335
    }

    /// The pot picture `pot2` (374 x 397): the foot of the pot and the soil, as shares of its height.
    enum Pot {
        static let aspect: CGFloat = 397.0 / 374
        static let foot: CGFloat = 348.0 / 397
        static let soil: CGFloat = 68.0 / 397
    }

    /// Where the outline of the next shelf goes. It sits above the top shelf, or, when the open
    /// shelves just fill the wall and it would make the wall scroll, in a pin at the top.
    enum LockPlace: Equatable {
        case none, row, pin
    }

    let width: CGFloat
    let shelves: Int
    let hasLockedShelf: Bool
    /// The height of the wall on screen.
    let viewport: CGFloat

    static let empty = GardenLayout(width: 0, shelves: 1, hasLockedShelf: false, viewport: 0)

    /// Board pixels to points. Sized by width as the board is, but smaller where that keeps four
    /// whole shelves on screen, and never below 85 percent of the width's size, unless the wall is
    /// shorter than one shelf, as under the largest text: then one whole shelf fills it.
    var unit: CGFloat {
        let byWidth = width / Self.boardPhoneWidth * Self.shownScale
        let byHeight = viewport / (CGFloat(Self.shelvesInView) * Self.pitch)
        let fitted = max(byWidth * 0.85, min(byWidth, byHeight))
        return viewport > 0 ? min(fitted, viewport / Self.pitch) : fitted
    }

    var rowHeight: CGFloat { Self.pitch * unit }
    var rowWidth: CGFloat { Self.boardPhoneWidth * unit }
    var potSize: CGSize { CGSize(width: Self.potWidth * unit, height: Self.potWidth * unit * Pot.aspect) }
    var plantScale: CGFloat { Self.plantScale * unit }
    var canWidth: CGFloat { Self.canWidth * unit }
    /// How far a grown plant may reach above the top of its row (`sceneBox`).
    var plantRoom: CGFloat { (Self.sceneHeight - Self.below - Self.pitch) * unit }
    var potCount: Int { shelves * Garden.potsPerShelf }
    var lockRowHeight: CGFloat { Self.lockRowHeight * unit / Self.shownScale }

    var lockPlace: LockPlace {
        guard hasLockedShelf else { return .none }
        let rows = CGFloat(shelves) * rowHeight
        return rows <= viewport && rows + lockRowHeight > viewport ? .pin : .row
    }

    private var stackHeight: CGFloat {
        CGFloat(shelves) * rowHeight + (lockPlace == .row ? lockRowHeight : 0)
    }

    var scrolls: Bool { stackHeight > viewport + 0.5 }

    /// The whole wall. When it scrolls, the room left over above it (the board's `.apad`) lets it
    /// rest on whole shelves at the top as well as the bottom.
    var height: CGFloat {
        guard scrolls, rowHeight > 0 else { return viewport }
        return stackHeight + viewport.truncatingRemainder(dividingBy: rowHeight)
    }

    var maxOffset: CGFloat { max(0, height - viewport) }

    func rowTop(_ shelf: Int) -> CGFloat {
        height - CGFloat(shelf + 1) * rowHeight
    }

    var rowX: CGFloat { (width - rowWidth) / 2 }

    var lockRowFrame: CGRect {
        CGRect(x: 0, y: rowTop(shelves - 1) - lockRowHeight, width: width, height: lockRowHeight)
    }

    /// The board picture, before the squash.
    func plankFrame(shelf: Int) -> CGRect {
        let boardWidth = (Self.boardPhoneWidth - 2 * Self.margin) * unit
        let boardHeight = boardWidth * Board.aspect
        return CGRect(x: rowX + Self.margin * unit, y: rowTop(shelf) + rowHeight - boardHeight * Self.squash, width: boardWidth, height: boardHeight)
    }

    /// The top face of the board, where the pots stand and loose pieces land.
    func surfaceY(shelf: Int) -> CGFloat {
        let plank = plankFrame(shelf: shelf)
        return plank.minY + plank.height * Board.surface * Self.squash
    }

    func potCenterX(column: Int) -> CGFloat {
        let boardWidth = Self.boardPhoneWidth - 2 * Self.margin
        return rowX + (Self.margin + boardWidth * (CGFloat(column) + 0.5) / CGFloat(Garden.potsPerShelf)) * unit
    }

    func potFrame(_ pot: Int) -> CGRect {
        let size = potSize
        let top = surfaceY(shelf: pot / Garden.potsPerShelf) - size.height * Pot.foot
        return CGRect(x: potCenterX(column: pot % Garden.potsPerShelf) - size.width / 2, y: top, width: size.width, height: size.height)
    }

    /// Where a plant comes out of the soil.
    func soilPoint(_ pot: Int) -> CGPoint {
        let frame = potFrame(pot)
        return CGPoint(x: frame.midX, y: frame.minY + frame.height * Pot.soil)
    }

    /// The shelf a can held with the finger at `y` pours on: the one whose pots the finger is on
    /// or just under. A finger a quarter of a row under a board still means that board, so she
    /// can hold the can below a pot and watch the water land.
    func shelf(pouredOnAt y: CGFloat) -> Int {
        guard rowHeight > 0 else { return 0 }
        let above = (surfaceY(shelf: 0) + rowHeight * 0.25 - y) / rowHeight
        return min(shelves - 1, max(0, Int(above.rounded(.down))))
    }

    /// What one shelf may draw on: its row, the board's shadow below it, and as far up as the
    /// board's scene reaches. A tall plant reaches the front of the shelf above and stops there.
    func sceneBox(shelf: Int) -> CGRect {
        let top = rowTop(shelf) + (Self.pitch - Self.sceneHeight + Self.below) * unit
        return CGRect(x: rowX, y: top, width: rowWidth, height: Self.sceneHeight * unit)
    }

    /// The shelves wholly in view when the wall is scrolled `offset` down from its top. The
    /// board hides a shelf that is only partly in view.
    func shelvesInView(atOffset offset: CGFloat) -> Range<Int> {
        let shown = (0..<shelves).filter {
            rowTop($0) - offset >= -Self.slack && rowTop($0) + rowHeight - offset <= viewport + Self.slack
        }
        guard let lowest = shown.first, let highest = shown.last else { return 0..<0 }
        return lowest..<(highest + 1)
    }

    /// The offsets the wall rests at, top first: the very top, then each offset at which the
    /// lowest shelf in view sits on the bottom edge.
    var stops: [CGFloat] {
        guard scrolls, rowHeight > 0 else { return [0] }
        return [0] + stride(from: maxOffset, to: 0.5, by: -rowHeight).reversed()
    }

    func restingOffset(near proposed: CGFloat) -> CGFloat {
        stops.min { abs($0 - proposed) < abs($1 - proposed) } ?? 0
    }

    /// Where a swipe let go at `current` comes to rest: the stop nearest `proposed`, and no
    /// further than the stops either side of `current`, so a flick never runs past a shelf.
    func restingOffset(near proposed: CGFloat, from current: CGFloat) -> CGFloat {
        let stops = stops
        let before = stops.last { $0 <= current - Self.slack } ?? 0
        let after = stops.first { $0 >= current + Self.slack } ?? maxOffset
        return min(max(restingOffset(near: proposed), before), after)
    }

    /// How much of a shelf shows at `offset`, from 0 to 1. At a stop a shelf wholly in view shows
    /// and any other is hidden, as on the board. Between two stops it is the share of the way, so
    /// a shelf that arrives or leaves fades as it slides. Past either end the wall stays as it rests there.
    func presence(of shelf: Int, atOffset offset: CGFloat) -> CGFloat {
        let stops = stops
        func shows(at stop: CGFloat) -> CGFloat { shelvesInView(atOffset: stop).contains(shelf) ? 1 : 0 }
        guard let next = stops.firstIndex(where: { $0 >= offset }) else { return shows(at: maxOffset) }
        guard next > 0 else { return shows(at: 0) }
        let share = (offset - stops[next - 1]) / (stops[next] - stops[next - 1])
        return shows(at: stops[next - 1]) * (1 - share) + shows(at: stops[next]) * share
    }
}
