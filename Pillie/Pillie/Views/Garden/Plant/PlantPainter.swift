import SwiftUI

/// Draws rigs and water into a `Canvas`, ink and watercolour, the way the prototype paints them.
enum PlantPainter {
    /// Poses the rig and draws it, then its water beads and soil crumbs, at its place in the scene.
    static func draw(_ rig: PlantRig, at placement: RigPlacement, in context: inout GraphicsContext) {
        var ctx = context
        ctx.translateBy(x: placement.soil.x, y: placement.soil.y)
        ctx.scaleBy(x: placement.scale, y: placement.scale)
        let paths = partPaths(rig.parts)
        for item in rig.pose() {
            switch item {
            case .tube(let tube): drawTube(tube, in: ctx)
            case .leaf(let leaf): drawLeaf(leaf, parts: rig.parts, paths: paths, in: ctx)
            case .rigid(let rigid): drawRigid(rigid, parts: rig.parts, paths: paths, in: ctx)
            case .cup(let cup): drawCup(cup, in: ctx)
            }
        }
        for bead in rig.beadMarks { drawBead(bead, in: ctx) }
        for crumb in rig.soilCrumbs {
            let r = crumb.radius
            let rect = CGRect(x: crumb.center.x - r * 1.4, y: crumb.center.y - r, width: r * 2.8, height: r * 2)
            ctx.fill(Path(ellipseIn: rect), with: .color(crumb.dark ? soilDark : soilLight))
        }
    }

    /// Falling drops and splash specks, already in scene space.
    static func draw(_ water: GardenWater, in context: inout GraphicsContext) {
        for d in water.drops where !d.done {
            let r = d.radius, speed = (d.velocity.x * d.velocity.x + d.velocity.y * d.velocity.y).squareRoot()
            let len = clamp(speed / 170, 1, 2.8)
            var ctx = context
            ctx.translateBy(x: d.position.x, y: d.position.y)
            ctx.rotate(by: .radians(atan2(d.velocity.y, d.velocity.x) - Double.pi / 2))
            var path = Path()
            path.move(to: CGPoint(x: 0, y: -r * len * 1.2))
            path.addQuadCurve(to: CGPoint(x: 0, y: r), control: CGPoint(x: r * 1.25, y: r * 0.2))
            path.addQuadCurve(to: CGPoint(x: 0, y: -r * len * 1.2), control: CGPoint(x: -r * 1.25, y: r * 0.2))
            ctx.fill(path, with: .color(dropFill))
            ctx.stroke(path, with: .color(dropLine), lineWidth: 0.9)
        }
        for speck in water.specks {
            var ctx = context
            ctx.opacity = clamp(speck.life * 4, 0, 1)
            let r = speck.radius
            let rect = CGRect(x: speck.position.x - r, y: speck.position.y - r, width: r * 2, height: r * 2)
            let tint: Color = switch speck.tint {
            case .soil: Color(hex: "#6b4a36")
            case .water: dropFill
            case .shelf: Color(hex: "#9cc9e6")
            }
            ctx.fill(Path(ellipseIn: rect), with: .color(tint))
        }
    }

    // MARK: Pieces

    private static func drawTube(_ tube: PoseTube, in ctx: GraphicsContext) {
        let s = tube.samples, m = tube.count, line = clamp(tube.w0 * 0.24, 1.25, 1.8)
        var outerL: [CGPoint] = [], outerR: [CGPoint] = [], innerL: [CGPoint] = [], innerR: [CGPoint] = []
        outerL.reserveCapacity(m); outerR.reserveCapacity(m); innerL.reserveCapacity(m); innerR.reserveCapacity(m)
        for k in 0..<m {
            let kk = Double(k), t = kk / Double(m - 1)
            let w = lerp(tube.w0, tube.w1, t) * (1 + 0.1 * (hash01(kk + tube.seed) - 0.5))
            let x = s[k * 3], y = s[k * 3 + 1], a = s[k * 3 + 2], nx = cos(a), ny = sin(a), hw = w / 2
            let hi = max(0.4, hw - line * (1 + 0.3 * (hash01(kk * 3.1 + tube.seed) - 0.5)))
            outerL.append(CGPoint(x: x - nx * hw, y: y - ny * hw))
            outerR.append(CGPoint(x: x + nx * hw, y: y + ny * hw))
            innerL.append(CGPoint(x: x - nx * hi, y: y - ny * hi))
            innerR.append(CGPoint(x: x + nx * hi, y: y + ny * hi))
        }
        ctx.fill(ribbon(outerL, outerR), with: .color(ink))
        ctx.fill(ribbon(innerL, innerR), with: .color(paint("#8ea83a", tube.dryness)))
        func strip(_ f0: Double, _ f1: Double, _ hex: String, _ alpha: Double) {
            let a = zip(innerL, innerR).map { mixPoint($0, $1, f0) }, b = zip(innerL, innerR).map { mixPoint($0, $1, f1) }
            var c = ctx
            c.opacity = alpha
            c.fill(ribbon(a, b), with: .color(paint(hex, tube.dryness)))
        }
        strip(0.08, 0.42, "#b9c95c", 0.85)
        strip(0.74, 1, "#6c8a2a", 0.6)
    }

    private static func drawLeaf(_ leaf: PoseLeaf, parts: PlantParts, paths: [[Path]], in context: GraphicsContext) {
        let part = parts[leaf.part], tab = leaf.spine
        if leaf.drawsRigid {
            var ctx = context
            ctx.translateBy(x: tab[0], y: tab[1])
            ctx.rotate(by: .radians(atan2(tab[36] - tab[0], tab[1] - tab[37])))
            ctx.scaleBy(x: leaf.scale * leaf.flip, y: leaf.scale)
            fillLayers(part, paths[leaf.part.rawValue], dryness: leaf.dryness, ripeness: nil, in: ctx)
            return
        }
        for layer in part.layers {
            var path = Path()
            for sub in layer.subpaths {
                path.move(to: warp(leaf, sub[0], sub[1]))
                var k = 2
                while k + 5 < sub.count {
                    path.addCurve(to: warp(leaf, sub[k + 4], sub[k + 5]), control1: warp(leaf, sub[k], sub[k + 1]),
                                  control2: warp(leaf, sub[k + 2], sub[k + 3]))
                    k += 6
                }
                path.closeSubpath()
            }
            context.fill(path, with: .color(layer.isInk ? ink : paint(layer.fill, leaf.dryness)), style: evenOdd)
        }
    }

    /// Bends a part-space point along the leaf's spine: part y runs from base (0) to tip (-L), part x goes sideways.
    private static func warp(_ leaf: PoseLeaf, _ px: Double, _ py: Double) -> CGPoint {
        let tab = leaf.spine, n = 12, sc = leaf.scale
        let u = clamp((-py * sc) / (leaf.length == 0 ? 1 : leaf.length), -0.2, 1.2) * Double(n)
        let i = min(max(Int(floor(u)), 0), n - 1), f = u - Double(i), o = i * 3
        let x = tab[o] + (tab[o + 3] - tab[o]) * f, y = tab[o + 1] + (tab[o + 4] - tab[o + 1]) * f
        let th = tab[o + 2] + (tab[o + 5] - tab[o + 2]) * f, lat = px * sc * leaf.flip
        return CGPoint(x: x + cos(th) * lat, y: y + sin(th) * lat)
    }

    private static func drawRigid(_ rigid: PoseRigid, parts: PlantParts, paths: [[Path]], in context: GraphicsContext) {
        var ctx = context
        ctx.translateBy(x: rigid.position.x, y: rigid.position.y)
        ctx.rotate(by: .radians(rigid.rotation))
        ctx.scaleBy(x: rigid.sx, y: rigid.sy)
        if rigid.offsetX != 0 { ctx.translateBy(x: rigid.offsetX, y: 0) }
        fillLayers(parts[rigid.part], paths[rigid.part.rawValue], dryness: rigid.dryness, ripeness: rigid.ripeness, in: ctx)
    }

    private static func drawCup(_ cup: PoseCup, in ctx: GraphicsContext) {
        ctx.fill(circle(cup.center, cup.radius + 1.3), with: .color(ink))
        ctx.fill(circle(cup.center, cup.radius), with: .color(paint("#8ea83a", cup.dryness)))
    }

    private static func drawBead(_ bead: BeadMark, in context: GraphicsContext) {
        let r = bead.radius
        var ctx = context
        ctx.translateBy(x: bead.center.x, y: bead.center.y)
        ctx.rotate(by: .radians(bead.angle))
        let body = Path(ellipseIn: CGRect(x: -r * 1.25, y: -r, width: r * 2.5, height: r * 2))
        ctx.fill(body, with: .color(beadFill))
        ctx.stroke(body, with: .color(dropLine), lineWidth: 0.9)
        context.fill(circle(Vec2(x: bead.center.x - r * 0.35, y: bead.center.y - r * 0.35), r * 0.3), with: .color(.white))
    }

    private static func fillLayers(_ part: PlantPart, _ paths: [Path], dryness: Double, ripeness: Double?,
                                   in ctx: GraphicsContext) {
        for (layer, path) in zip(part.layers, paths) {
            let color = layer.isInk ? ink : paint(layer.fill, dryness, ripeness)
            ctx.fill(path, with: .color(color), style: evenOdd)
        }
    }

    // MARK: Paths and colours

    private static var cachedPaths: [[Path]] = []

    /// Each part layer's path in part space, built once.
    private static func partPaths(_ parts: PlantParts) -> [[Path]] {
        if !cachedPaths.isEmpty { return cachedPaths }
        cachedPaths = PartName.allCases.map { name in
            parts[name].layers.map { layer in
                var path = Path()
                for sub in layer.subpaths {
                    path.move(to: CGPoint(x: sub[0], y: sub[1]))
                    var k = 2
                    while k + 5 < sub.count {
                        path.addCurve(to: CGPoint(x: sub[k + 4], y: sub[k + 5]), control1: CGPoint(x: sub[k], y: sub[k + 1]),
                                      control2: CGPoint(x: sub[k + 2], y: sub[k + 3]))
                        k += 6
                    }
                    path.closeSubpath()
                }
                return path
            }
        }
        return cachedPaths
    }

    private static func ribbon(_ a: [CGPoint], _ b: [CGPoint]) -> Path {
        var path = Path()
        guard let first = a.first else { return path }
        path.move(to: first)
        for p in a.dropFirst() { path.addLine(to: p) }
        for p in b.reversed() { path.addLine(to: p) }
        path.closeSubpath()
        return path
    }

    private static func mixPoint(_ a: CGPoint, _ b: CGPoint, _ t: Double) -> CGPoint {
        CGPoint(x: lerp(a.x, b.x, t), y: lerp(a.y, b.y, t))
    }

    private static func circle(_ c: Vec2, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r, width: r * 2, height: r * 2))
    }

    private static func paint(_ hex: String, _ dryness: Double, _ ripeness: Double? = nil) -> Color {
        let c = PlantColor.paint(hex, dryness: dryness, ripeness: ripeness)
        return Color(.sRGB, red: c.r / 255, green: c.g / 255, blue: c.b / 255, opacity: 1)
    }

    private static let evenOdd = FillStyle(eoFill: true)
    private static let ink = Color(hex: "#1d1c19")
    private static let soilDark = Color(hex: "#3a2a20")
    private static let soilLight = Color(hex: "#5b4030")
    private static let dropFill = Color(hex: "#a9d6ee")
    private static let dropLine = Color(hex: "#31617f")
    private static let beadFill = Color(.sRGB, red: 176 / 255, green: 220 / 255, blue: 244 / 255, opacity: 0.92)
}
