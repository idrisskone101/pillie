import SwiftData
import SwiftUI

/// The Garden tab: the wall of shelves, and under it the tray with the can, the shears and Seeds.
/// The can is dragged up onto the shelves, so the tray sits where a thumb starts.
struct GardenView: View {
    @Environment(PillStore.self) private var store
    @Environment(GardenStore.self) private var gardenStore
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.displayScale) private var displayScale
    @Environment(\.locale) private var locale

    @State private var scene = GardenScene()
    @State private var layout = GardenLayout.empty
    /// Changes only when a shelf comes wholly into view or leaves it, so a scroll redraws the
    /// wall a few times, not every frame.
    @State private var shelvesInView: Range<Int> = 0..<0
    @State private var planting = GardenPlanting.idle
    /// Her finger, in the screen's space, while she drags the packet.
    @State private var packetAt: CGPoint?
    @State private var takenPot: Int?

    private static let space = "garden"

    private var garden: Garden { gardenStore.garden }
    private var isRunning: Bool { gardenStore.isShowing && scenePhase == .active }

    var body: some View {
        VStack(spacing: 0) {
            GardenHeader(seeds: garden.seeds)
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, PillieTheme.tabRootTopPadding)
                .padding(.bottom, 10)
            wall
            GardenTray(
                water: garden.water,
                hint: GardenHint(garden, isBreakDay: isBreakDay),
                canIsLifted: scene.can != nil,
                canDrag: canDrag,
                onCanTap: {
                    endPlantedLine()
                    waterEveryPlant()
                },
                seeds: GardenTraySeeds(
                    planting: planting,
                    packetIsLifted: packetAt != nil,
                    packetDrag: packetDrag,
                    open: { planting = .choosing },
                    cancel: endCarry
                )
            )
            .padding(.horizontal, 14)
            .padding(.top, 10)
            .padding(.bottom, 14)
        }
        .padding(.bottom, TabCapsuleLayout.barHeight)
        .coordinateSpace(.named(Self.space))
        .overlay(alignment: .topLeading) { floatingCan }
        .overlay(alignment: .topLeading) { floatingPacket }
        .background(PillieTheme.bg.ignoresSafeArea())
        .onChange(of: isRunning, initial: true) {
            scene.configure(displayScale: displayScale, calmMotion: reduceMotion)
            if isRunning { scene.start() } else { scene.stop() }
        }
        .onChange(of: garden, initial: true) { scene.adopt(garden, layout: layout) }
        .onChange(of: layout) {
            scene.adopt(garden, layout: layout)
            showShelves()
        }
        .onAppear {
            scene.onSoaked = { pot in gardenStore.water(pot) ? gardenStore.garden.plants[pot] : nil }
        }
        .sheet(isPresented: menuIsOpen) {
            SeedMenuView(garden: garden, onPlant: { planting = .carrying($0) })
        }
        .onChange(of: hotPot) { _, pot in
            if pot != nil { scene.feedback.brush() }
        }
        .onChange(of: isRunning) {
            if !isRunning { packetAt = nil }
        }
        .onChange(of: scene.can != nil) { _, lifted in
            if lifted { endPlantedLine() }
        }
        .task(id: planting) {
            guard case .planted = planting, (try? await Task.sleep(for: .seconds(4))) != nil else { return }
            endPlantedLine()
        }
        .task(id: takenPot) {
            guard takenPot != nil, (try? await Task.sleep(for: .seconds(2))) != nil else { return }
            takenPot = nil
        }
        .onChange(of: gardenStore.debugPlanting, initial: true) { _, next in
            guard let next else { return }
            gardenStore.debugPlanting = nil
            packetAt = nil
            takenPot = nil
            planting = next
        }
    }

    private var isBreakDay: Bool {
        store.scheduleSnapshot(for: store.today)?.countsTowardAdherence == false
    }

    /// The shelves scroll inside the wall and rest on whole shelves, lowest shelves first. The
    /// wall is a picture, so it reads left to right in every language.
    private var wall: some View {
        GeometryReader { area in
            ScrollView(.vertical, showsIndicators: false) {
                GardenSceneView(scene: scene, garden: garden, layout: layout, shelvesInView: shelvesInView, marks: potMarks, onPotTap: tapPot)
                    .onGeometryChange(for: CGPoint.self) { $0.frame(in: .named(Self.space)).origin } action: { scene.origin = $0 }
                    .onGeometryChange(for: CGFloat.self) { -$0.frame(in: .scrollView).minY } action: {
                        scene.scrolled(to: $0)
                        showShelves()
                    }
                    .modifier(GardenFingerTouch(onMove: { scene.touch(at: $0, velocity: $1) }, onLift: { scene.liftFinger() }))
            }
            .defaultScrollAnchor(.bottom)
            .scrollBounceBehavior(.basedOnSize)
            .scrollTargetBehavior(GardenShelfStops(layout: layout))
            .onChange(of: GardenLayout(width: area.size.width, shelves: garden.shelves, hasLockedShelf: garden.nextShelf != nil, viewport: area.size.height), initial: true) { _, next in
                layout = next
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .overlay(alignment: .top) {
            LinearGradient(stops: [.init(color: PillieTheme.bg, location: 0.1), .init(color: PillieTheme.bg.opacity(0), location: 1)], startPoint: .top, endPoint: .bottom)
                .frame(height: 38)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .overlay(alignment: .top) { topPin }
        .overlay(alignment: .bottom) { bottomPin.padding(.bottom, 8) }
    }

    private func showShelves() {
        let shown = layout.shelvesInView(atOffset: scene.scrollOffset)
        scene.shelvesInView = shown
        if shown != shelvesInView { shelvesInView = shown }
    }

    @ViewBuilder
    private var topPin: some View {
        let above = layout.shelves - shelvesInView.upperBound
        if layout.lockPlace == .pin, let unlock = garden.nextShelf {
            GardenWallChip(icon: .lock, text: GardenCopy.nextShelfOpens(garden.shelves + 1, unlock, locale: locale))
                .accessibilityIdentifier("gardenLockChip")
        } else if layout.scrolls, !shelvesInView.isEmpty, above > 0 {
            GardenWallChip(icon: .chevronDown, upsideDown: true, text: GardenCopy.shelvesAbove(above, locale: locale))
                .accessibilityIdentifier("gardenShelvesAbove")
        }
    }

    @ViewBuilder
    private var bottomPin: some View {
        let below = shelvesInView.lowerBound
        if layout.scrolls, !shelvesInView.isEmpty, below > 0 {
            GardenWallChip(icon: .chevronDown, text: GardenCopy.shelvesBelow(below, locale: locale))
                .accessibilityIdentifier("gardenShelvesBelow")
        }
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
                .frame(width: can.size.width, height: can.size.height)
                .rotationEffect(.radians(can.tilt))
                .position(x: can.center.x + scene.origin.x, y: can.center.y + scene.origin.y)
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

    // MARK: - Planting

    /// The menu is up only while she chooses. Closing it any way but Plant chooses nothing.
    private var menuIsOpen: Binding<Bool> {
        Binding(
            get: { planting == .choosing },
            set: { isOpen in
                if !isOpen, planting == .choosing { planting = .idle }
            }
        )
    }

    private var hotPot: Int? {
        guard let packetAt, let pot = layout.pot(at: scenePoint(packetAt), in: shelvesInView), garden.plants[pot] == nil else { return nil }
        return pot
    }

    private var potMarks: SeedPotMarks {
        var marks = SeedPotMarks(carrying: planting.carried, hotPot: hotPot, takenPot: takenPot)
        if case .planted(let pot, let price) = planting { marks.spent = SeedPotMarks.Spent(pot: pot, price: price) }
        return marks
    }

    private var packetDrag: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Self.space))
            .onChanged { packetAt = $0.location }
            .onEnded { drag in
                packetAt = nil
                guard let pot = layout.pot(at: scenePoint(drag.location), in: shelvesInView) else { return }
                tapPot(pot)
            }
    }

    /// The packet under her finger: the plant over it, tilted, the finger near its foot.
    @ViewBuilder
    private var floatingPacket: some View {
        if let packetAt, let kind = planting.carried {
            let unit = layout.unit
            SeedPacket(kind: kind, width: 48 * unit, lift: 44.0 / 48)
                .frame(width: 48 * unit, height: 70 * unit, alignment: .bottom)
                .rotationEffect(.degrees(7))
                .position(x: packetAt.x - 10 * unit, y: packetAt.y - 47 * unit)
                .allowsHitTesting(false)
        }
    }

    /// A packet dropped or a pot tapped while she carries one. Only an empty pot takes it, and only
    /// `Garden.plant` spends seeds, so anything else leaves her carrying with nothing spent.
    private func tapPot(_ pot: Int) {
        guard let kind = planting.carried else { return }
        guard garden.plants[pot] == nil else {
            takenPot = pot
            scene.feedback.refused()
            return
        }
        guard gardenStore.plant(kind, in: pot) else {
            scene.feedback.refused()
            return
        }
        scene.feedback.planted()
        takenPot = nil
        planting = .planted(pot: pot, price: kind.row.price)
    }

    private func endCarry() {
        packetAt = nil
        takenPot = nil
        planting = .idle
    }

    private func endPlantedLine() {
        if case .planted = planting { planting = .idle }
    }

    private func scenePoint(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x - scene.origin.x, y: point.y - scene.origin.y)
    }

    private func vector(_ velocity: CGSize) -> CGVector {
        CGVector(dx: velocity.width, dy: velocity.height)
    }
}

/// Brings a scroll to rest on whole shelves (the board's `scroll-snap-align: end`).
private struct GardenShelfStops: ScrollTargetBehavior {
    let layout: GardenLayout

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        target.rect.origin.y = layout.restingOffset(near: target.rect.minY)
    }
}

/// "Garden" in one line with the seeds she holds, placed like the other tab roots' titles.
private struct GardenHeader: View {
    let seeds: Int

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 12) {
            Text(GardenCopy.text("garden.navigation.title", locale: locale))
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
        .accessibilityLabel(Text(verbatim: "\(GardenCopy.text("garden.seeds.title", locale: locale)), \(seeds.formatted(.number.locale(locale)))"))
        .accessibilityIdentifier("gardenSeedChip")
    }
}

#Preview {
    GardenView()
        .environment(PillStore.previewStore())
        .environment(GardenStore())
        .modelContainer(PillStore.previewContainer)
}
