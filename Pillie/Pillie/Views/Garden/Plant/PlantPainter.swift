import SwiftUI

/// Draws rigs and water into a `Canvas`, ink and watercolour, the way the prototype paints them.
enum PlantPainter {
    /// Draws the rig as it was last posed, with what sits around it: the seed it grew from, its cane,
    /// water beads, soil crumbs and any loose pieces. It changes nothing, so it can run any number of times a frame.
    static func draw(_ rig: PlantRig, at placement: RigPlacement, in context: inout GraphicsContext) {
        var ctx = context
        ctx.translateBy(x: placement.soil.x, y: placement.soil.y)
        ctx.scaleBy(x: placement.scale, y: placement.scale)
        let parts = rig.parts, scale = placement.scale
        if let start = rig.startMark { drawStart(start, parts: parts, in: ctx) }
        if let cane = rig.caneMark { drawCane(cane, scale: scale, in: ctx) }
        draw(rig.items, parts: parts, scale: scale, in: ctx)
        for bead in rig.beadMarks { drawBead(bead, scale: scale, in: ctx) }
        for crumb in rig.soilCrumbs {
            let r = crumb.radius
            let rect = CGRect(x: crumb.center.x - r * 1.4, y: crumb.center.y - r, width: r * 2.8, height: r * 2)
            ctx.fill(Path(ellipseIn: rect), with: .color(crumb.dark ? soilDark : soilLight))
        }
        for piece in rig.loose {
            var c = ctx
            c.opacity = piece.opacity
            c.translateBy(x: piece.position.x, y: piece.position.y)
            c.rotate(by: .radians(piece.angle))
            c.translateBy(x: -piece.origin.x, y: -piece.origin.y)
            draw(piece.items, parts: parts, scale: scale, in: c)
        }
    }

    /// `scale` is how big a rig unit is on screen. The prototype sets its thinnest lines in screen points,
    /// so they stay legible on a small plant.
    private static func draw(_ items: [PoseItem], parts: PlantParts, scale: Double, in ctx: GraphicsContext) {
        for item in items {
            switch item {
            case .tube(let tube): drawTube(tube, scale: scale, in: ctx)
            case .leaf(let leaf): drawLeaf(leaf, parts: parts, scale: scale, in: ctx)
            case .rigid(let rigid): drawRigid(rigid, parts: parts, in: ctx)
            case .cup(let cup): drawCup(cup, in: ctx)
            }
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

    private static func drawTube(_ tube: PoseTube, scale: Double, in ctx: GraphicsContext) {
        let s = tube.samples, m = tube.count, line = clamp(tube.w0 * scale * 0.24, 1.25, 1.8) / scale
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
        ctx.fill(ribbon(innerL, innerR), with: .color(paint(tube.colors.body, tube.dryness)))
        func strip(_ f0: Double, _ f1: Double, _ hex: String, _ alpha: Double) {
            let a = zip(innerL, innerR).map { mixPoint($0, $1, f0) }, b = zip(innerL, innerR).map { mixPoint($0, $1, f1) }
            var c = ctx
            c.opacity *= alpha
            c.fill(ribbon(a, b), with: .color(paint(hex, tube.dryness)))
        }
        strip(0.08, 0.42, tube.colors.light, 0.85)
        strip(0.74, 1, tube.colors.shade, 0.6)
        guard tube.cutEnd else { return }
        let k = m - 1, hw = tube.w1 / 2
        var end = ctx
        end.translateBy(x: s[k * 3], y: s[k * 3 + 1])
        end.rotate(by: .radians(s[k * 3 + 2]))
        end.fill(Path(ellipseIn: CGRect(x: -hw, y: -hw * 0.5, width: hw * 2, height: hw)), with: .color(ink))
        let rx = max(0.5, hw - line * 0.9), ry = max(0.3, hw * 0.5 - line * 0.7)
        end.fill(Path(ellipseIn: CGRect(x: -rx, y: -ry, width: rx * 2, height: ry * 2)), with: .color(paint("#e3e9a8", tube.dryness)))
    }

    /// A leaf whose tip is drier than its base is painted in three bands, base to tip.
    private static func drawLeaf(_ leaf: PoseLeaf, parts: PlantParts, scale: Double, in context: GraphicsContext) {
        guard leaf.tipDryness > leaf.dryness + 0.2, leaf.isWhole else {
            drawLeafWash(leaf, parts: parts, scale: scale, in: context)
            return
        }
        let d0 = leaf.dryness, d1 = leaf.tipDryness
        for (from, to, dryness) in [(-0.25, 0.38, d0), (0.38, 0.68, (d0 + d1) / 2), (0.68, 1.25, d1)] {
            var band = leaf
            band.dryness = dryness
            band.tipDryness = 0
            band.bend = 1
            var ctx = context
            ctx.clip(to: bandPath(leaf, from, to))
            drawLeafWash(band, parts: parts, scale: scale, in: ctx)
        }
    }

    private static func drawLeafWash(_ leaf: PoseLeaf, parts: PlantParts, scale: Double, in context: GraphicsContext) {
        let part = leaf.part, tab = leaf.spine, layers = parts.layers(of: part)
        if leaf.drawsRigid {
            var ctx = context
            ctx.translateBy(x: tab[0], y: tab[1])
            ctx.rotate(by: .radians(atan2(tab[36] - tab[0], tab[1] - tab[37])))
            ctx.scaleBy(x: leaf.scale * leaf.flip, y: leaf.scale)
            fillLayers(part, parts: parts, dryness: leaf.dryness, ripeness: nil, unripe: nil, in: ctx)
            return
        }
        var ctx = context
        if !leaf.isWhole {
            ctx.clip(to: bandPath(leaf, leaf.u0 > 0 ? leaf.u0 : -0.25, leaf.u1 < 1 ? leaf.u1 : 1.25))
        }
        var silhouette = Path()
        for (index, layer) in layers.enumerated() {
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
            if index == 0 { silhouette = path }
            ctx.fill(path, with: .color(layer.isInk ? ink : paint(layer.fill, leaf.dryness)), style: evenOdd)
        }
        guard !leaf.isWhole else { return }
        ctx.clip(to: silhouette)
        let reach = part.half * 1.3
        var edge = Path()
        for u in [leaf.u0 > 0 ? leaf.u0 : nil, leaf.u1 < 1 ? leaf.u1 : nil].compactMap({ $0 }) {
            edge.move(to: warp(leaf, -reach, -u * part.length))
            edge.addLine(to: warp(leaf, reach, -u * part.length))
        }
        ctx.stroke(edge, with: .color(ink), lineWidth: max(1.4 / scale, 5.5 * leaf.scale * (part.length > 350 ? 1.8 : 1)))
    }

    /// The strip of a leaf between two shares of its length, a little wider than the leaf.
    private static func bandPath(_ leaf: PoseLeaf, _ u0: Double, _ u1: Double) -> Path {
        let part = leaf.part, reach = part.half * 1.3, steps = 10
        var path = Path()
        for i in 0...steps {
            let p = warp(leaf, -reach, -lerp(u0, u1, Double(i) / Double(steps)) * part.length)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        for i in stride(from: steps, through: 0, by: -1) {
            path.addLine(to: warp(leaf, reach, -lerp(u0, u1, Double(i) / Double(steps)) * part.length))
        }
        path.closeSubpath()
        return path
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

    private static func drawRigid(_ rigid: PoseRigid, parts: PlantParts, in context: GraphicsContext) {
        var ctx = context
        if let floor = rigid.floor {
            ctx.clip(to: Path(CGRect(x: rigid.position.x - 80, y: floor - 200, width: 160, height: 200)))
        }
        ctx.translateBy(x: rigid.position.x, y: rigid.position.y)
        ctx.rotate(by: .radians(rigid.rotation))
        ctx.scaleBy(x: rigid.sx, y: rigid.sy)
        if rigid.offsetX != 0 { ctx.translateBy(x: rigid.offsetX, y: 0) }
        fillLayers(rigid.part, parts: parts, dryness: rigid.dryness, ripeness: rigid.ripeness, unripe: rigid.unripe, in: ctx)
    }

    private static func drawCup(_ cup: PoseCup, in ctx: GraphicsContext) {
        ctx.fill(circle(cup.center, cup.radius + 1.3), with: .color(ink))
        ctx.fill(circle(cup.center, cup.radius), with: .color(paint("#8ea83a", cup.dryness)))
    }

    private static func drawStart(_ start: StartMark, parts: PlantParts, in context: GraphicsContext) {
        var ctx = context
        ctx.clip(to: Path(CGRect(x: -70, y: -140, width: 140, height: 142.5)))
        ctx.opacity *= start.opacity
        ctx.translateBy(x: start.center.x, y: start.center.y)
        ctx.scaleBy(x: start.scale, y: start.scale)
        fillLayers(start.part, parts: parts, dryness: 0, ripeness: nil, unripe: nil, in: ctx)
    }

    private static func drawCane(_ cane: CaneMark, scale: Double, in ctx: GraphicsContext) {
        let w = cane.width
        var line = Path()
        line.move(to: CGPoint(x: cane.base.x, y: cane.base.y))
        line.addLine(to: CGPoint(x: cane.top.x, y: cane.top.y))
        ctx.stroke(line, with: .color(ink), style: StrokeStyle(lineWidth: w + 2.4 / scale, lineCap: .round))
        ctx.stroke(line, with: .color(Color(hex: "#d8b968")), style: StrokeStyle(lineWidth: w, lineCap: .round))
        var shine = Path()
        shine.move(to: CGPoint(x: cane.base.x - w * 0.2, y: cane.base.y))
        shine.addLine(to: CGPoint(x: cane.top.x - w * 0.2, y: cane.top.y))
        ctx.stroke(shine, with: .color(Color(hex: "#f0dc9c")), style: StrokeStyle(lineWidth: w * 0.3, lineCap: .round))
        var ties = Path()
        for tie in cane.ties {
            ties.move(to: CGPoint(x: tie.x - w * 0.5, y: tie.y))
            ties.addLine(to: CGPoint(x: tie.x + w * 0.5, y: tie.y))
        }
        ctx.stroke(ties, with: .color(Color(hex: "#8a6a2c")), style: StrokeStyle(lineWidth: 1.1 / scale, lineCap: .round))
    }

    private static func drawBead(_ bead: BeadMark, scale: Double, in context: GraphicsContext) {
        let r = bead.radius
        var ctx = context
        ctx.translateBy(x: bead.center.x, y: bead.center.y)
        ctx.rotate(by: .radians(bead.angle))
        let body = Path(ellipseIn: CGRect(x: -r * 1.25, y: -r, width: r * 2.5, height: r * 2))
        ctx.fill(body, with: .color(beadFill))
        ctx.stroke(body, with: .color(dropLine), lineWidth: 0.9 / scale)
        context.fill(circle(Vec2(x: bead.center.x - r * 0.35, y: bead.center.y - r * 0.35), r * 0.3), with: .color(.white))
    }

    private static func fillLayers(_ part: PlantPart, parts: PlantParts, dryness: Double, ripeness: Double?,
                                   unripe: UnripeColor?, in ctx: GraphicsContext) {
        for (layer, path) in zip(parts.layers(of: part), paths(of: part, parts: parts)) {
            let color = layer.isInk ? ink : paint(layer.fill, dryness, ripeness, unripe)
            ctx.fill(path, with: .color(color), style: evenOdd)
        }
    }

    // MARK: Paths and colours

    private static var cachedPaths: [Int: [Path]] = [:]

    /// Each layer's path in part space, built the first time the part is drawn.
    private static func paths(of part: PlantPart, parts: PlantParts) -> [Path] {
        if let hit = cachedPaths[part.id] { return hit }
        let paths = parts.layers(of: part).map { layer in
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
        cachedPaths[part.id] = paths
        return paths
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

    private static func paint(_ hex: String, _ dryness: Double, _ ripeness: Double? = nil,
                              _ unripe: UnripeColor? = nil) -> Color {
        let c = PlantColor.paint(hex, dryness: dryness, ripeness: ripeness, unripe: unripe)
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
