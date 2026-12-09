import SwiftUI

/// The Garden tab: the shelves, and under them the can and the seed packets. The can and the
/// packets are dragged up onto the shelves, so the tray sits where a thumb starts.
struct GardenView: View {
    @Environment(PillStore.self) private var store
    @Environment(GardenStore.self) private var gardenStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(\.locale) private var locale

    @State private var scene = GardenScene()
    @State private var layout = GardenLayout(width: 0, shelves: 1, showsNextShelf: false, minHeight: 0)
    /// The scene's top-left corner in this screen's space. It moves when the shelves scroll.
    @State private var sceneOrigin: CGPoint = .zero
    @State private var packet: PacketDrag?

    private static let space = "garden"

    private struct PacketDrag: Equatable {
        let species: PlantSpecies
        var point: CGPoint
        var target: Int?
    }

    /// What settling reads from the pill store. When any of it changes, the garden catches up.
    private struct StreakKey: Equatable {
        let today: Date
        let streak: Int
        let isShowing: Bool
        let isActive: Bool
    }

    private var garden: Garden { gardenStore.garden }
    private var isRunning: Bool { gardenStore.isShowing && scenePhase == .active }

    var body: some View {
        VStack(spacing: 0) {
            GardenHeader(streak: store.currentStreak, seeds: garden.seeds)
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, PillieTheme.tabRootTopPadding)
            GardenStatusRow(
                water: garden.water,
                hint: GardenCopy.hint(garden.water, hasPlants: !garden.plants.isEmpty, isBreakDay: isBreakDay, locale: locale)
            )
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .padding(.top, 12)
            shelves
            GardenTray(
                garden: garden,
                liftedPacket: packet?.species,
                canIsLifted: scene.can != nil,
                canDrag: canDrag,
                onCanTap: waterEveryPlant,
                packetDrag: packetDrag
            )
        }
        .padding(.bottom, TabCapsuleLayout.barHeight)
        .coordinateSpace(.named(Self.space))
        .overlay(alignment: .topLeading) { floatingCan }
        .overlay(alignment: .topLeading) { floatingPacket }
        .background(PillieTheme.bg.ignoresSafeArea())
        .onChange(of: StreakKey(today: store.today, streak: store.currentStreak, isShowing: gardenStore.isShowing, isActive: scenePhase == .active), initial: true) {
            gardenStore.settle(from: store)
        }
        .onChange(of: isRunning, initial: true) {
            scene.configure(displayScale: displayScale, calmMotion: reduceMotion)
            if isRunning { scene.start() } else { scene.stop() }
        }
        .onChange(of: garden, initial: true) { scene.adopt(garden, layout: layout) }
        .onChange(of: layout) { scene.adopt(garden, layout: layout) }
        .onAppear {
            scene.onSoaked = { pot in gardenStore.water(pot) ? gardenStore.garden.plants[pot] : nil }
        }
        #if DEBUG
        .onReceive(NotificationCenter.default.publisher(for: .pillieDebugGarden)) { note in
            guard let sample = note.object as? Garden else { return }
            gardenStore.showForDebug(sample)
        }
        #endif
    }

    private var isBreakDay: Bool {
        store.scheduleSnapshot(for: store.today)?.countsTowardAdherence == false
    }

    private var shelves: some View {
        GeometryReader { area in
            ScrollView(.vertical, showsIndicators: false) {
                GardenSceneView(
                    scene: scene,
                    garden: garden,
                    layout: layout,
                    packetTarget: packet?.target,
                    packets: PlantSpecies.allCases,
                    onPlant: plant,
                    onOpenShelf: openShelf
                )
                .onGeometryChange(for: CGPoint.self) { $0.frame(in: .named(Self.space)).origin } action: { sceneOrigin = $0 }
                .simultaneousGesture(fingerDrag)
            }
            .defaultScrollAnchor(.bottom)
            .scrollBounceBehavior(.basedOnSize)
            .onChange(of: GardenLayout(width: area.size.width, shelves: garden.shelves, showsNextShelf: garden.nextShelf != nil, minHeight: area.size.height), initial: true) { _, next in
                layout = next
            }
        }
    }

    // MARK: - Finger on the plants

    private var fingerDrag: some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named(Self.space))
            .onChanged { scene.touch(at: scenePoint($0.location), velocity: vector($0.velocity)) }
            .onEnded { _ in scene.liftFinger() }
    }

    // MARK: - The can

    private var canDrag: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Self.space))
            .onChanged { drag in
                if scene.can == nil {
                    scene.liftCan(at: scenePoint(drag.location), hasWater: garden.water == .full)
                    if garden.water != .full { scene.feedback.refused() }
                }
                scene.moveCan(to: scenePoint(drag.location), velocity: vector(drag.velocity))
            }
            .onEnded { _ in scene.dropCan() }
    }

    @ViewBuilder
    private var floatingCan: some View {
        if let can = scene.can {
            Image("GardenCan")
                .resizable()
                .frame(width: GardenScene.PouringCan.size.width, height: GardenScene.PouringCan.size.height)
                .rotationEffect(.radians(can.tilt))
                .position(x: can.center.x + sceneOrigin.x, y: can.center.y + sceneOrigin.y)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// The can's tap, and VoiceOver's way to water: every plant drinks at once.
    private func waterEveryPlant() {
        guard garden.water == .full else {
            scene.feedback.refused()
            return
        }
        for pot in garden.plants.keys.sorted() { gardenStore.water(pot) }
        scene.grow(to: gardenStore.garden)
    }

    // MARK: - Seed packets

    private func packetDrag(_ species: PlantSpecies) -> some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Self.space))
            .onChanged { drag in
                guard garden.canAfford(species) else {
                    if packet == nil { scene.feedback.refused() }
                    packet = nil
                    return
                }
                if packet == nil { scene.feedback.lift() }
                let seedPoint = scenePoint(CGPoint(x: drag.location.x, y: drag.location.y - 34))
                let target = layout.nearestPot(to: seedPoint, within: layout.potSize.width * 0.9)
                    .flatMap { garden.canPlant(species, in: $0) ? $0 : nil }
                if let target, target != packet?.target { scene.feedback.brush() }
                packet = PacketDrag(species: species, point: drag.location, target: target)
            }
            .onEnded { _ in
                if let target = packet?.target { plant(species, target) }
                withAnimation(PillieMotion.animation(for: .quick)) { packet = nil }
            }
    }

    @ViewBuilder
    private var floatingPacket: some View {
        if let packet {
            GardenPacket(species: packet.species)
                .scaleEffect(1.15)
                .position(x: packet.point.x, y: packet.point.y - 40)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
                .transition(.opacity)
        }
    }

    private func plant(_ species: PlantSpecies, _ pot: Int) {
        guard gardenStore.plant(species, in: pot) else { return }
        scene.feedback.planted()
    }

    private func openShelf() {
        guard gardenStore.buyNextShelf() else { return }
        InteractionFeedback.live.perform(.meaningfulCommit)
    }

    private func scenePoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - sceneOrigin.x, y: point.y - sceneOrigin.y)
    }

    private func vector(_ velocity: CGSize) -> CGVector {
        CGVector(dx: velocity.width, dy: velocity.height)
    }
}

/// "9 days in a row", then "Garden" with the seeds she holds.
private struct GardenHeader: View {
    let streak: Int
    let seeds: Int

    @Environment(\.locale) private var locale

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(GardenCopy.streak(streak, locale: locale) ?? " ")
                .font(.pillie(15, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(height: 38, alignment: .leading)
                .accessibilityHidden(streak <= 0)

            HStack(spacing: 12) {
                Text(PillieLocalization.string("garden.navigation.title", locale: locale))
                    .font(.pillie(42, weight: .extraBold))
                    .pillieTracking(42 * -0.02)
                    .foregroundStyle(PillieTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .allowsTightening(true)
                    .accessibilityAddTraits(.isHeader)
                Spacer(minLength: 0)
                seedChip
            }
        }
    }

    private var seedChip: some View {
        HStack(spacing: 6) {
            Image("GardenSeed")
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
            Text(seeds, format: .number.locale(locale))
                .font(.pillie(20, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .contentTransition(.numericText(value: Double(seeds)))
        }
        .padding(.vertical, 8)
        .padding(.leading, 12)
        .padding(.trailing, 16)
        .background {
            Capsule()
                .fill(PillieTheme.cardWhite)
                .shadow(color: .black.opacity(0.05), radius: 5, y: 4)
        }
        .overlay(Capsule().strokeBorder(Color(hex: "F0EEEA"), lineWidth: 1))
        .fixedSize()
        .animation(PillieMotion.animation(for: .standard), value: seeds)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(PillieLocalization.string("garden.seeds.title", locale: locale)), \(seeds.formatted(.number.locale(locale)))"))
        .accessibilityIdentifier("gardenSeedChip")
    }
}

/// The can's state as a chip, and one line on what to do about it.
private struct GardenStatusRow: View {
    let water: GardenWaterLevel
    let hint: String

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(water == .empty ? PillieTheme.textMuted.opacity(0.6) : PillieTheme.IconTone.sage.line)
                    .frame(width: 7, height: 7)
                Text(GardenCopy.status(water, locale: locale))
                    .font(.pillie(14, weight: .semibold))
                    .foregroundStyle(PillieTheme.textPrimary)
            }
            .padding(.horizontal, 11)
            .frame(minHeight: 30)
            .background(Capsule().fill(water == .empty ? Color(hex: "F0EEEA") : PillieTheme.sage))
            .fixedSize()

            Text(hint)
                .font(.pillie(14))
                .foregroundStyle(PillieTheme.textMuted)
                .lineLimit(2)
                .minimumScaleFactor(0.85)
            Spacer(minLength: 0)
        }
        .accessibilityElement(children: .combine)
        .accessibilityIdentifier("gardenStatus")
    }
}

#Preview {
    GardenView()
        .environment(PillStore.previewStore())
        .environment(GardenStore())
        .modelContainer(PillStore.previewContainer)
}
