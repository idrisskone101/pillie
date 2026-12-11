import SwiftUI

/// The sample garden between the blocking step's ask and Apple's prompt: 60 days of check-ins to
/// touch and step closer to, then her own empty shelf. It draws with the Garden tab's own scene,
/// layout and close view, and never reads or writes her garden.
struct GardenDemoView: View {
    /// The blocking step's words for her own shelf, with its trial line and its button on to Apple's prompt.
    let chrome: BlockingRehearsalChrome
    let isRequesting: Bool
    let appeared: Bool
    var opensOnYours = false
    let onBack: () -> Void
    let onFinish: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale

    @State private var demo = GardenDemoState()
    @State private var scene = GardenScene()
    @State private var closer = GardenCloser()
    /// What the wall shows now: the sample, a step of the rewind, or her empty shelf.
    @State private var shown = GardenDemoSample.garden
    @State private var layout = GardenLayout.empty
    @State private var screen = CGSize.zero
    @State private var wallClip = CGRect.null
    /// 0 to 1 over the shelves' arrival, top shelf first.
    @State private var arrival: CGFloat = 0
    @State private var upperShelves: CGFloat = 1
    /// Under Reduce Motion the rewind is a cross-fade of the whole wall.
    @State private var wallFade: CGFloat = 1
    @State private var touchedPot: Int?
    @State private var fingerIsDown = false
    /// Her finger, in this view's space, so a ring that was showing closes into it.
    @State private var fingerAt: CGPoint?
    @State private var lean: Task<Void, Never>?
    @State private var rewind: Task<Void, Never>?

    private static let space = "gardenDemo"

    private enum Screen: CaseIterable {
        case wall, near, yours
    }

    private var current: Screen {
        switch demo.phase {
        case .wall, .rewinding: .wall
        case .near: .near
        case .yours: .yours
        }
    }

    private var isRunning: Bool { scenePhase == .active }

    var body: some View {
        ZStack {
            // Under the page, so the header's back button and the footer's button stay on top of
            // the shelf up close, and a finger anywhere else reaches the shelf.
            GardenCloserView(closer: closer, scene: scene, garden: shown, wallClip: wallClip, perform: { _, _ in }, showsHeader: false) {
                Color.clear
            }
            page
        }
        .overlay { ring }
        .overlay { plantLabel }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { screen = $0 }
        .coordinateSpace(.named(Self.space))
        .onAppear(perform: open)
        // A debug link can reseed the garden while it is up.
        .onChange(of: opensOnYours) { open() }
        .onDisappear(perform: close)
        .onChange(of: appeared, initial: true) { arrive() }
        .onChange(of: isRunning, initial: true) {
            scene.configure(displayScale: displayScale, calmMotion: closer.calmMotion)
            if isRunning { scene.start() } else { scene.stop() }
        }
        .onChange(of: reduceMotion, initial: true) { closer.reducesMotion = reduceMotion }
        .onChange(of: closer.calmMotion) { scene.configure(displayScale: displayScale, calmMotion: closer.calmMotion) }
        .onChange(of: layout) {
            closer.reset(on: scene)
            scene.shelvesInView = 0..<layout.shelves
            scene.adopt(shown, layout: layout)
        }
        .onChange(of: closer.isNear) { send(closer.isNear ? .steppedCloser : .steppedBack) }
        .task(id: demo.timer) {
            guard let timer = demo.timer,
                  (try? await Task.sleep(for: .seconds(timer.duration(calm: reduceMotion)))) != nil
            else { return }
            send(.timerFired(timer))
        }
        .task(id: fingerIsDown ? nil : touchedPot) {
            guard touchedPot != nil, !fingerIsDown,
                  (try? await Task.sleep(for: .seconds(GardenDemoTiming.plantLabelLinger))) != nil
            else { return }
            touchedPot = nil
        }
    }

    // MARK: - Page

    private var page: some View {
        GeometryReader { proxy in
            let isCompact = proxy.size.height < 700
            VStack(spacing: 0) {
                ProtectionPlanProgressHeader(
                    progress: ProtectionPlanProgressIndex.progress(for: .appBlocking).titled(header),
                    onBack: back
                )
                .modifier(FadeInUp(appeared: appeared, delay: 0))
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, 8)
                .padding(.bottom, 12)

                copy(isCompact: isCompact)
                    .modifier(FadeInUp(appeared: appeared, delay: PillieTheme.stagger2))
                    .padding(.horizontal, 24)
                    .padding(.top, isCompact ? 16 : 34)
                    // Up close the shelf is under the words, and a finger there moves the shelf.
                    .allowsHitTesting(false)

                stage
                    .padding(.top, isCompact ? 12 : 20)
                    .layoutPriority(-1)

                footer
                    .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                    .padding(.top, isCompact ? 12 : 20)
                    .padding(.bottom, PillieTheme.onboardingCTABottomPadding)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
    }

    private var header: String {
        current == .yours ? chrome.header ?? "" : GardenDemoCopyKey.eyebrow.string(locale: locale)
    }

    private func words(for screen: Screen) -> (title: String, body: String) {
        switch screen {
        case .wall:
            (GardenDemoCopyKey.wallTitle.formatted(GardenDemoSample.days, locale: locale),
             GardenDemoCopyKey.wallBody.string(locale: locale))
        case .near:
            (GardenDemoCopyKey.nearTitle.string(locale: locale),
             GardenDemoCopyKey.nearBody.formatted(GardenDemoSample.kindCount, locale: locale))
        case .yours:
            (chrome.title, chrome.body ?? "")
        }
    }

    /// Every screen's words are laid out and only one shows, so the wall keeps its size as they change.
    private func copy(isCompact: Bool) -> some View {
        ZStack(alignment: .topLeading) {
            ForEach(Screen.allCases, id: \.self) { screen in
                let text = words(for: screen)
                VStack(alignment: .leading, spacing: 10) {
                    Text(text.title)
                        .font(.pillie(isCompact ? 32 : 38, weight: .extraBold))
                        .pillieTracking(isCompact ? -0.96 : -1.14)
                        .foregroundStyle(PillieTheme.textPrimary)
                        .lineLimit(3)
                        .minimumScaleFactor(0.6)
                        .fixedSize(horizontal: false, vertical: true)
                        .accessibilityAddTraits(.isHeader)
                    Text(text.body)
                        .font(.pillie(17, weight: .regular))
                        .foregroundStyle(PillieTheme.textMuted)
                        .lineSpacing(3)
                        .lineLimit(4)
                        .minimumScaleFactor(0.8)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(screen == current ? 1 : 0)
                .accessibilityHidden(screen != current)
            }
        }
        .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion), value: current)
    }

    // MARK: - The wall

    private var stage: some View {
        VStack(spacing: 12) {
            GeometryReader { area in
                wall
                    .offset(y: herShelfLift(in: area.size.height) * (1 - upperShelves))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .onChange(of: Self.wallLayout(for: area.size), initial: true) { _, next in layout = next }
            }
            chip
        }
        .opacity(closer.wallOpacity)
        .allowsHitTesting(!closer.isNear)
        .accessibilityHidden(closer.isNear)
    }

    /// How far her shelf rises once the shelves above it have faded, so it sits in the middle of
    /// the stage and not at its foot.
    private func herShelfLift(in height: CGFloat) -> CGFloat {
        let shelfMiddle = height - layout.height + layout.rowTop(0) + layout.rowHeight / 2
        return min(0, height / 2 - shelfMiddle)
    }

    /// Four whole shelves that never scroll: narrower than the screen where the height is short.
    private static func wallLayout(for size: CGSize) -> GardenLayout {
        let fits = size.height * GardenLayout.boardPhoneWidth / (CGFloat(GardenDemoSample.shelves) * GardenLayout.pitch * GardenLayout.shownScale)
        return GardenLayout(width: min(size.width, fits), shelves: GardenDemoSample.shelves, hasLockedShelf: false, viewport: size.height)
    }

    private var wall: some View {
        GardenDemoWall(
            scene: scene, layout: layout, shelfAway: closer.shelfAway, isCalm: reduceMotion,
            arrival: arrival, upperShelves: upperShelves
        )
        .frame(width: layout.width, height: layout.height)
        .opacity(wallFade)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .named(Self.space)) } action: { frame in
            scene.origin = frame.origin
            wallClip = CGRect(x: frame.minX, y: frame.minY - layout.plantRoom, width: frame.width, height: frame.height + layout.plantRoom)
        }
        .modifier(GardenFingerTouch(onMove: fingerMoved, onLift: { _ in fingerLifted() }))
        .modifier(GardenShelfPress(
            onDown: { point in
                guard demo.takesTouch else { return }
                closer.pressDown(at: point, on: scene, screen: screen)
            },
            onCancel: { closer.cancelPress(on: scene) },
            onTap: { closer.release(on: scene) }
        ))
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wallLabel)
        .accessibilityIdentifier("gardenDemoWall")
    }

    private var wallLabel: String {
        guard current != .yours else { return chrome.body ?? chrome.title }
        return [
            GardenDemoCopyKey.sampleChip.string(locale: locale),
            GardenDemoCopyKey.plants.formatted(GardenDemoSample.plantCount, locale: locale),
            GardenDemoCopyKey.wallTitle.formatted(GardenDemoSample.days, locale: locale),
        ].joined(separator: ", ")
    }

    @ViewBuilder
    private var chip: some View {
        if let chip = demo.chip {
            GardenDemoChip(text: chip == .shelf
                ? GardenDemoCopyKey.shelfChip.string(locale: locale)
                : GardenDemoCopyKey.sampleChip.string(locale: locale))
                .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion), value: chip)
        } else {
            GardenDemoChip(text: GardenDemoCopyKey.sampleChip.string(locale: locale))
                .hidden()
        }
    }

    // MARK: - Footer

    private var footer: some View {
        // The trial line is laid out from the start, so the wall does not shrink when it shows.
        VStack(spacing: 0) {
            if !chrome.footnotes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(chrome.footnotes.enumerated()), id: \.offset) { _, footnote in
                        BlockingRehearsalFootnote(footnote: footnote)
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 16)
                .opacity(current == .yours ? 1 : 0)
                .accessibilityHidden(current != .yours)
                .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion), value: current)
            }

            Button(action: primaryTapped) {
                HStack(spacing: 10) {
                    if isRequesting {
                        ProgressView().tint(.white)
                    } else {
                        Text(primaryTitle)
                    }
                }
            }
            .buttonStyle(.pillieDark)
            .disabled(isRequesting || demo.phase == .rewinding)
            .accessibilityIdentifier("blockingRehearsalPrimary")
        }
        .modifier(FadeInUp(appeared: appeared, delay: PillieTheme.stagger2))
    }

    private var primaryTitle: String {
        current == .yours
            ? chrome.primary?.title ?? GardenDemoCopyKey.yoursCTA.string(locale: locale)
            : GardenDemoCopyKey.showMine.string(locale: locale)
    }

    private func primaryTapped() {
        if demo.phase == .yours {
            onFinish()
        } else {
            send(.showMineTapped)
        }
    }

    private func back() {
        if closer.isNear {
            closer.stepBack(on: scene)
        } else {
            onBack()
        }
    }

    // MARK: - The hint and the label

    private var ring: some View {
        GardenDemoRingLayer(scene: scene, ring: demo.ring, isCalm: reduceMotion, frame: ringFrame, closingAnchor: closingAnchor)
    }

    /// In this view's space: round the sunflower's flower at its size, or round one shelf.
    private func ringFrame(_ ring: GardenDemoState.Ring) -> CGRect? {
        let origin = scene.origin
        switch ring {
        case .bloom:
            guard let bloom = scene.bloom(of: GardenDemoSample.sunflowerPot) else { return nil }
            let radius = max(bloom.radius, 14)
            return CGRect(x: origin.x + bloom.center.x - radius, y: origin.y + bloom.center.y - radius, width: radius * 2, height: radius * 2)
        case .shelf:
            let shelf = GardenDemoSample.shelfAsked
            let top = layout.rowTop(shelf) - layout.rowHeight * 0.2
            return CGRect(x: origin.x + layout.rowX, y: origin.y + top, width: layout.rowWidth, height: layout.rowHeight * 1.2)
        }
    }

    private func closingAnchor(in frame: CGRect) -> UnitPoint {
        guard let fingerAt, frame.width > 0, frame.height > 0 else { return .center }
        return UnitPoint(x: (fingerAt.x - frame.minX) / frame.width, y: (fingerAt.y - frame.minY) / frame.height)
    }

    @ViewBuilder
    private var plantLabel: some View {
        ZStack {
            if let pot = touchedPot, demo.phase == .wall, let planting = GardenDemoSample.planting(in: pot) {
                let soil = layout.soilPoint(pot)
                let x = min(max(scene.origin.x + soil.x, 80), max(screen.width - 80, 80))
                let y = scene.origin.y + soil.y - layout.rowHeight * 0.95 - 16
                GardenDemoPlantLabel(text: GardenDemoCopyKey.plantLabel.formatted(
                    GardenCopy.name(of: planting.kind, locale: locale), planting.day, locale: locale
                ))
                .position(x: x, y: y)
                .id(pot)
                .transition(.opacity)
            }
        }
        .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: touchedPot)
        .allowsHitTesting(false)
    }

    // MARK: - Her finger

    private func fingerMoved(_ point: CGPoint, velocity: CGVector) {
        lean?.cancel()
        lean = nil
        guard demo.takesTouch else { return }
        scene.touch(at: point, velocity: velocity)
        if !fingerIsDown { fingerIsDown = true }
        guard let pot = GardenDemoSample.pot(at: point, in: layout, garden: shown), pot != touchedPot else { return }
        fingerAt = CGPoint(x: scene.origin.x + point.x, y: scene.origin.y + point.y)
        touchedPot = pot
        send(.plantTouched)
    }

    private func fingerLifted() {
        scene.liftFinger()
        fingerIsDown = false
    }

    // MARK: - Events and effects

    private func send(_ event: GardenDemoEvent) {
        for effect in demo.handle(event) {
            switch effect {
            case .lean: leanSunflower()
            // The ring's removal closes it into her finger (`closingAnchor`).
            case .closeRing: break
            case .rewind: startRewind()
            }
        }
    }

    private func open() {
        demo = GardenDemoState(opensOnYours: opensOnYours, hints: !voiceOver)
        shown = opensOnYours ? GardenDemoSample.yours : GardenDemoSample.garden
        upperShelves = opensOnYours ? CGFloat(GardenDemoTiming.upperShelvesAtRest) : 1
        guard layout != .empty else { return }
        scene.adopt(shown, layout: layout)
    }

    private func close() {
        lean?.cancel()
        rewind?.cancel()
        scene.stop()
    }

    /// The shelves arrive once the page has, top shelf first.
    private func arrive() {
        guard appeared, arrival == 0 else { return }
        let animation: Animation = reduceMotion
            ? PillieMotion.animation(for: .entrance, accessibilityReduceMotion: true)
            : .linear(duration: GardenDemoTiming.wallSettles)
        withAnimation(animation) { arrival = 1 }
    }

    /// One push swept across the sunflower's flower, as a finger brushing it gives. It ticks
    /// nothing, and her own finger takes over from it at once.
    private func leanSunflower() {
        guard !reduceMotion, let bloom = scene.bloom(of: GardenDemoSample.sunflowerPot) else { return }
        lean?.cancel()
        lean = Task { @MainActor in
            let from = CGPoint(x: bloom.center.x - bloom.radius * 2.5, y: bloom.center.y)
            let to = CGPoint(x: bloom.center.x + bloom.radius * 0.8, y: bloom.center.y)
            let steps = 9
            let velocity = CGVector(dx: (to.x - from.x) / CGFloat(GardenDemoTiming.leanSweep), dy: 0)
            scene.touch(at: from, velocity: .zero, quiet: true)
            for step in 1...steps {
                guard (try? await Task.sleep(for: .seconds(GardenDemoTiming.leanSweep / Double(steps)))) != nil else { return }
                let share = CGFloat(step) / CGFloat(steps)
                scene.touch(at: CGPoint(x: from.x + (to.x - from.x) * share, y: from.y), velocity: velocity, quiet: true)
            }
            scene.liftFinger()
        }
    }

    /// Every plant steps back through its stages, top shelf first, and the upper shelves fade,
    /// until her one shelf of five empty pots is left. Under Reduce Motion the wall cross-fades.
    private func startRewind() {
        lean?.cancel()
        touchedPot = nil
        scene.liftFinger()
        if closer.isNear { closer.stepBack(on: scene) }
        guard !reduceMotion else {
            let half = GardenDemoTiming.rewindCalmFade / 2
            withAnimation(.easeIn(duration: half)) { wallFade = 0 } completion: {
                show(GardenDemoSample.yours, easing: false)
                upperShelves = CGFloat(GardenDemoTiming.upperShelvesAtRest)
                withAnimation(.easeOut(duration: half)) { wallFade = 1 }
            }
            return
        }
        withAnimation(.easeInOut(duration: GardenDemoTiming.rewindShelvesFade).delay(GardenDemoRewind.upperShelvesFade)) {
            upperShelves = CGFloat(GardenDemoTiming.upperShelvesAtRest)
        }
        rewind?.cancel()
        rewind = Task { @MainActor in
            let start = Date.now
            while !Task.isCancelled {
                let elapsed = Date.now.timeIntervalSince(start)
                show(GardenDemoRewind.garden(at: elapsed), easing: true)
                if elapsed >= GardenDemoRewind.total(calm: false) { return }
                try? await Task.sleep(for: .milliseconds(30))
            }
        }
    }

    /// Eased first, so a plant shrinks back a stage instead of jumping.
    private func show(_ garden: Garden, easing: Bool) {
        guard garden != shown else { return }
        if easing { scene.ease(to: garden) }
        shown = garden
        scene.adopt(garden, layout: layout)
    }
}

/// The sample wall, drawn on every simulated frame like the Garden tab's, with each shelf's
/// arrival and the upper shelves' fade. Shelf 0 is hers and never fades.
private struct GardenDemoWall: View, Animatable {
    let scene: GardenScene
    let layout: GardenLayout
    let shelfAway: Int?
    let isCalm: Bool
    var arrival: CGFloat
    var upperShelves: CGFloat

    var animatableData: AnimatablePair<CGFloat, CGFloat> {
        get { AnimatablePair(arrival, upperShelves) }
        set {
            arrival = newValue.first
            upperShelves = newValue.second
        }
    }

    private static let entrance = UnitCurve.bezier(startControlPoint: UnitPoint(x: 0.2, y: 0.8), endControlPoint: UnitPoint(x: 0.2, y: 1))

    var body: some View {
        Canvas(rendersAsynchronously: true) { context, _ in
            _ = scene.frame
            context.translateBy(x: 0, y: layout.plantRoom)
            // Top shelf first, so a tall plant on a lower shelf stands in front of the board above it.
            for shelf in (0..<layout.shelves).reversed() where shelf != shelfAway {
                let shown = presence(of: shelf)
                guard shown.opacity > 0 else { continue }
                guard shown.opacity < 1 || shown.rise > 0 else {
                    GardenSceneView.draw(shelf, of: scene, picture: scene.shelfPicture, in: &context)
                    continue
                }
                var row = context
                row.opacity = shown.opacity
                row.translateBy(x: 0, y: shown.rise)
                row.drawLayer { layer in
                    GardenSceneView.draw(shelf, of: scene, picture: scene.shelfPicture, in: &layer)
                }
            }
        }
        .frame(width: layout.width, height: layout.height + layout.plantRoom)
        .padding(.top, -layout.plantRoom)
        .accessibilityHidden(true)
    }

    /// Fades in and rises on Entrance, each shelf `shelfStagger` after the one above. Calm: fades only.
    private func presence(of shelf: Int) -> (opacity: Double, rise: CGFloat) {
        let rest = shelf == 0 ? 1 : Double(upperShelves)
        guard !isCalm else { return (Double(arrival) * rest, 0) }
        let order = Double(layout.shelves - 1 - shelf)
        let duration = PillieMotion.profile(for: .entrance).duration
        let local = min(max((Double(arrival) * GardenDemoTiming.wallSettles - order * GardenDemoTiming.shelfStagger) / duration, 0), 1)
        let eased = Self.entrance.value(at: local)
        return (eased * rest, GardenDemoTiming.shelfRise * CGFloat(1 - eased))
    }
}

/// The hint's ring, placed again on every simulated frame so it stays on the bloom as the plant
/// leans. Its own view, so only it redraws with the scene while a ring shows.
private struct GardenDemoRingLayer: View {
    let scene: GardenScene
    let ring: GardenDemoState.Ring?
    let isCalm: Bool
    let frame: (GardenDemoState.Ring) -> CGRect?
    let closingAnchor: (CGRect) -> UnitPoint

    var body: some View {
        ZStack {
            if let ring {
                let _ = scene.frame
                if let place = frame(ring) {
                    GardenDemoRing(
                        isShelf: ring == .shelf,
                        growth: ring == .shelf ? GardenDemoTiming.shelfRingGrowth : GardenDemoTiming.ringGrowth,
                        isCalm: isCalm
                    )
                    .frame(width: place.width, height: place.height)
                    .position(x: place.midX, y: place.midY)
                    .id(ring)
                    .transition(isCalm ? AnyTransition.opacity : AnyTransition.asymmetric(
                        insertion: .identity,
                        removal: .scale(scale: 0.2, anchor: closingAnchor(place)).combined(with: .opacity)
                    ))
                }
            }
        }
        .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: isCalm), value: ring)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A thin coral ring with a faint fill. It opens at its size, grows and fades on Drift; under
/// Reduce Motion it fades in and out where it is.
private struct GardenDemoRing: View {
    let isShelf: Bool
    let growth: CGFloat
    let isCalm: Bool

    private enum Step {
        case start, shown, gone
    }

    @State private var step = Step.start

    var body: some View {
        outline
            .scaleEffect(!isCalm && step == .gone ? 1 + growth : 1)
            .opacity(isCalm ? (step == .shown ? 1 : 0) : (step == .gone ? 0 : 1))
            .onAppear {
                guard isCalm else {
                    withAnimation(PillieMotion.animation(for: .drift)) { step = .gone }
                    return
                }
                withAnimation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: true)) {
                    step = .shown
                } completion: {
                    withAnimation(PillieMotion.animation(for: .drift, accessibilityReduceMotion: true)) { step = .gone }
                }
            }
    }

    @ViewBuilder
    private var outline: some View {
        if isShelf {
            RoundedRectangle(cornerRadius: 16)
                .fill(PillieTheme.coral.opacity(0.12))
                .overlay(RoundedRectangle(cornerRadius: 16).strokeBorder(PillieTheme.coral, lineWidth: 2))
        } else {
            Circle()
                .fill(PillieTheme.coral.opacity(0.12))
                .overlay(Circle().strokeBorder(PillieTheme.coral, lineWidth: 2))
        }
    }
}

/// "Sunflower · day 41", over the plant she touched.
private struct GardenDemoPlantLabel: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.pillie(13, weight: .bold))
            .foregroundStyle(PillieTheme.cardWhite)
            .lineLimit(1)
            .padding(.horizontal, 12)
            .padding(.vertical, 6)
            .background(Capsule().fill(PillieTheme.textPrimary))
            .fixedSize()
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            .accessibilityIdentifier("gardenDemoPlantLabel")
    }
}

/// The small chip under the sample wall: "Sample garden", or how to step closer.
private struct GardenDemoChip: View {
    let text: String

    var body: some View {
        HStack(spacing: 7) {
            Circle()
                .fill(PillieTheme.coral)
                .frame(width: 6, height: 6)
            Text(text)
                .font(.pillie(13, weight: .bold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.opacity)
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
        .accessibilityIdentifier("gardenDemoChip")
    }
}
