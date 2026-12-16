//
//  BlockingRehearsalView.swift
//  Pillie
//
//  The open blocking step. A thin shell around `BlockingRehearsalState`: it
//  draws the state, forwards what she does as events, and carries out effects.
//

import FamilyControls
import SwiftUI

struct BlockingRehearsalView: View {
    @Environment(PillStore.self) private var store
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var state = BlockingRehearsalState()
    @State private var showPicker = false
    @State private var pauseCardNudges = 0
    /// Counts past any clip, so every shake reaches the state, which knows
    /// when her check-in is done.
    @State private var shakeDetector = ShakeDetectionManager(requiredShakes: .max)
    @State private var appeared = false
    @AppStorage(BlockingRehearsalView.demoSeenKey) private var demoSeen = false
    @AppStorage(BlockingRehearsalView.gardenSeenKey) private var gardenSeen = false
    #if DEBUG
    @AppStorage(BlockingRehearsalDebugSeed.storageKey) private var debugSeedLink = ""
    #endif

    let distractionChoices: Set<DistractionChoice>
    /// She asked for a garden, so the sample garden plays first.
    var gardenLeads = false
    /// The launch splash is still over the screen. The rehearsal opens when it
    /// clears, so a resumed first beat does not play where she cannot see it.
    var isCovered = false
    let onBack: () -> Void
    let onContinue: () -> Void
    let onRemindersOnly: () -> Void

    private let telemetry = BlockingRehearsalTelemetry()
    private let actions = BlockingSetupActions()
    private let shakeFeedback = ShakeConfirmationInteractionFeedback()

    static let demoSeenKey = "onboarding_blocking_rehearsal_seen"
    static let gardenSeenKey = "onboarding_garden_demo_seen"

    private var blockingManager: AppBlockingManager { .shared }

    private var script: BlockingRehearsalScript {
        let script = BlockingRehearsalScript(
            distractionChoices: distractionChoices,
            method: store.contraceptiveMethod,
            reminderHour: store.reminderHour,
            reminderMinute: store.reminderMinute
        )
        #if DEBUG
        if let featuredApp = BlockingRehearsalDebugSeed(link: debugSeedLink)?.featuredApp {
            return BlockingRehearsalScript(
                featuredApp: featuredApp,
                method: script.method,
                reminderHour: script.reminderHour,
                reminderMinute: script.reminderMinute
            )
        }
        #endif
        return script
    }

    private func content(for script: BlockingRehearsalScript) -> BlockingRehearsalContent {
        BlockingRehearsalContent.localized(
            script: script,
            locale: locale,
            trialClock: SubscriptionManager.shared.plusAccessState.trialClock
        )
    }

    private func chrome(
        for stage: BlockingRehearsalStage,
        in content: BlockingRehearsalContent
    ) -> BlockingRehearsalChrome {
        content.chrome(
            for: stage,
            refusal: state.refusal,
            isAuthorized: state.isAuthorized,
            hasEntitlement: SubscriptionManager.shared.hasEntitlement
        )
    }

    private var opening: BlockingRehearsalOpening {
        let opening = BlockingRehearsalOpening(
            demoSeen: demoSeen,
            hasSelection: blockingManager.selectionState.hasSelection,
            isAuthorized: blockingManager.isAuthorized,
            shakesToCheckIn: script.shakeClip.shakeCount,
            gardenOn: GardenSwitch.isOn,
            gardenSeen: gardenSeen,
            gardenLeads: gardenLeads
        )
        #if DEBUG
        var seeded = opening
        seeded.debugSeed = BlockingRehearsalDebugSeed(link: debugSeedLink)
        return seeded
        #else
        return opening
        #endif
    }

    private var opensGardenGrown: Bool {
        #if DEBUG
        BlockingRehearsalDebugSeed(link: debugSeedLink)?.opensGrown ?? false
        #else
        false
        #endif
    }

    private static var handover: AnyTransition {
        .asymmetric(
            insertion: .identity,
            removal: .opacity.animation(.linear(duration: GardenDemoTiming.handoverFade))
        )
    }

    private var coverIsUp: Bool {
        state.stage == .shake || (state.stage == .paused && state.isLeavingBeat)
    }

    private var coverAnimation: Animation {
        guard !reduceMotion else { return .easeInOut(duration: 0.3) }
        // Lets her see Open Pillie press before the coral spreads.
        return .easeInOut(duration: 0.4).delay(coverIsUp ? 0.1 : 0)
    }

    var body: some View {
        let script = script
        let content = content(for: script)
        return ZStack {
            PillieTheme.bg.ignoresSafeArea()

            if let stage = state.stage {
                // The ask waits under the cover, so pulling the coral back
                // reveals it instead of the beat she just left.
                // The garden and the page share the header and, from picks, the dark
                // button, so neither blinks: whichever arrives is there at once and
                // whichever leaves fades where it stands, the garden on top.
                if stage == .garden {
                    GardenDemoView(
                        chrome: chrome(for: .garden, in: content),
                        appeared: appeared,
                        buttonStays: state.gardenFollowsPicks,
                        leavingTitle: chrome(for: .picks, in: content).primary?.title,
                        opensGrown: opensGardenGrown,
                        onBack: { send(.gardenBackTapped) },
                        onFinish: { send(.gardenFinished) }
                    )
                    .transition(Self.handover)
                    .zIndex(0.5)
                } else {
                    page(stage == .shake ? .ask : stage, isLive: stage != .shake, script: script, content: content)
                        .accessibilityHidden(stage == .shake)
                        .transition(Self.handover)
                        // Named, or the page drops behind the background the moment it
                        // leaves and vanishes instead of fading under the garden.
                        .zIndex(0.25)
                }

                if coverIsUp {
                    PillieTheme.coral
                        .ignoresSafeArea()
                        .transition(reduceMotion ? .opacity : .coralSpread)
                        .zIndex(1)
                }

                if stage == .shake {
                    BlockingRehearsalShakeBeat(
                        clip: script.shakeClip,
                        chrome: chrome(for: .shake, in: content),
                        progress: state.shakeProgress ?? ShakeProgress(shakes: 0, total: script.shakeClip.shakeCount),
                        revealed: state.shakeRevealed,
                        onBack: onBack,
                        send: send
                    )
                    .transition(.opacity.animation(.easeOut(duration: 0.2)))
                    .zIndex(2)
                }
            }
        }
        .animation(coverAnimation, value: coverIsUp)
        // Drives the handover's removal fade: a transition does not run outside an animation.
        .animation(.linear(duration: GardenDemoTiming.handoverFade), value: state.stage == .garden)
        .familyActivityPicker(
            isPresented: $showPicker,
            selection: Bindable(blockingManager).activitySelection
        )
        .onChange(of: isCovered, initial: true) { _, isCovered in
            guard !isCovered, !appeared else { return }
            send(.appeared(opening))
            // Set on the first frame, the entrance has nothing to animate
            // from and the page just appears. One frame later it plays.
            Task {
                try? await Task.sleep(for: .milliseconds(50))
                appeared = true
            }
        }
        #if DEBUG
        .onChange(of: debugSeedLink) { _, link in
            if let seed = BlockingRehearsalDebugSeed(link: link) {
                // A seed may have drawn access as not yet asked. The next one
                // starts from the real answer again.
                send(.authorizationChanged(isAuthorized: blockingManager.isAuthorized))
                send(.debugSeeded(seed))
            }
        }
        #endif
        .onDisappear {
            shakeDetector.stopDetecting()
        }
        .task(id: state.timer) {
            guard let timer = state.timer else { return }
            do {
                try await Task.sleep(for: timer.duration)
            } catch {
                return
            }
            send(.timerFired(timer))
        }
        .onChange(of: state.listensForShake, initial: true) { _, listens in
            if listens {
                shakeDetector.startDetecting()
            } else {
                shakeDetector.stopDetecting()
            }
        }
        .onChange(of: shakeDetector.shakeCount) { old, count in
            if count > old { send(.shaken) }
        }
        .onChange(of: blockingManager.selectionState.hasSelection) { _, hasSelection in
            send(.selectionChanged(hasSelection: hasSelection))
        }
        .onChange(of: blockingManager.isAuthorized) { _, isAuthorized in
            send(.authorizationChanged(isAuthorized: isAuthorized))
        }
    }

    // MARK: - Page

    private func page(
        _ stage: BlockingRehearsalStage,
        isLive: Bool,
        script: BlockingRehearsalScript,
        content: BlockingRehearsalContent
    ) -> some View {
        let chrome = chrome(for: stage, in: content)
        return GeometryReader { proxy in
            let isCompact = proxy.size.height < 700
            VStack(spacing: 0) {
                ProtectionPlanProgressHeader(
                    progress: ProtectionPlanProgressIndex.progress(for: .appBlocking)
                        .titled(chrome.header ?? ""),
                    onBack: onBack
                )
                .modifier(FadeInUp(appeared: appeared, delay: 0))
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.top, 8)
                .padding(.bottom, 12)

                copy(chrome, isCompact: isCompact)
                    .id(stage)
                    .transition(.opacity)
                    .modifier(FadeInUp(appeared: appeared, delay: PillieTheme.stagger2))
                    .padding(.horizontal, 24)
                    .padding(.top, isCompact ? 16 : 34)

                card(stage, isLive: isLive, script: script, content: content)
                    .modifier(CardRise(appeared: appeared, reduceMotion: reduceMotion))
                    .padding(.top, isCompact ? 16 : 26)
                    .layoutPriority(-1)

                footer(chrome, isLive: isLive)
                    .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                    .padding(.top, chrome.primary == nil ? 0 : (isCompact ? 16 : 26))
                    .padding(.bottom, PillieTheme.onboardingCTABottomPadding)
            }
        }
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .animation(.easeInOut(duration: reduceMotion ? 0.2 : 0.3), value: stage)
    }

    private func copy(_ chrome: BlockingRehearsalChrome, isCompact: Bool) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(chrome.title)
                .font(.pillie(isCompact ? 32 : 38, weight: .extraBold))
                .pillieTracking(isCompact ? -0.96 : -1.14)
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(3)
                .minimumScaleFactor(0.6)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityAddTraits(.isHeader)

            if let body = chrome.body {
                Text(body)
                    .font(.pillie(17, weight: .regular))
                    .foregroundStyle(PillieTheme.textMuted)
                    .lineSpacing(3)
                    .lineLimit(4)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func card(
        _ stage: BlockingRehearsalStage,
        isLive: Bool,
        script: BlockingRehearsalScript,
        content: BlockingRehearsalContent
    ) -> some View {
        if let scene = BlockingRehearsalPhoneCard.Scene(stage) {
            BlockingRehearsalPhoneCard(
                stage: scene,
                isLeaving: state.isLeavingBeat,
                isLive: isLive,
                script: script,
                content: content,
                nudges: pauseCardNudges,
                send: send
            )
            .padding(.horizontal, 24)
            .transition(.opacity)
        } else if stage == .picks {
            ScrollView(showsIndicators: false) {
                BlockingRehearsalPicksCard(
                    content: content,
                    onChange: { send(.chooseTapped) }
                )
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(.bottom, 8)
            }
            .scrollBounceBehavior(.basedOnSize)
            .transition(.opacity)
        } else {
            Group {
                if BlockingRehearsalContent.showsPromptPreview(for: state.refusal) {
                    ViewThatFits(in: .vertical) {
                        ForEach(BlockingRehearsalRefusedCard.Drawing.allCases, id: \.self) { drawing in
                            BlockingRehearsalRefusedCard(content: content, drawing: drawing)
                        }
                    }
                    .padding(.horizontal, 24)
                } else {
                    Color.clear
                }
            }
            .transition(.opacity)
        }
    }

    // MARK: - Footer

    private func footer(_ chrome: BlockingRehearsalChrome, isLive: Bool) -> some View {
        let shown = appeared && isLive
        // Under Reduce Motion the footer comes in together, not in steps.
        let step = reduceMotion ? 0 : 0.05
        return VStack(spacing: 0) {
            if !chrome.footnotes.isEmpty {
                VStack(alignment: .leading, spacing: 10) {
                    ForEach(Array(chrome.footnotes.enumerated()), id: \.offset) { index, footnote in
                        BlockingRehearsalFootnote(footnote: footnote)
                            .modifier(FadeInUp(appeared: shown, delay: Double(index) * step))
                    }
                }
                .padding(.horizontal, 6)
                .padding(.bottom, 16)
            }

            if let primary = chrome.primary {
                Button {
                    send(primary.event)
                } label: {
                    HStack(spacing: 10) {
                        if state.isRequesting {
                            ProgressView().tint(.white)
                        } else {
                            Text(primary.title)
                            if primary.showsArrow {
                                PillieIcon(.arrowRight, size: 20)
                            }
                        }
                    }
                }
                .buttonStyle(.pillieDark)
                .disabled(state.isRequesting)
                .modifier(FadeInUp(appeared: shown, delay: Double(chrome.footnotes.count) * step))
                .accessibilityIdentifier("blockingRehearsalPrimary")
            }

            if let quietTitle = chrome.quietTitle {
                Button(quietTitle) {
                    send(.remindersOnlyTapped)
                }
                .buttonStyle(.pillieQuiet)
                .disabled(state.isRequesting)
                .padding(.top, 6)
                .accessibilityIdentifier("blockingRehearsalRemindersOnly")
            }
        }
    }

    // MARK: - Events and effects

    private func send(_ event: BlockingRehearsalEvent) {
        for effect in state.handle(event) {
            perform(effect)
        }
    }

    private func perform(_ effect: BlockingRehearsalEffect) {
        switch effect {
        case .shakeLanded(let progress):
            shakeFeedback.shakeLanded(on: progress, accessibilityReduceMotion: reduceMotion)
        case .nudgePauseCard:
            if !reduceMotion { pauseCardNudges += 1 }
            InteractionFeedback.live.perform(.lowRiskTap)
        case .persistDemoSeen:
            demoSeen = true
        case .persistGardenSeen:
            gardenSeen = true
        case .authorize:
            Task {
                send(.authorizationResolved(await actions.authorize()))
            }
        case .presentPicker:
            showPicker = true
        case .saveAndContinue:
            if actions.saveSelection(store: store) {
                onContinue()
            }
        case .useRemindersOnly:
            onRemindersOnly()
        case .leaveBack:
            onBack()
        case .report(let signal):
            telemetry.record(signal)
        }
    }
}

/// The phone card arrives after the words, rising further and slower than
/// they do, so the demo reads as something about to start.
private struct CardRise: ViewModifier {
    let appeared: Bool
    let reduceMotion: Bool

    func body(content: Content) -> some View {
        content
            .offset(y: appeared || reduceMotion ? 0 : 40)
            .scaleEffect(appeared || reduceMotion ? 1 : 0.96, anchor: .top)
            .opacity(appeared ? 1 : 0)
            .animation(
                reduceMotion
                    ? .easeOut(duration: 0.3).delay(0.2)
                    : .spring(response: 0.7, dampingFraction: 0.86).delay(0.35),
                value: appeared
            )
    }
}

private extension AnyTransition {
    static var coralSpread: AnyTransition {
        .modifier(active: CoralSpread(progress: 0), identity: CoralSpread(progress: 1))
    }
}

private struct CoralSpread: ViewModifier, Animatable {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.clipShape(SpreadingCircle(progress: progress))
    }
}

private struct SpreadingCircle: Shape {
    var progress: CGFloat

    var animatableData: CGFloat {
        get { progress }
        set { progress = newValue }
    }

    func path(in rect: CGRect) -> Path {
        let center = CGPoint(x: rect.midX, y: rect.minY + rect.height * 0.86)
        // The coral ignores the safe area, so the circle has to reach past
        // `rect`. The diagonal is farther than any screen corner.
        let radius = hypot(rect.width, rect.height) * progress
        return Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2))
    }
}

#Preview {
    BlockingRehearsalView(
        distractionChoices: [.instagram],
        onBack: {},
        onContinue: {},
        onRemindersOnly: {}
    )
    .environment(PillStore.previewStore())
}
