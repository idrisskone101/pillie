import SwiftUI

/// The board and the pots on it, ported as they are from the prototype's `glow`, `drawShelf` and
/// `drawPot` (swift-port-kit/engine/engine.js). Light comes from the upper left, so every shadow
/// falls down and to the right.
enum GardenShelfPainter {
    private static let wood = Color(red: 74 / 255, green: 50 / 255, blue: 30 / 255)
    private static let earth = Color(red: 58 / 255, green: 30 / 255, blue: 12 / 255)
    private static let drySoil = Color(hex: "C9A67C")
    private static let wetSoil = Color(hex: "22140D")

    /// One open shelf of the wall: the board and its five pots, without soil or plants.
    static func drawRow(_ shelf: Int, of layout: GardenLayout, in context: inout GraphicsContext) {
        let pots = (0..<Garden.potsPerShelf).map { shelf * Garden.potsPerShelf + $0 }
        drawShelf(
            layout.plankFrame(shelf: shelf), squash: GardenLayout.squash,
            pots: pots.map { layout.potFrame($0).midX }, potWidth: layout.potSize.width, in: &context
        )
        for pot in pots { drawPot(layout.potFrame(pot), in: &context) }
    }

    /// A board `plank.width` wide, its picture squashed to `squash` of its height, with a pot's
    /// shadows at each of `pots`.
    static func drawShelf(_ plank: CGRect, squash: CGFloat, pots: [CGFloat], potWidth pw: CGFloat, in context: inout GraphicsContext) {
        var shelf = context
        shelf.translateBy(x: 0, y: plank.minY)
        shelf.scaleBy(x: 1, y: squash)
        let x = plank.minX, w = plank.width, h = plank.height
        let back = h * GardenLayout.Board.back, front = h * GardenLayout.Board.front, surf = h * GardenLayout.Board.surface

        let under = CGRect(x: x + w * 0.025, y: h * 0.92, width: w * 0.97, height: w * 0.05)
        shelf.fill(Path(under), with: .linearGradient(
            Gradient(colors: [wood.opacity(0.22), wood.opacity(0)]),
            startPoint: CGPoint(x: 0, y: under.minY), endPoint: CGPoint(x: 0, y: under.maxY)
        ))
        for px in pots { glow(px + pw * 0.2, surf - pw * 0.52, pw * 0.56, pw * 0.64, 0.11, wood, in: &shelf) }
        shelf.draw(shelf.resolve(Image("GardenShelfBoard")), in: CGRect(x: x, y: 0, width: w, height: h))

        var top = shelf
        top.clip(to: Path { path in
            path.move(to: CGPoint(x: x + w * 0.03, y: back))
            path.addLine(to: CGPoint(x: x + w * 0.97, y: back))
            path.addLine(to: CGPoint(x: x + w, y: front))
            path.addLine(to: CGPoint(x: x, y: front))
            path.closeSubpath()
        })
        for px in pots {
            glow(px + pw * 0.34, surf + pw * 0.03, pw * 0.7, pw * 0.12, 0.3, earth, in: &top)
            glow(px + pw * 0.05, surf + pw * 0.04, pw * 0.5, pw * 0.1, 0.55, earth, in: &top)
        }
    }

    static func drawPot(_ frame: CGRect, in context: inout GraphicsContext) {
        context.draw(context.resolve(Image("GardenSaucerPot")), in: frame)
    }

    /// The soil drawn lighter as it dries and darker where water has just landed.
    static func drawSoil(of pot: CGRect, dryness: Double, wet: Double, in context: inout GraphicsContext) {
        let soilY = pot.minY + pot.height * GardenLayout.Pot.soil
        let soil = Path(ellipseIn: CGRect(
            x: pot.midX - pot.width * 0.368, y: soilY - pot.height * 0.064,
            width: pot.width * 0.736, height: pot.height * 0.128
        ))
        let dry = min(1, max(0, dryness / 2.4 - wet))
        if dry > 0.01 { context.fill(soil, with: .color(drySoil.opacity(dry * 0.5))) }
        if wet > 0.02 { context.fill(soil, with: .color(wetSoil.opacity(wet * 0.4))) }
    }

    private static func glow(_ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, _ alpha: Double, _ color: Color, in context: inout GraphicsContext) {
        guard rx > 0, ry > 0 else { return }
        var glow = context
        glow.translateBy(x: x, y: y)
        glow.scaleBy(x: 1, y: ry / rx)
        let stops: [Gradient.Stop] = [
            .init(color: color.opacity(alpha), location: 0),
            .init(color: color.opacity(alpha * 0.6), location: 0.55),
            .init(color: color.opacity(0), location: 1),
        ]
        glow.fill(
            Path(ellipseIn: CGRect(x: -rx, y: -rx, width: 2 * rx, height: 2 * rx)),
            with: .radialGradient(Gradient(stops: stops), center: .zero, startRadius: 0, endRadius: rx)
        )
    }
}
