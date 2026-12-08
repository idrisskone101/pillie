import CoreGraphics

/// Where the shelves, pots and plants sit, from the board "Pot size and shelves".
/// The first shelf is the lowest. Later shelves open above it.
struct GardenLayout: Equatable {
    /// One number sizes everything on the shelves. 1 is three pots across a phone, 0.72 is four.
    static let size: CGFloat = 0.72
    static let nextShelfHeight: CGFloat = 84

    let width: CGFloat
    let shelves: Int
    /// Room above the top shelf for the outline of the next one.
    let showsNextShelf: Bool
    /// The area the shelves sit at the bottom of. Taller than the shelves when they all fit on screen.
    let minHeight: CGFloat

    var rowHeight: CGFloat { 196 * Self.size }
    var potSize: CGSize { CGSize(width: 86 * Self.size, height: 86 * Self.size * 218 / 223) }
    var plankSize: CGSize { CGSize(width: width - 8, height: (width - 8) * 89 / 1098) }
    var plantScale: CGFloat { 0.44 * Self.size }
    var potCount: Int { shelves * Garden.potsPerShelf }

    var shelvesHeight: CGFloat {
        CGFloat(shelves) * rowHeight + (showsNextShelf ? Self.nextShelfHeight : 0)
    }

    var height: CGFloat { max(minHeight, shelvesHeight) }

    func plankFrame(shelf: Int) -> CGRect {
        let top = height - CGFloat(shelf) * rowHeight - plankSize.height - 2 * Self.size
        return CGRect(x: (width - plankSize.width) / 2, y: top, width: plankSize.width, height: plankSize.height)
    }

    func potFrame(_ pot: Int) -> CGRect {
        let shelf = pot / Garden.potsPerShelf
        let column = CGFloat(pot % Garden.potsPerShelf)
        let centerX = width * (2 * column + 1) / CGFloat(2 * Garden.potsPerShelf)
        let top = plankFrame(shelf: shelf).minY + 7 * Self.size - potSize.height
        return CGRect(x: centerX - potSize.width / 2, y: top, width: potSize.width, height: potSize.height)
    }

    /// Where a plant comes out of the soil.
    func soilPoint(_ pot: Int) -> CGPoint {
        let frame = potFrame(pot)
        return CGPoint(x: frame.midX, y: frame.minY + 21 * Self.size)
    }

    /// The pot whose plant, or whose empty soil, is nearest a point in the scene.
    func nearestPot(to point: CGPoint, within reach: CGFloat) -> Int? {
        let nearest = (0..<potCount).min {
            distance(from: point, toPot: $0) < distance(from: point, toPot: $1)
        }
        guard let nearest, distance(from: point, toPot: nearest) <= reach else { return nil }
        return nearest
    }

    private func distance(from point: CGPoint, toPot pot: Int) -> CGFloat {
        let frame = potFrame(pot)
        return hypot(point.x - frame.midX, point.y - frame.midY)
    }
}
