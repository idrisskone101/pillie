import SwiftUI

/// The sample garden at the end of the blocking step, in front of the way out she chose. Her
/// first pot holds a seed, Show me plays 60 days of check-ins in a few seconds, and the grown wall
/// leads off the step. It draws with the Garden tab's own scene and layout, and never reads or
/// writes her garden. Nothing on it takes a touch but its buttons.
struct GardenDemoView: View {
    /// The blocking step's words for the grown wall, with its trial line and its button off the step.
    let chrome: BlockingRehearsalChrome
    let appeared: Bool
    /// The screen before had its dark button where Show me is: the capsule stays and only its words change.
    let buttonStays: Bool
    /// That button's words, which fade off the capsule as Show me fades onto it.
    var leavingTitle: String?
    var opensGrown = false
    let onBack: () -> Void
    let onFinish: () -> Void

    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.displayScale) private var displayScale

    @State private var demo = GardenDemoState()
    @State private var scene = GardenScene()
    /// What the wall shows now.
    @State private var shown = GardenDemoSample.garden(on: 0)
    @State private var layout = GardenLayout.empty
    /// The day the title counts while the garden plays.
    @State private var day = 1
    @State private var openShelves = 1
    /// The open shelves before the last ones opened, so shelves opening together follow each other.
    @State private var openedFrom = 1
    /// The thin line under the wall, 0 to 1 over the time-lapse.
    @State private var progress: CGFloat = 0
    /// Under Reduce Motion, Show me cross-fades the whole wall.
    @State private var wallFade: CGFloat = 1
    /// Set once the garden is on screen, so its content comes in over the screen it replaced.
    @State private var entered = false
    @State private var haloBreathes = false
    @State private var growing: Task<Void, Never>?
    @State private var playing: Task<Void, Never>?
    @AccessibilityFocusState private var focusedTitle: Screen?

    /// The coral family's text tone: the coral itself is too light to read at this size.
    private static let eyebrowInk = PillieTheme.IconTone.ringCoral.line

    private var isRunning: Bool { scenePhase == .active }

    var body: some View {
        GeometryReader { proxy in
            let isCompact = proxy.size.height < 700
            VStack(spacing: 0) {
                ProtectionPlanProgressHeader(
                    progress: ProtectionPlanProgressIndex.progress(for: .appBlocking).titled(chrome.header ?? ""),
                    onBack: onBack
                )
                .modifier(FadeInUp(appeared: appeared, delay: 0))
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, 8)
                .padding(.bottom, 12)

                copy(isCompact: isCompact)
                    .modifier(FadeInUp(appeared: entered, delay: GardenDemoTiming.wordsIn))
                    .padding(.horizontal, 24)
                    .padding(.top, isCompact ? 12 : 24)

                stage
                    .modifier(FadeInUp(appeared: entered, delay: GardenDemoTiming.wallIn))
                    .padding(.top, isCompact ? 8 : 12)
                    .layoutPriority(-1)

                footer
                    .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                    .padding(.top, isCompact ? 12 : 20)
                    .padding(.bottom, PillieTheme.onboardingCTABottomPadding)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .onAppear {
            open()
            // Set on the first frame, the entrance has nothing to animate from. One frame later it plays.
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(50))
                entered = true
                guard !reduceMotion,
                      (try? await Task.sleep(for: .seconds(GardenDemoTiming.haloBreathFrom))) != nil
                else { return }
                breathe()
            }
        }
        // A debug link can reseed the garden while it is up.
        .onChange(of: opensGrown) { open() }
        .onDisappear(perform: close)
        .onChange(of: isRunning, initial: true) {
            scene.configure(displayScale: displayScale, calmMotion: reduceMotion)
            if isRunning { scene.start() } else { scene.stop() }
        }
        .onChange(of: reduceMotion) { scene.configure(displayScale: displayScale, calmMotion: reduceMotion) }
        .onChange(of: layout) {
            scene.shelvesInView = 0..<layout.shelves
            scene.adopt(shown, layout: layout)
        }
        .onChange(of: demo.phase) {
            if demo.phase == .grown { focusedTitle = .grown }
        }
    }

    // MARK: - Words

    private enum Screen: CaseIterable, Hashable {
        case seed, playing, grown
    }

    private var current: Screen {
        switch demo.phase {
        case .seed: .seed
        case .playing: .playing
        case .grown: .grown
        }
    }

    /// Every screen's words are laid out and only one shows, so the wall keeps its size as they change.
    private func copy(isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(GardenDemoCopyKey.eyebrow.string(locale: locale))
                .font(.pillie(14, weight: .semibold))
                .foregroundStyle(Self.eyebrowInk)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
            ZStack(alignment: .topLeading) {
                ForEach(Screen.allCases, id: \.self) { screen in
                    VStack(alignment: .leading, spacing: 10) {
                        title(of: screen, isCompact: isCompact)
                        Text(words(of: screen))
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
        }
        .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion), value: current)
    }

    /// Each title takes one line, at the largest size it fits, and wraps to two only at the smallest.
    private func title(of screen: Screen, isCompact: Bool) -> some View {
        let sizes = isCompact ? Self.compactTitleSizes : Self.titleSizes
        let smallest = sizes[sizes.count - 1]
        return ViewThatFits(in: .horizontal) {
            ForEach(sizes, id: \.self) { size in
                titleLine(of: screen, size: size)
                    .lineLimit(1)
            }
            titleLine(of: screen, size: smallest)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(PillieTheme.textPrimary)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
        .accessibilityFocused($focusedTitle, equals: screen)
    }

    private static let titleSizes: [CGFloat] = [34, 30, 26]
    private static let compactTitleSizes: [CGFloat] = [30, 26]

    /// The day counts over a hidden last day, so the size it fits at holds for the whole count.
    private func titleLine(of screen: Screen, size: CGFloat) -> some View {
        ZStack(alignment: .leading) {
            if screen == .playing {
                Text(GardenDemoCopyKey.day.formatted(GardenDemoSample.days, locale: locale))
                    .monospacedDigit()
                    .hidden()
            }
            Text(titleWords(of: screen))
                .monospacedDigit()
                // A day lasts 83 ms, shorter than any digit transition: the digits change in place.
                .contentTransition(.identity)
        }
        .font(.pillie(size, weight: .extraBold))
        .pillieTracking(-0.03 * size)
    }

    private func titleWords(of screen: Screen) -> String {
        switch screen {
        case .seed: GardenDemoCopyKey.seedTitle.string(locale: locale)
        case .playing: GardenDemoCopyKey.day.formatted(day, locale: locale)
        case .grown: chrome.title
        }
    }

    private func words(of screen: Screen) -> String {
        switch screen {
        case .seed: GardenDemoCopyKey.seedBody.formatted(GardenDemoSample.days, locale: locale)
        case .playing: GardenDemoCopyKey.playingBody.string(locale: locale)
        case .grown: chrome.body ?? ""
        }
    }

    // MARK: - The wall

    private var stage: some View {
        VStack(spacing: 14) {
            GeometryReader { area in
                wall
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                    .onChange(of: Self.wallLayout(for: area.size), initial: true) { _, next in layout = next }
            }
            GardenDemoProgressLine(progress: progress)
                .frame(width: max(layout.rowWidth - 24, 0), height: 3)
                .opacity(current == .playing ? 1 : 0)
                .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion), value: current)
                .accessibilityHidden(true)
        }
    }

    /// Four whole shelves that never scroll, sized from the first screen: narrower than the
    /// screen where the height is short.
    private static func wallLayout(for size: CGSize) -> GardenLayout {
        let fits = size.height * GardenLayout.boardPhoneWidth / (CGFloat(GardenDemoSample.shelves) * GardenLayout.pitch * GardenLayout.shownScale)
        return GardenLayout(width: min(size.width, fits), shelves: GardenDemoSample.shelves, hasLockedShelf: false, viewport: size.height)
    }

    /// Top shelf first, so a tall plant on a lower shelf stands in front of the board above it.
    private var wall: some View {
        ZStack(alignment: .topLeading) {
            ForEach((0..<GardenDemoSample.shelves).reversed(), id: \.self) { shelf in
                let isOpen = shelf < openShelves
                GardenDemoShelf(scene: scene, layout: layout, shelf: shelf, isOpen: isOpen)
                    .opacity(isOpen ? 1 : 0)
                    .offset(y: isOpen || reduceMotion ? 0 : GardenDemoTiming.shelfRise)
                    .animation(
                        PillieMotion.animation(for: .entrance, accessibilityReduceMotion: reduceMotion)
                            .delay(Double(max(shelf - openedFrom, 0)) * GardenDemoTiming.shelfStagger),
                        value: isOpen
                    )
            }
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
        .opacity(wallFade)
        .environment(\.layoutDirection, .leftToRight)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(wallLabel)
        .accessibilityIdentifier("gardenDemoWall")
    }

    private var wallLabel: String {
        let words = [
            GardenDemoCopyKey.sampleNote.string(locale: locale),
            GardenDemoCopyKey.plants.formatted(shown.plants.count, locale: locale),
        ]
        guard current == .grown else { return words.joined(separator: ", ") }
        return (words + [GardenDemoCopyKey.grownTitle.formatted(GardenDemoSample.days, locale: locale)]).joined(separator: ", ")
    }

    // MARK: - Footer

    private var footer: some View {
        VStack(spacing: 0) {
            // The grown wall's lines are laid out from the start, under the note, so the wall
            // does not shrink when they show.
            ZStack(alignment: .bottom) {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(chrome.footnotes.enumerated()), id: \.offset) { _, footnote in
                        BlockingRehearsalFootnote(footnote: footnote)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .opacity(current == .grown ? 1 : 0)
                .accessibilityHidden(current != .grown)
                Text(GardenDemoCopyKey.sampleNote.string(locale: locale))
                    .font(.pillie(14, weight: .regular))
                    .foregroundStyle(PillieTheme.textMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .opacity(current == .grown ? 0 : 1)
                    .accessibilityHidden(true)
                    .accessibilityIdentifier("gardenDemoNote")
            }
            .padding(.horizontal, 6)
            .padding(.bottom, 16)
            .animation(PillieMotion.animation(for: .standard, accessibilityReduceMotion: reduceMotion), value: current)
            .modifier(FadeInUp(appeared: entered, delay: GardenDemoTiming.noteIn))

            button
                .modifier(FadeInUp(appeared: entered || buttonStays, delay: GardenDemoTiming.noteIn))
                .accessibilityIdentifier("blockingRehearsalPrimary")
        }
    }

    @ViewBuilder
    private var button: some View {
        switch demo.phase {
        case .seed:
            Button {
                send(.showMeTapped(calm: reduceMotion))
            } label: {
                buttonTitle(GardenDemoCopyKey.showMe.string(locale: locale), over: buttonStays ? leavingTitle : nil)
            }
            .buttonStyle(.pillieDark)
            .background {
                Capsule()
                    .fill(PillieTheme.coral.opacity(0.45))
                    .padding(-GardenDemoTiming.haloSpread)
                    .scaleEffect(haloBreathes ? GardenDemoTiming.haloScale : 1)
                    .opacity(entered ? 1 : 0)
                    .animation(
                        PillieMotion.animation(for: .entrance, accessibilityReduceMotion: reduceMotion)
                            .delay(GardenDemoTiming.haloIn),
                        value: entered
                    )
            }
        case .playing:
            Button {
                send(.skipTapped)
            } label: {
                buttonTitle(GardenDemoCopyKey.skip.string(locale: locale))
            }
            .buttonStyle(.pillieSecondary)
            .frame(height: PillieTheme.ctaHeight)
            .background {
                Capsule()
                    .fill(PillieTheme.cardWhite)
                    .overlay(Capsule().strokeBorder(PillieTheme.hairline, lineWidth: 1))
            }
        case .grown:
            Button(action: onFinish) {
                buttonTitle(chrome.primary?.title ?? GardenDemoCopyKey.grownCTA.string(locale: locale))
            }
            .buttonStyle(.pillieDark)
        }
    }

    /// Where the button stayed from the screen before, that screen's words fade off it with the
    /// screen, and its own fade in once they are gone.
    private func buttonTitle(_ words: String, over leaving: String? = nil) -> some View {
        Text(words)
            .opacity(entered || !buttonStays ? 1 : 0)
            .animation(
                PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion)
                    .delay(GardenDemoTiming.labelIn),
                value: entered
            )
            .overlay {
                if let leaving {
                    Text(leaving)
                        .fixedSize()
                        .opacity(entered ? 0 : 1)
                        .animation(.linear(duration: GardenDemoTiming.handoverFade), value: entered)
                        .accessibilityHidden(true)
                }
            }
    }

    /// The halo round Show me breathes once it is in. Under Reduce Motion it holds still.
    private func breathe() {
        guard !reduceMotion, !haloBreathes else { return }
        withAnimation(.easeInOut(duration: GardenDemoTiming.haloBreath).repeatForever(autoreverses: true)) {
            haloBreathes = true
        }
    }

    // MARK: - Events and effects

    private func send(_ event: GardenDemoEvent) {
        for effect in demo.handle(event) {
            switch effect {
            case .play: play()
            case .jumpToEnd: jumpToEnd()
            case .crossFadeToEnd: crossFadeToEnd()
            }
        }
    }

    /// Back on the seed with only her first pot planted. The seed comes up into its first leaves,
    /// and while she reads, the rigs of the plants still to come are built one at a time so the time-lapse
    /// builds none.
    private func open() {
        growing?.cancel()
        playing?.cancel()
        demo = GardenDemoState(opensGrown: opensGrown)
        let start = opensGrown ? GardenDemoSample.days : 0
        shown = GardenDemoSample.garden(on: start)
        day = max(start, 1)
        openShelves = GardenDemoSample.shelvesOpen(on: start)
        openedFrom = openShelves
        progress = opensGrown ? 1 : 0
        wallFade = 1
        scene.timeLapse = (GardenDemoTiming.growthPace, GardenDemoTiming.drawEvery)
        if layout != .empty { scene.adopt(shown, layout: layout) }
        guard !opensGrown else { return }
        growing = Task { @MainActor in
            guard (try? await Task.sleep(for: .seconds(GardenDemoTiming.sproutDelay))) != nil else { return }
            show(wall(on: 1))
            for planting in GardenDemoSample.plantings.sorted(by: { $0.day < $1.day }) where planting.day > GardenDemoSample.firstLeaves {
                guard (try? await Task.sleep(for: .seconds(GardenDemoTiming.buildSpacing))) != nil else { return }
                if let plant = GardenDemoSample.garden(on: planting.day).plants[planting.pot] {
                    scene.prepare(plant, in: planting.pot)
                }
            }
        }
    }

    private func close() {
        growing?.cancel()
        playing?.cancel()
        scene.stop()
    }

    private func play() {
        playing?.cancel()
        show(day: 1)
        withAnimation(.linear(duration: GardenDemoTiming.playLength)) { progress = 1 }
        playing = Task { @MainActor in
            let start = Date.now
            let span = Double(GardenDemoSample.days - 1)
            while !Task.isCancelled {
                let share = min(Date.now.timeIntervalSince(start) / GardenDemoTiming.playLength, 1)
                show(day: 1 + Int((span * share).rounded(.down)))
                if share >= 1 {
                    send(.playFinished)
                    return
                }
                try? await Task.sleep(for: .milliseconds(30))
            }
        }
    }

    private func jumpToEnd() {
        playing?.cancel()
        withAnimation(PillieMotion.animation(for: .quick)) { progress = 1 }
        show(day: GardenDemoSample.days)
    }

    /// Reduce Motion: day 1 fades out and day 60 fades in, with no days between.
    private func crossFadeToEnd() {
        growing?.cancel()
        let half = GardenDemoTiming.calmCrossFade / 2
        withAnimation(.easeIn(duration: half)) { wallFade = 0 } completion: {
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) { show(day: GardenDemoSample.days) }
            withAnimation(.easeOut(duration: half)) { wallFade = 1 }
        }
    }

    /// Opens the shelves the streak has reached by `next`, with one soft tick, and grows the wall
    /// to that day when anything on it changed.
    private func show(day next: Int) {
        guard next != day || shown != wall(on: next) else { return }
        day = next
        let open = GardenDemoSample.shelvesOpen(on: next)
        if open > openShelves {
            openedFrom = openShelves
            openShelves = open
            InteractionFeedback.live.perform(.choice)
        }
        show(wall(on: next))
    }

    /// The sample on `day`, once her seed is up: it never goes back under its first leaves.
    private func wall(on day: Int) -> Garden {
        GardenDemoSample.garden(on: max(day, GardenDemoSample.firstLeaves))
    }

    /// Eased first, so a plant grows into its next stage instead of jumping, as on the Garden tab.
    private func show(_ garden: Garden) {
        guard garden != shown else { return }
        scene.ease(to: garden)
        shown = garden
        scene.adopt(garden, layout: layout)
    }
}

/// One shelf of the sample wall, drawn on every simulated frame like the Garden tab's wall. A
/// shelf the streak has not opened draws nothing.
private struct GardenDemoShelf: View {
    let scene: GardenScene
    let layout: GardenLayout
    let shelf: Int
    let isOpen: Bool

    var body: some View {
        // As big as the shelf's own box, which reaches above its row by the room a plant may grow
        // into: four canvases the size of the wall cost four walls a frame.
        let box = layout.sceneBox(shelf: shelf)
        Canvas(rendersAsynchronously: true) { context, _ in
            // Before the frame is read, so a shelf not yet open is not drawn again on every frame.
            guard isOpen else { return }
            _ = scene.frame
            context.translateBy(x: 0, y: -box.minY)
            GardenSceneView.draw(shelf, of: scene, picture: scene.shelfPicture, in: &context)
        }
        .frame(width: layout.width, height: box.height)
        .offset(y: box.minY)
        .accessibilityHidden(true)
    }
}

/// The thin line under the wall while it grows: a track and its coral fill.
private struct GardenDemoProgressLine: View {
    let progress: CGFloat

    var body: some View {
        Capsule()
            .fill(PillieTheme.hairline)
            .overlay(alignment: .leading) {
                GeometryReader { track in
                    Capsule()
                        .fill(PillieTheme.coral)
                        .frame(width: track.size.width * min(max(progress, 0), 1))
                }
            }
    }
}
