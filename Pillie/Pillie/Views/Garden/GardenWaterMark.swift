import SwiftUI

/// The mark on a pot's face while the can holds water: an empty drop on a plant still waiting for
/// it, which fills as water reaches the soil, and a tick on one that has had today's.
enum GardenWaterMark: Equatable {
    /// `filled` is how much of the water it needs has soaked in, 0...1.
    case waiting(filled: Double)
    /// `since` is how long ago it drank, nil for a plant that had drunk before the wall was shown.
    /// `leaving` runs 0...1 as the mark fades once every plant has drunk.
    case watered(since: TimeInterval?, leaving: Double)

    /// The tick pops in on the Reward spring, stays, then fades.
    static let turn: TimeInterval = 0.35
    static let linger: TimeInterval = 1.6
    static let fade: TimeInterval = 0.3

    private static let water = Color(hex: "#3d94c9")
    private static let line = Color(hex: "#31617f")
    private static let reward = Spring(response: 0.35, dampingRatio: 0.6)

    /// Drawn on the middle of the pot's face, a little over a third of the pot wide.
    func draw(on pot: CGRect, calm: Bool, in context: inout GraphicsContext) {
        var mark = context
        mark.translateBy(x: pot.midX, y: pot.minY + pot.height * 0.57)
        let r = pot.width * 0.19
        let disc = Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r))
        switch self {
        case .waiting(let filled):
            mark.fill(disc, with: .color(PillieTheme.cardWhite))
            mark.stroke(disc, with: .color(Self.line.opacity(0.55)), lineWidth: r * 0.14)
            let drop = Self.drop(r)
            if filled > 0.01 {
                var level = mark
                level.clip(to: drop)
                let box = drop.boundingRect
                level.fill(Path(CGRect(x: box.minX, y: box.maxY - box.height * filled, width: box.width, height: box.height)), with: .color(Self.water))
            }
            mark.stroke(drop, with: .color(Self.water), style: StrokeStyle(lineWidth: r * 0.17, lineJoin: .round))
        case .watered(let since, let leaving):
            mark.opacity = 1 - leaving
            if let since, since < Self.turn * 2 {
                if calm {
                    mark.opacity *= min(1, since / 0.16)
                } else {
                    let size = 0.5 + 0.5 * Self.reward.value(target: 1.0, time: since)
                    mark.scaleBy(x: size, y: size)
                }
            }
            mark.fill(disc, with: .color(Self.water))
            var tick = Path()
            tick.move(to: CGPoint(x: -r * 0.44, y: r * 0.04))
            tick.addLine(to: CGPoint(x: -r * 0.12, y: r * 0.36))
            tick.addLine(to: CGPoint(x: r * 0.46, y: -r * 0.3))
            mark.stroke(tick, with: .color(.white), style: StrokeStyle(lineWidth: r * 0.24, lineCap: .round, lineJoin: .round))
        }
    }

    private static func drop(_ r: CGFloat) -> Path {
        let belly = CGPoint(x: 0, y: r * 0.16), b = r * 0.4, tip = CGPoint(x: 0, y: -r * 0.62)
        var path = Path()
        path.move(to: tip)
        path.addCurve(to: CGPoint(x: b, y: belly.y), control1: CGPoint(x: r * 0.1, y: -r * 0.34), control2: CGPoint(x: b, y: -r * 0.12))
        path.addArc(center: belly, radius: b, startAngle: .zero, endAngle: .degrees(180), clockwise: false)
        path.addCurve(to: tip, control1: CGPoint(x: -b, y: -r * 0.12), control2: CGPoint(x: -r * 0.1, y: -r * 0.34))
        path.closeSubpath()
        return path
    }
}
