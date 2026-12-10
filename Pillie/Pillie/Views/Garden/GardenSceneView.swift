import SwiftUI

/// The wall, drawn once per simulated frame: boards, pots, plants and the water in the air. Over the
/// drawing sit the things a finger or VoiceOver can find: each pot, and the next shelf. While she
/// carries a seed packet the pots take a tap, and the empty ones ring. VoiceOver finds on each pot
/// what can be done to it without a drag, and a double tap steps closer, or plants the packet.
struct GardenSceneView: View {
    let scene: GardenScene
    let garden: Garden
    let layout: GardenLayout
    /// The shelves wholly on screen, the ones a finger can reach.
    let shelvesInView: Range<Int>
    /// The shelf she is stepping closer to, drawn over the wall on its way and left out here.
    var shelfAway: Int?
    let marks: SeedPotMarks
    let perform: (GardenPotAction, Int) -> Void
    let onShelfTap: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        GardenWallCanvas(scene: scene, layout: layout, shelfAway: shelfAway)
        .overlay(alignment: .topLeading) {
            SeedPotTargets(marks: marks, garden: garden, layout: layout, shelvesInView: shelvesInView)
        }
        .overlay(alignment: .topLeading) {
            ForEach(0..<layout.potCount, id: \.self) { pot in
                potElement(pot)
            }
        }
        .overlay(alignment: .topLeading) {
            if layout.lockPlace == .row, let unlock = garden.nextShelf {
                GardenLockRow(
                    text: GardenCopy.shelfOpens(unlock, locale: locale),
                    shelf: GardenCopy.formatted("garden.shelf.sheet.title_short", locale: locale, arguments: garden.shelves + 1),
                    onTap: onShelfTap
                )
                    .frame(width: layout.lockRowFrame.width, height: layout.lockRowFrame.height)
                    .offset(y: layout.lockRowFrame.minY)
            }
        }
        .frame(width: layout.width, height: layout.height)
    }

    /// One shelf with its soil and plants. `picture` is the scene's picture of a bare shelf at
    /// wall size. Without it the board and pots are drawn afresh, sharp at any size.
    static func draw(_ shelf: Int, of scene: GardenScene, picture: GardenScene.Pot.Still?, in context: inout GraphicsContext) {
        let layout = scene.layout
        var row = context
        row.clip(to: Path(layout.sceneBox(shelf: shelf)))
        if let picture {
            row.draw(picture.image, in: picture.frame.offsetBy(dx: 0, dy: layout.rowTop(shelf) - layout.rowTop(0)))
        } else {
            GardenShelfPainter.drawRow(shelf, of: layout, in: &row)
        }
        let pots = (0..<Garden.potsPerShelf).map { shelf * Garden.potsPerShelf + $0 }
        for index in pots {
            guard let rig = scene.pots[index]?.rig else { continue }
            GardenShelfPainter.drawSoil(of: layout.potFrame(index), dryness: rig.dryness, wet: rig.wet, in: &row)
        }
        for index in pots {
            guard let living = scene.pots[index] else { continue }
            if let fade = living.fade {
                var before = row
                before.opacity = 1 - fade.shown
                before.draw(fade.from.image, in: fade.from.frame)
                var after = row
                after.opacity = fade.shown
                drawPlant(living, in: &after)
            } else {
                drawPlant(living, in: &row)
            }
        }
        for index in pots {
            scene.waterMark(of: index)?.draw(on: layout.potFrame(index), calm: scene.isCalm, in: &row)
        }
        guard scene.cutLines > 0 else { return }
        for index in pots {
            guard let placement = scene.pots[index]?.placement else { continue }
            drawCutLine(at: placement, opacity: scene.cutLines, in: &row)
        }
    }

    /// Where a sweep of the shears cuts the plant at the soil.
    private static func drawCutLine(at placement: RigPlacement, opacity: CGFloat, in context: inout GraphicsContext) {
        let width = CGFloat(placement.potWidth)
        let line = GardenShears.cutLine(soil: CGPoint(x: placement.soil.x, y: placement.soil.y), plantScale: CGFloat(placement.scale), potWidth: width)
        let path = Path { path in
            path.move(to: line.from)
            path.addLine(to: line.to)
        }
        // Thin dark dashes over a faint light edge, so they read over soil and leaves and stay quiet on the wall.
        let dash = [width * 0.06, width * 0.07]
        context.stroke(path, with: .color(PillieTheme.cardWhite.opacity(Double(opacity) * 0.6)),
                       style: StrokeStyle(lineWidth: width * 0.05, lineCap: .round, dash: dash))
        context.stroke(path, with: .color(PillieTheme.textPrimary.opacity(Double(opacity) * 0.6)),
                       style: StrokeStyle(lineWidth: width * 0.022, lineCap: .round, dash: dash))
    }

    private static func drawPlant(_ living: GardenScene.Pot, in context: inout GraphicsContext) {
        if let still = living.still {
            context.draw(still.image, in: still.frame)
        } else if UserDefaults.standard.string(forKey: "PillieGardenCut") == "draw" {
            return
        } else {
            PlantPainter.draw(living.rig, at: living.placement, in: &context)
        }
    }

    private func potElement(_ pot: Int) -> some View {
        let frame = layout.potFrame(pot)
        let plant = garden.plants[pot]
        let reach = plant == nil ? 0 : layout.rowHeight * 0.45
        let offered = plant == nil ? marks.carrying : nil
        let actions = GardenPotAction.offered(for: pot, in: garden, carrying: marks.carrying, isUpClose: false)
        let activation: GardenPotAction? = marks.carrying.map(GardenPotAction.plant) ?? (actions.contains(.stepCloser) ? .stepCloser : nil)
        return Color.clear
            .frame(width: frame.width, height: frame.height + reach)
            .contentShape(Rectangle())
            .onTapGesture {
                if let kind = marks.carrying { perform(.plant(kind), pot) }
            }
            .accessibilityElement()
            .accessibilityLabel(offered.map { GardenCopy.plantAction($0, locale: locale) } ?? GardenCopy.pot(plant, locale: locale))
            .accessibilityAddTraits(activation == nil ? [] : .isButton)
            .accessibilityIdentifier("gardenPot\(pot)")
            .accessibilityAction {
                if let activation { perform(activation, pot) }
            }
            .accessibilityActions {
                ForEach(actions, id: \.self) { action in
                    Button(GardenCopy.action(action, locale: locale)) { perform(action, pot) }
                }
            }
            .allowsHitTesting(marks.carrying != nil)
            .offset(x: frame.minX, y: frame.minY - reach)
    }
}

/// The wall itself, drawn again on every simulated frame. It is its own view so that a frame
/// redraws only the drawing, and not the thirty pots VoiceOver and a carried packet find over it.
private struct GardenWallCanvas: View {
    let scene: GardenScene
    let layout: GardenLayout
    let shelfAway: Int?

    var body: some View {
        // Taller than the wall by the room a plant on the top row may grow into, so the wall
        // decides where the top shelf's plants are cut, not the canvas.
        canvas
        .frame(width: layout.width, height: layout.height + layout.plantRoom)
        .padding(.top, -layout.plantRoom)
        .accessibilityHidden(true)
    }

    // PROBE (ENG-309, removed before merge): `-PillieGardenCut async|group|draw|redraw`.
    @ViewBuilder
    private var canvas: some View {
        let cut = UserDefaults.standard.string(forKey: "PillieGardenCut")
        let render: (inout GraphicsContext, CGSize) -> Void = { context, _ in
            _ = scene.frame
            context.translateBy(x: 0, y: layout.plantRoom)
            draw(in: &context)
        }
        switch cut {
        case "async": Canvas(rendersAsynchronously: true, renderer: render)
        case "group": Canvas(renderer: render).drawingGroup()
        default: Canvas(renderer: render)
        }
    }

    /// Top shelf first, so a tall plant on a lower shelf stands in front of the board above it.
    /// A shelf on its way in or out is drawn as one faded picture, so its pots do not show through its leaves.
    private func draw(in context: inout GraphicsContext) {
        for shelf in (0..<scene.layout.shelves).reversed() where shelf != shelfAway {
            let presence = scene.layout.presence(of: shelf, atOffset: scene.scrollOffset)
            guard presence > 0 else { continue }
            guard presence < 1 else {
                GardenSceneView.draw(shelf, of: scene, picture: scene.shelfPicture, in: &context)
                continue
            }
            var faded = context
            faded.opacity = presence
            faded.drawLayer { layer in
                GardenSceneView.draw(shelf, of: scene, picture: scene.shelfPicture, in: &layer)
            }
        }
        PlantPainter.draw(scene.water, in: &context)
    }
}

/// The shelf not opened yet: a dashed outline where it will hang, and what opens it (`.lockrow`).
/// The whole row is a button for the shelf's sheet.
private struct GardenLockRow: View {
    let text: String
    /// "Shelf 2", what VoiceOver calls the outline.
    let shelf: String
    let onTap: () -> Void

    var body: some View {
        ZStack(alignment: .top) {
            Button(action: onTap) {
                RoundedRectangle(cornerRadius: 10)
                    .strokeBorder(PillieTheme.textPrimary.opacity(0.22), style: StrokeStyle(lineWidth: 2, dash: [6, 4]))
                    .frame(height: 24)
                    .padding(.horizontal, 10)
                    .padding(.bottom, 5)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(shelf)
            .accessibilityIdentifier("gardenLockRow")
            Button(action: onTap) {
                GardenWallChip(icon: .lock, text: text)
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gardenLockChip")
        }
    }
}

/// A white chip on the wall: the lock chip and the pins that say how many shelves are out of view.
struct GardenWallChip: View {
    let icon: PillieIcon.Glyph
    var upsideDown = false
    let text: String

    var body: some View {
        HStack(spacing: 6) {
            PillieIcon(icon, size: 13)
                .rotationEffect(.degrees(upsideDown ? 180 : 0))
            Text(text)
                .font(.pillie(13, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .foregroundStyle(PillieTheme.textMuted)
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background {
            Capsule()
                .fill(PillieTheme.cardWhite)
                .shadow(color: .black.opacity(0.05), radius: 3, y: 2)
        }
        .overlay(Capsule().strokeBorder(PillieTheme.listLine, lineWidth: 1))
        .fixedSize()
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityElement(children: .combine)
    }
}
