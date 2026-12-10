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
    @Environment(\.tabCapsule) private var tabCapsule

    @State private var scene = GardenScene()
    @State private var closer = GardenCloser()
    @State private var screen = CGSize.zero
    @State private var layout = GardenLayout.empty
    /// What the wall shows, with the room above it, in the Garden tab's space.
    @State private var wallClip = CGRect.null
    /// Changes only when a shelf comes wholly into view or leaves it, so a scroll lays the wall
    /// out a few times, not every frame. The canvas alone is drawn every frame of a scroll.
    @State private var shelvesInView: Range<Int> = 0..<0
    @State private var planting = GardenPlanting.idle
    /// Her finger, in the screen's space, while she drags the packet.
    @State private var packetAt: CGPoint?
    @State private var takenPot: Int?
    @State private var shelfOffer: ShelfOffer?
    @State private var openingShelf: Int?
    @State private var showsDriedOutNote = false
    @State private var toast: GardenToast.Message?
    /// The living plant the shears reached the soil of, while the sheet asks.
    @State private var removing: GardenRemoveSheet.Pot?
    /// The offer the can sheet is open on. It closes if the garden settles to another.
    @State private var canSale: CanSale?
    /// What the sheet's button asked for, bought once the sheet has gone so the plants lift in view.
    @State private var purchase: CanPurchase?
    /// This drag has picked the shears up. Once they are put down, by the sheet or a step back,
    /// it cuts nothing more. She lifts and drags again.
    @State private var hasLiftedShears = false
    /// Falls when the shears' drag ends, and also when the system takes it away without an end.
    @GestureState private var holdsShears = false

    private static let space = "garden"
    /// The tallest plants on the top shelf in view grow up past the wall into the gap under the
    /// title, and fade out over its last few points. A shelf scrolling out fades by itself.
    private static let headroom: CGFloat = 24
    private static let headroomFade: CGFloat = 8
    /// The blades ride this far above the finger, so the finger does not hide them (`blade` in
    /// the prototype, up close). On the wall the shears are drawn smaller and ride closer.
    private static let bladeAboveFinger: (near: CGFloat, wall: CGFloat) = (62, 44)
    private static let shearsWidth: (near: CGFloat, wall: CGFloat) = (40, 28)

    private var garden: Garden { gardenStore.garden }
    private var isRunning: Bool { gardenStore.isShowing && scenePhase == .active }

    var body: some View {
        VStack(spacing: 0) {
            // In front of the wall, so a tall plant passing under the title in a scroll goes behind the seed chip.
            GardenHeader(seeds: garden.seeds)
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, PillieTheme.tabRootTopPadding)
                .padding(.bottom, 22)
                .zIndex(1)
            wall
            tray()
                .padding(.horizontal, 14)
                .padding(.top, 10)
                .padding(.bottom, 14)
        }
        .padding(.bottom, TabCapsuleLayout.barHeight)
        .opacity(closer.wallOpacity)
        .allowsHitTesting(!closer.isNear)
        .accessibilityHidden(closer.isNear)
        .overlay { GardenCloserView(closer: closer, scene: scene, garden: garden, wallClip: wallClip, perform: perform) { tray(isUpClose: true) } }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { screen = $0 }
        .coordinateSpace(.named(Self.space))
        .overlay(alignment: .topLeading) { floatingCan }
        .overlay(alignment: .topLeading) { floatingShears }
        .overlay(alignment: .topLeading) { floatingPacket }
        .overlay(alignment: .top) { GardenToast(message: $toast, isUpClose: closer.isNear) }
        .sheet(item: $removing) { pot in
            GardenRemoveSheet {
                removing = nil
                remove(pot.id)
            }
        }
        .onChange(of: holdsShears) {
            guard !holdsShears else { return }
            scene.dropShears()
            hasLiftedShears = false
        }
        .background(PillieTheme.bg.ignoresSafeArea())
        .onChange(of: isRunning, initial: true) {
            scene.configure(displayScale: displayScale, calmMotion: closer.calmMotion)
            if isRunning { scene.start() } else { scene.stop() }
        }
        .onChange(of: closer.calmMotion) { scene.configure(displayScale: displayScale, calmMotion: closer.calmMotion) }
        .onChange(of: garden, initial: true) { scene.adopt(garden, layout: layout) }
        .onChange(of: layout) {
            closer.reset(on: scene)
            scene.adopt(garden, layout: layout)
            showShelves()
        }
        .onChange(of: reduceMotion, initial: true) { closer.reducesMotion = reduceMotion }
        .onChange(of: gardenStore.isShowing) { closer.reset(on: scene) }
        .onChange(of: closer.isNear) { if closer.isNear, let closeUp = closer.closeUp { gardenStore.saw(.shelfZoomed(shelf: closeUp.shelf + 1)) } }
        .onChange(of: garden.shelves) { closer.reset(on: scene) }
        .onAppear {
            closer.onCover = { [tabCapsule] in tabCapsule?.setCovered($0, fades: true) }
            scene.onWatered = { pots, pour in gardenStore.water(pots, by: pour) }
        }
        .onChange(of: shelfOffer) { if let offer = shelfOffer { gardenStore.saw(.shelfOffer(offer)) } }
        .sheet(item: $shelfOffer, onDismiss: revealOpenedShelf) { offer in
            GardenShelfSheet(offer: offer, onOpen: openShelf)
        }
        .onChange(of: gardenStore.owesDriedOutNote, initial: true) { _, owed in
            guard owed else { return }
            gardenStore.markDriedOutNoteSeen()
            showsDriedOutNote = true
        }
        .sheet(isPresented: $showsDriedOutNote) {
            GardenDriedOutNote {
                gardenStore.clearDeadPots()
                showsDriedOutNote = false
            }
        }
        .sheet(item: $canSale, onDismiss: buyAskedCans) { sale in
            GardenCanSheet(pitch: sale.pitch) { cans in
                purchase = CanPurchase(offer: sale.offer, cans: cans)
                canSale = nil
            }
        }
        .onChange(of: garden.canOffer) { _, offer in
            if let canSale, canSale.offer != offer { self.canSale = nil }
        }
        .onChange(of: planting.isChoosing) { if planting.isChoosing { gardenStore.saw(.seedMenu) } }
        .sheet(isPresented: menuIsOpen) {
            SeedMenuView(garden: garden, onPlant: choose)
        }
        .onChange(of: planting.carried) { _, kind in
            if kind != nil, closer.isNear { closer.stepBack(on: scene) }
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
        .onChange(of: gardenStore.isShowing ? gardenStore.seedsSavedToast : nil, initial: true) { _, saved in
            guard let saved else { return }
            gardenStore.seedsSavedToast = nil
            toast = GardenToast.Message(
                saved > 0
                    ? GardenCopy.formatted("garden.toast.seeds_saved", locale: locale, arguments: saved)
                    : GardenCopy.text("garden.toast.as_left", locale: locale)
            )
        }
        .onChange(of: gardenStore.debugPlanting, initial: true) { _, next in
            guard let next else { return }
            gardenStore.debugPlanting = nil
            packetAt = nil
            takenPot = nil
            planting = next
        }
        #if DEBUG
        .onChange(of: gardenStore.debugAction, initial: true) { _, link in
            guard let link else { return }
            gardenStore.debugAction = nil
            guard link.pot < garden.potCount else { return }
            let offered = GardenPotAction.offered(for: link.pot, in: garden, carrying: planting.carried, isUpClose: closer.isNear)
            if let action = link.action(in: offered) { perform(action, on: link.pot) }
        }
        #endif
    }

    private func tray(isUpClose: Bool = false) -> some View {
        GardenTray(
            hint: hint, canIsLifted: scene.can != nil, shearsAreLifted: scene.shears != nil, isUpClose: isUpClose,
            canDrag: canDrag, shearsDrag: shearsDrag,
            onWaterAll: {
                endPlantedLine()
                scene.startRain()
            },
            onBuyCan: openCanSheet,
            seeds: GardenTraySeeds(
                planting: planting,
                packetIsLifted: packetAt != nil,
                packetDrag: packetDrag,
                open: { planting = .choosing(for: nil) },
                cancel: endCarry
            )
        )
    }

    private var hint: GardenHint {
        GardenHint(
            garden,
            rest: gardenStore.rest(from: store),
            wear: wear,
            canIsLifted: scene.can != nil,
            shearsAreLifted: scene.shears != nil && !closer.isNear,
            rainShelf: scene.rainingShelf,
            pillTakenAt: store.takenAt(on: store.today)
        )
    }

    private var wear: GardenHint.Wear? {
        #if DEBUG
        if let sample = gardenStore.sample { return sample.wear }
        #endif
        return GardenHint.Wear(store.scheduleSnapshot(for: store.today))
    }

    /// The shelves scroll inside the wall one at a time and rest on whole shelves, lowest shelves first. The
    /// wall is a picture, so it reads left to right in every language.
    private var wall: some View {
        GeometryReader { area in
            ScrollView(.vertical, showsIndicators: false) {
                GardenSceneView(scene: scene, garden: garden, layout: layout, shelvesInView: shelvesInView, shelfAway: closer.shelfAway, marks: potMarks, perform: perform, onShelfTap: offerShelf)
                    .overlay(alignment: .topLeading) { GardenShelfMarks(layout: layout, newShelf: garden.newShelf, openingShelf: openingShelf) }
                    .onGeometryChange(for: CGPoint.self) { $0.frame(in: .named(Self.space)).origin } action: { scene.origin = $0 }
                    .onGeometryChange(for: CGFloat.self) { -$0.frame(in: .scrollView).minY } action: {
                        scene.scrolled(to: $0)
                        closer.cancelPress(on: scene)
                        showShelves()
                    }
                    .modifier(GardenFingerTouch(onMove: { scene.touch(at: $0, velocity: $1) }, onLift: { scene.liftFinger() }))
                    .modifier(GardenShelfPress(
                        onDown: {
                            guard planting.carried == nil else { return }
                            closer.pressDown(at: $0, on: scene, screen: screen)
                        },
                        onCancel: { closer.cancelPress(on: scene) },
                        onTap: { closer.release(on: scene) }
                    ))
            }
            .scrollClipDisabled()
            .defaultScrollAnchor(.bottom)
            .scrollBounceBehavior(.basedOnSize)
            .scrollTargetBehavior(GardenShelfStops(layout: layout, scene: scene))
            .onChange(of: GardenLayout(width: area.size.width, shelves: garden.shelves, hasLockedShelf: garden.nextShelf != nil, viewport: area.size.height), initial: true) { _, next in
                layout = next
            }
        }
        .environment(\.layoutDirection, .leftToRight)
        .mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [.clear, .black], startPoint: .top, endPoint: .bottom)
                    .frame(height: Self.headroomFade)
                Rectangle()
            }
            .padding(.top, -Self.headroom)
        }
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { frame in
            wallClip = CGRect(x: frame.minX, y: frame.minY - Self.headroom, width: frame.width, height: frame.height + Self.headroom)
        }
        .overlay(alignment: .top) { topPin }
        .overlay(alignment: .trailing) { shelfRail }
    }

    private func showShelves() {
        let shown = layout.shelvesInView(atOffset: scene.scrollOffset)
        scene.shelvesInView = shown
        if shown != shelvesInView { shelvesInView = shown }
    }

    @ViewBuilder
    private var topPin: some View {
        if layout.lockPlace == .pin, let unlock = garden.nextShelf {
            Button(action: offerShelf) {
                GardenWallChip(icon: .lock, text: GardenCopy.nextShelfOpens(garden.shelves + 1, unlock, locale: locale))
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("gardenLockChip")
        }
    }

    /// One dot a shelf, top shelf at the top, in the margin beside the boards: the shelves in
    /// view are dark, the ones out of view light. It covers nothing on the wall.
    @ViewBuilder
    private var shelfRail: some View {
        if layout.scrolls, !shelvesInView.isEmpty {
            let gutter = layout.rowX + GardenLayout.margin * layout.unit
            GardenShelfRail(shelves: layout.shelves, inView: shelvesInView)
                .padding(.trailing, max(2, (gutter - GardenShelfRail.dot) / 2))
                .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: shelvesInView)
        }
    }

    // MARK: - The next shelf

    /// A frozen garden offers nothing, so its outline opens no sheet.
    private func offerShelf() {
        shelfOffer = garden.shelfOffer(streak: store.currentStreak)
    }

    /// The new shelf stays covered until the sheet has gone, then fades in.
    private func openShelf() {
        let shelf = garden.shelves + 1
        guard gardenStore.buyNextShelf() else { return }
        openingShelf = shelf
        scene.feedback.shelfOpened()
        shelfOffer = nil
    }

    private func revealOpenedShelf() {
        guard openingShelf != nil else { return }
        withAnimation(PillieMotion.animation(for: .entrance, accessibilityReduceMotion: reduceMotion)) {
            openingShelf = nil
        }
    }

    // MARK: - The can

    private var canDrag: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Self.space))
            .onChanged { drag in
                guard scene.rainingShelf == nil, scene.shears == nil else { return }
                let camera = closer.camera(wallOrigin: scene.origin)
                if scene.can == nil {
                    let width = closer.closeUp?.canWidth ?? layout.canWidth
                    scene.liftCan(at: camera.scene(drag.location), hasWater: garden.water == .full, width: width)
                    if garden.water != .full { scene.feedback.refused() }
                }
                let velocity = CGVector(dx: drag.velocity.width / camera.scale, dy: drag.velocity.height / camera.scale)
                scene.moveCan(to: camera.scene(drag.location), velocity: velocity)
            }
            .onEnded { _ in scene.dropCan() }
    }

    @ViewBuilder
    private var floatingCan: some View {
        if let can = scene.can {
            let camera = closer.camera(wallOrigin: scene.origin)
            Image("GardenCan")
                .resizable()
                .frame(width: can.size.width * camera.scale, height: can.size.height * camera.scale)
                .rotationEffect(.radians(can.tilt))
                .position(camera.screen(can.center))
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    // MARK: - The shears

    private var shearsDrag: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Self.space))
            .updating($holdsShears) { _, holds, _ in holds = true }
            .onChanged { drag in
                guard scene.can == nil, scene.rainingShelf == nil, !garden.isFrozen else { return }
                let camera = closer.camera(wallOrigin: scene.origin)
                let above = closer.isNear ? Self.bladeAboveFinger.near : Self.bladeAboveFinger.wall
                let blade = camera.scene(CGPoint(x: drag.location.x, y: drag.location.y - above))
                guard hasLiftedShears else {
                    hasLiftedShears = true
                    scene.liftShears(at: blade)
                    return
                }
                guard scene.shears != nil else { return }
                let velocity = CGVector(dx: drag.velocity.width / camera.scale, dy: drag.velocity.height / camera.scale)
                switch scene.moveShears(to: blade, velocity: velocity) {
                case .trimmed(let pot):
                    say("garden.shears.cut")
                    gardenStore.trimmed(pot)
                case .atSoil(let pot):
                    cutAtSoil(pot)
                case nil:
                    break
                }
            }
            .onEnded { _ in scene.dropShears() }
    }

    /// Drawn as the prototype holds them: the top of the picture just above the blade point, leaning
    /// with the swipe, the blades squeezing shut on each cut. With calm motion they neither lean nor squeeze.
    @ViewBuilder
    private var floatingShears: some View {
        if let shears = scene.shears {
            let camera = closer.camera(wallOrigin: scene.origin)
            let blade = camera.screen(shears.blade)
            let width = closer.isNear ? Self.shearsWidth.near : Self.shearsWidth.wall
            let height = width * 198 / 113
            let isCalm = closer.calmMotion
            let lean = Double(min(max(shears.swipe * camera.scale / 2600, -0.4), 0.4))
            Image("GardenShears")
                .resizable()
                .frame(width: width, height: height)
                .keyframeAnimator(initialValue: CGFloat(1), trigger: shears.snips) { picture, squeeze in
                    picture.scaleEffect(x: isCalm ? 1 : squeeze, y: 1)
                } keyframes: { _ in
                    KeyframeTrack {
                        CubicKeyframe(0.78, duration: 0.08)
                        CubicKeyframe(1, duration: 0.08)
                    }
                }
                .rotationEffect(.radians(isCalm ? 0 : lean))
                .position(x: blade.x, y: blade.y - 6 + height / 2)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    /// The shears at the soil, or VoiceOver's Remove: a dead plant goes at once, a living one,
    /// or a seed not up yet, asks first.
    private func cutAtSoil(_ pot: Int) {
        guard let plant = garden.plants[pot], !garden.isFrozen else { return }
        guard plant.isDead else {
            scene.dropShears()
            removing = GardenRemoveSheet.Pot(id: pot)
            return
        }
        remove(pot)
    }

    /// A cut never gives the seeds back.
    private func remove(_ pot: Int) {
        guard gardenStore.remove(pot) else { return }
        scene.feedback.cleared()
        say("garden.shears.cleared")
    }

    /// A line already showing stays as it is, so a run of cuts is read out once.
    private func say(_ key: String) {
        let text = GardenCopy.text(key, locale: locale)
        if toast?.text != text { toast = GardenToast.Message(text) }
    }

    // MARK: - Buying a can

    /// The streak, not the garden, says whether cans keep it: the garden's ledger starts on its
    /// first day and does not see the whole run.
    private func openCanSheet() {
        guard let offer = garden.canOffer else { return }
        let isTodayOnTrack = garden.can != nil && garden.can == garden.today
        let pitch = GardenCanPitch(
            offer: offer,
            seeds: garden.seeds,
            streakNow: store.currentStreak,
            streakIfCovered: store.streak(alsoCovering: offer.days),
            hasPillToTake: gardenStore.rest(from: store) == nil && !isTodayOnTrack
        )
        purchase = nil
        scene.feedback.prepare()
        canSale = CanSale(offer: offer, pitch: pitch)
    }

    /// Buys only against the offer the sheet showed. The plants ease up a step before the garden
    /// is adopted, so the lift plays on the wall.
    private func buyAskedCans() {
        guard let purchase else { return }
        self.purchase = nil
        let before = store.currentStreak
        guard garden.canOffer == purchase.offer, !gardenStore.buyCans(purchase.cans).isEmpty else { return }
        scene.ease(to: garden)
        scene.feedback.drank(.perkedUp)
        let after = store.streak(alsoCovering: garden.coveredDays)
        let text = after > before
            ? GardenCopy.formatted("garden.can.toast.holds", locale: locale, arguments: after)
            : GardenCopy.text("garden.can.toast.covered", locale: locale)
        toast = GardenToast.Message(text)
    }

    // MARK: - Planting

    /// The menu is up only while she chooses. Closing it any way but Plant chooses nothing.
    private var menuIsOpen: Binding<Bool> {
        Binding(
            get: { planting.isChoosing },
            set: { isOpen in
                if !isOpen, planting.isChoosing { planting = .idle }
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

    private func scenePoint(_ point: CGPoint) -> CGPoint {
        closer.camera(wallOrigin: scene.origin).scene(point)
    }

    private var packetDrag: some Gesture {
        DragGesture(minimumDistance: 6, coordinateSpace: .named(Self.space))
            .onChanged { packetAt = $0.location }
            .onEnded { drag in
                packetAt = nil
                guard let pot = layout.pot(at: scenePoint(drag.location), in: shelvesInView), let kind = planting.carried else { return }
                plant(kind, in: pot)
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

    /// Plant in the menu: she carries the packet to a pot, or it goes straight into the pot she
    /// opened the menu for.
    private func choose(_ kind: PlantKind) {
        guard case .choosing(let pot?) = planting else {
            planting = .carrying(kind)
            return
        }
        plant(kind, in: pot)
        if planting.isChoosing { planting = .idle }
    }

    /// A packet dropped or a pot tapped while she carries one. Only an empty pot takes it, and only
    /// `Garden.plant` spends seeds, so anything else leaves her carrying with nothing spent.
    private func plant(_ kind: PlantKind, in pot: Int) {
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

    // MARK: - Without a drag

    /// A pot's action from VoiceOver, on the wall or up close. Each goes the way the drag or tap
    /// it stands for goes.
    private func perform(_ action: GardenPotAction, on pot: Int) {
        switch action {
        case .plant(let kind):
            plant(kind, in: pot)
        case .plantHere:
            planting = .choosing(for: pot)
        case .water:
            endPlantedLine()
            if !scene.water(pot) { scene.feedback.refused() }
        case .trim:
            guard scene.trim(pot) else { return scene.feedback.refused() }
            say("garden.shears.cut")
            gardenStore.trimmed(pot)
        case .remove:
            cutAtSoil(pot)
        case .stepCloser:
            closer.stepCloser(to: pot, on: scene, screen: screen)
        }
    }

    private func endCarry() {
        packetAt = nil
        takenPot = nil
        planting = .idle
    }

    private func endPlantedLine() {
        if case .planted = planting { planting = .idle }
    }
}

/// The can sheet's offer and what it said about it, for `.sheet(item:)`.
private struct CanSale: Identifiable {
    let offer: CanOffer
    let pitch: GardenCanPitch
    let id = UUID()
}

private struct CanPurchase {
    let offer: CanOffer
    let cans: Int
}

private extension GardenHint.Wear {
    /// Nil unless today is a wearing day that counts. A patch is numbered within its own week.
    init?(_ snapshot: PillScheduleSnapshot?) {
        guard let snapshot, snapshot.isWornDay || snapshot.countsTowardAdherence else { return nil }
        let index = snapshot.cycleDayIndex
        guard (0..<snapshot.pack.activeDays).contains(index) else { return nil }
        switch snapshot.pack.method {
        case .patch: self = .patch(day: index % RoutineDialDay.daysPerPatch + 1, of: RoutineDialDay.daysPerPatch)
        case .ring: self = .ring(day: index + 1, of: snapshot.pack.activeDays)
        case .pill: return nil
        }
    }
}

/// Brings a scroll to rest on whole shelves (the board's `scroll-snap-align: end`), one shelf on
/// from where the finger let go.
private struct GardenShelfStops: ScrollTargetBehavior {
    let layout: GardenLayout
    let scene: GardenScene

    func updateTarget(_ target: inout ScrollTarget, context: TargetContext) {
        // A wall that grew or shrank asks with no speed: it goes where the scroll view puts it.
        guard context.velocity.dy != 0 else {
            target.rect.origin.y = layout.restingOffset(near: target.rect.minY)
            return
        }
        let current = MainActor.assumeIsolated { scene.scrollOffset }
        target.rect.origin.y = layout.restingOffset(near: target.rect.minY, from: current)
    }
}

/// "Garden" in one line with the seeds she holds, placed like the other tab roots' titles.
struct GardenHeader: View {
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
            GardenSeedChip(seeds: seeds)
        }
        // Already the largest words on the screen. Past this the title is cut short.
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
    }
}

/// The seeds she holds, in a white chip (`.chip`).
struct GardenSeedChip: View {
    let seeds: Int

    @Environment(\.locale) private var locale

    var body: some View {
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

/// Where the shelves in view sit among all the shelves. VoiceOver reads how many are above and
/// below, as the chips used to say.
private struct GardenShelfRail: View {
    static let dot: CGFloat = 5
    let shelves: Int
    let inView: Range<Int>

    @Environment(\.locale) private var locale

    var body: some View {
        let above = shelves - inView.upperBound
        let below = inView.lowerBound
        VStack(spacing: 6) {
            dots(above, shown: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(GardenCopy.shelvesAbove(above, locale: locale))
                .accessibilityIdentifier("gardenShelvesAbove")
                .accessibilityHidden(above == 0)
            dots(inView.count, shown: true)
                .accessibilityHidden(true)
            dots(below, shown: false)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(GardenCopy.shelvesBelow(below, locale: locale))
                .accessibilityIdentifier("gardenShelvesBelow")
                .accessibilityHidden(below == 0)
        }
    }

    @ViewBuilder
    private func dots(_ count: Int, shown: Bool) -> some View {
        if count > 0 {
            VStack(spacing: 6) {
                ForEach(0..<count, id: \.self) { _ in
                    Circle()
                        .fill(PillieTheme.textPrimary.opacity(shown ? 0.4 : 0.14))
                        .frame(width: Self.dot, height: Self.dot)
                }
            }
        }
    }
}
