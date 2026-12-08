import SwiftUI

/// The shelves, drawn once per simulated frame: planks, pots, plants and the water in the air.
/// Over the drawing sit the things a finger or VoiceOver can find: each pot, and the next shelf.
struct GardenSceneView: View {
    let scene: GardenScene
    let garden: Garden
    let layout: GardenLayout
    /// The empty pot a dragged packet would land in.
    let packetTarget: Int?
    let packets: [PlantSpecies]
    let onPlant: (PlantSpecies, Int) -> Void
    let onOpenShelf: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        Canvas { context, _ in
            _ = scene.frame
            draw(in: &context)
        }
        .accessibilityHidden(true)
        .overlay(alignment: .topLeading) {
            ForEach(0..<layout.potCount, id: \.self) { pot in
                potElement(pot)
            }
        }
        .overlay(alignment: .topLeading) {
            if let unlock = garden.nextShelf {
                GardenNextShelf(unlock: unlock, canOpen: unlock.seeds.map { garden.seeds >= $0 } ?? false, onOpen: onOpenShelf)
                    .frame(width: layout.width)
                    .offset(y: layout.height - layout.shelvesHeight)
            }
        }
        .frame(width: layout.width, height: layout.height)
    }

    private func draw(in context: inout GraphicsContext) {
        let plank = context.resolve(Image("GardenPlank"))
        let pot = context.resolve(Image("GardenPot"))
        let dryPot = context.resolve(Image("GardenPotDry"))
        let seed = context.resolve(Image("GardenSeed"))
        for shelf in (0..<layout.shelves).reversed() {
            context.draw(plank, in: layout.plankFrame(shelf: shelf))
            for column in 0..<Garden.potsPerShelf {
                let index = shelf * Garden.potsPerShelf + column
                let frame = layout.potFrame(index)
                let living = scene.pots[index]
                context.draw(pot, in: frame)
                if let rig = living?.rig {
                    drawSoil(of: rig, in: frame, dryPot: dryPot, context: &context)
                    drawSeed(seed, fadedBy: rig.growth, at: layout.soilPoint(index), context: &context)
                }
                if index == packetTarget {
                    drawLanding(at: layout.soilPoint(index), context: &context)
                }
            }
            for column in 0..<Garden.potsPerShelf {
                guard let living = scene.pots[shelf * Garden.potsPerShelf + column] else { continue }
                if let still = living.still {
                    context.draw(still.image, in: still.frame)
                } else {
                    PlantPainter.draw(living.rig, at: living.placement, in: &context)
                }
            }
        }
        PlantPainter.draw(scene.water, in: &context)
    }

    private func drawSoil(of rig: PlantRig, in frame: CGRect, dryPot: GraphicsContext.ResolvedImage, context: inout GraphicsContext) {
        let dry = min(1, max(0, rig.dryness / 2.2 - rig.wet))
        if dry > 0.01 {
            context.opacity = dry
            context.draw(dryPot, in: frame)
            context.opacity = 1
        }
        if rig.wet > 0.02 {
            let soil = CGRect(
                x: frame.midX - frame.width * 0.36,
                y: frame.minY + frame.height * 0.215 + 2 - frame.height * 0.085,
                width: frame.width * 0.72,
                height: frame.height * 0.17
            )
            context.fill(Path(ellipseIn: soil), with: .color(Color(hex: "2A1A12").opacity(rig.wet * 0.33)))
        }
    }

    /// The seed lies on the soil until the sprout pushes past it.
    private func drawSeed(_ seed: GraphicsContext.ResolvedImage, fadedBy growth: Double, at soil: CGPoint, context: inout GraphicsContext) {
        let shown = 1 - min(1, max(0, (growth - 0.35) / 0.55))
        guard shown > 0.02 else { return }
        let width = 22 * layout.plantScale / 0.44
        context.opacity = shown
        context.draw(seed, in: CGRect(x: soil.x - width / 2, y: soil.y - width * 0.62, width: width, height: width * 85 / 98))
        context.opacity = 1
    }

    private func drawLanding(at soil: CGPoint, context: inout GraphicsContext) {
        let ring = CGRect(x: soil.x - layout.potSize.width * 0.42, y: soil.y - 9, width: layout.potSize.width * 0.84, height: 18)
        context.stroke(Path(ellipseIn: ring), with: .color(PillieTheme.textPrimary.opacity(0.55)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 4]))
    }

    private func potElement(_ pot: Int) -> some View {
        let frame = layout.potFrame(pot)
        let plant = garden.plants[pot]
        return Color.clear
            .frame(width: frame.width, height: frame.height + (plant == nil ? 0 : layout.rowHeight * 0.45))
            .contentShape(Rectangle())
            .accessibilityElement()
            .accessibilityLabel(GardenCopy.pot(plant, locale: locale))
            .accessibilityIdentifier("gardenPot\(pot)")
            .accessibilityActions {
                if plant == nil {
                    ForEach(packets.filter { garden.canPlant($0, in: pot) }, id: \.self) { species in
                        Button(PillieLocalization.formatted("garden.action.plant", locale: locale, arguments: GardenCopy.name(of: species, locale: locale))) {
                            onPlant(species, pot)
                        }
                    }
                }
            }
            .allowsHitTesting(false)
            .offset(x: frame.minX, y: frame.maxY - frame.height - (plant == nil ? 0 : layout.rowHeight * 0.45))
    }
}

/// The shelf not opened yet: an outline where it will hang, and what opens it.
private struct GardenNextShelf: View {
    static let height: CGFloat = 76

    let unlock: GardenShelf.Unlock
    let canOpen: Bool
    let onOpen: () -> Void

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                HStack(spacing: 6) {
                    PillieIcon(.lock, size: 14)
                    Text(PillieLocalization.formatted("garden.shelf.opens", locale: locale, arguments: Int64(unlock.streak)))
                        .font(.pillie(13, weight: .semibold))
                }
                .foregroundStyle(PillieTheme.textMuted)
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(Capsule().fill(PillieTheme.cardWhite))
                .overlay(Capsule().strokeBorder(Color(hex: "F0EEEA"), lineWidth: 1))
                .accessibilityElement(children: .combine)

                if let seeds = unlock.seeds, canOpen {
                    Button(action: onOpen) {
                        HStack(spacing: 5) {
                            Text(PillieLocalization.string("garden.shelf.open_now", locale: locale))
                            Image("GardenSeed")
                                .resizable()
                                .scaledToFit()
                                .frame(width: 13)
                            Text(seeds, format: .number.locale(locale))
                        }
                        .font(.pillie(13, weight: .bold))
                        .foregroundStyle(.white)
                        .padding(.horizontal, 12)
                        .frame(height: 30)
                        .background(Capsule().fill(PillieTheme.textPrimary))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(verbatim: "\(PillieLocalization.string("garden.shelf.open_now", locale: locale)), \(PillieLocalization.string("garden.seeds.title", locale: locale)), \(seeds.formatted(.number.locale(locale)))"))
                    .accessibilityIdentifier("gardenOpenShelfButton")
                }
            }
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.xLarge)

            RoundedRectangle(cornerRadius: 10)
                .strokeBorder(PillieTheme.textPrimary.opacity(0.18), style: StrokeStyle(lineWidth: 1.5, dash: [6, 5]))
                .frame(height: 38)
                .padding(.horizontal, 10)
                .accessibilityHidden(true)
        }
        .frame(height: Self.height)
    }
}
