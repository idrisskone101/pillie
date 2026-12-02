//
//  ShakeConfirmView.swift
//  Pillie
//

import SwiftUI

struct ShakeConfirmationInteractionFeedback {
    struct Response: Equatable {
        let motion: PillieMotion.Semantic
        let motionProfile: PillieMotion.Profile
    }

    private let feedback: InteractionFeedback
    private let performanceTier: PerformanceTier

    init(
        feedback: InteractionFeedback = .live,
        performanceTier: PerformanceTier = .standard
    ) {
        self.feedback = feedback
        self.performanceTier = performanceTier
    }

    @discardableResult
    func shakeLanded(on progress: ShakeProgress, accessibilityReduceMotion: Bool) -> Response {
        let (intent, motion): (InteractionFeedback.Intent, PillieMotion.Semantic) =
            if progress.isDone {
                (.success, .rewardSpring)
            } else if progress.isPastHalfway {
                (.rareHighEnergy, .quick)
            } else {
                (.meaningfulCommit, .quick)
            }
        feedback.perform(intent)
        return Response(
            motion: motion,
            motionProfile: PillieMotion.profile(
                for: motion,
                accessibilityReduceMotion: accessibilityReduceMotion,
                performanceTier: performanceTier
            )
        )
    }
}

struct ShakeConfirmView: View {
    let action: DoseScheduleAction
    let streak: StreakChange
    /// Where Home's card is now: read when the screen opens, and again when it leaves.
    let origin: () -> ShakeOrigin?
    /// Logs the check-in. Home puts its card in the taken layout before the way back starts.
    let onConfirm: () -> Void
    /// The way back starts on this frame.
    let onLeave: (ShakeLeave) -> Void
    /// The way back has landed: the cover can go.
    let onDismiss: () -> Void

    @Environment(PillStore.self) private var store
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.locale) private var locale
    @State private var shakeManager: ShakeDetectionManager
    @State private var hasConfirmed = false
    @State private var revealedAt: Date?
    @State private var from: ShakeOrigin?
    /// The plate's place on the settled screen, in global points.
    @State private var plateRest: CGRect?
    @State private var motion = Motion()
    private let shakeFeedback = ShakeConfirmationInteractionFeedback()
    private let performanceTier = PerformanceTier.current

    /// Where each part of the transition stands. Every flag animates on its own curve (`ShakeMotion`).
    private struct Motion: Equatable {
        var hasOpened = false
        /// The surface fills the screen and the plate is in its place.
        var grown = false
        /// The patch over the card's own place: its content fades under it.
        var veiled = false
        /// The foil blister on its white plate shows, not the small pill.
        var plated = false
        var contentShown = false
        var contentRisen = false
        /// Grown and at rest: nothing is clipped to the surface any more.
        var settled = false
        var leave: ShakeLeave?
        /// Reduce Motion's whole-screen fade.
        var faded = false
    }

    private static let stageSize = CGSize(width: 390, height: 372)
    private static let halftoneSize = CGSize(width: 374, height: 372)
    private static let plateDiameter: CGFloat = 236
    /// The clips were drawn for the old 270 plinth. This puts the blister 203 across on the 236 plate, as on the board.
    private static let clipScale: CGFloat = 0.857
    private static let autoConfirmDelay: Duration = .seconds(1.6)
    private static let shakesWithoutAClip = 3
    /// Time for Home to lay its card out in the taken layout under the cover.
    private static let landingLayoutWait: Duration = .milliseconds(50)

    init(
        action: DoseScheduleAction,
        streak: StreakChange,
        origin: @escaping () -> ShakeOrigin?,
        onConfirm: @escaping () -> Void,
        onLeave: @escaping (ShakeLeave) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.action = action
        self.streak = streak
        self.origin = origin
        self.onConfirm = onConfirm
        self.onLeave = onLeave
        self.onDismiss = onDismiss
        from = origin()
        shakeManager = ShakeDetectionManager(
            requiredShakes: ShakeClip(action: action)?.shakeCount ?? Self.shakesWithoutAClip
        )
    }

    private var progress: ShakeProgress {
        ShakeProgress(shakes: shakeManager.shakeCount, total: shakeManager.requiredShakes)
    }

    private var isRevealed: Bool { revealedAt != nil }

    private var shownProgress: ShakeProgress { progress.shown(revealed: isRevealed) }

    private var clip: ShakeClip? { ShakeClip(action: action) }
    private var digits: StreakOdometerDigits {
        StreakOdometerDigits(from: streak.before, to: streak.after)
    }

    private var stageAnimation: Animation {
        PillieMotion.animation(for: .rewardSpring, accessibilityReduceMotion: accessibilityReduceMotion)
    }

    /// Reduce Motion, a constrained device, or no card to grow from: the screen cross-fades.
    private var isCalm: Bool {
        accessibilityReduceMotion || performanceTier == .constrained || from == nil
    }

    /// Today's pill travels only when Home showed one.
    private var travelFrom: CGRect? { isCalm ? nil : from?.pill }

    private var eyebrow: String {
        guard action.method == .pill else {
            let dayOfTotal = SettingsPresentation.cycleDay(day: action.cycleDay, total: action.cycleLength, locale: locale)
            return "\(DueActionCopy.localizedLabel(for: action, locale: locale)) · \(dayOfTotal)"
        }
        let regimen = store.pack.regimen
        let weekday = action.date.formatted(.dateTime.weekday(.wide).locale(locale))
        let pill = HomePackProgress.title(for: regimen.day(atIndex: action.cycleDay - 1), in: regimen, locale: locale)
        return "\(weekday) · \(pill)"
    }

    private var foreground: Color { isRevealed ? .white : PillieTheme.textPrimary }

    /// Coral on the screen. On the way it is the card's colour (amber on a late day), and
    /// after a check-in the surface is coral again before it lands.
    private var surfaceColor: Color {
        switch motion.leave {
        case .cancelled: from?.fill ?? PillieTheme.coral
        case .checkedIn: PillieTheme.coral
        case nil:
            if isRevealed { PillieTheme.patchChangeRose } else if motion.grown { PillieTheme.coral } else { from?.fill ?? PillieTheme.coral }
        }
    }

    var body: some View {
        GeometryReader { proxy in
            let insets = proxy.safeAreaInsets
            let screen = CGRect(
                x: 0,
                y: 0,
                width: proxy.size.width + insets.leading + insets.trailing,
                height: proxy.size.height + insets.top + insets.bottom
            )
            ZStack(alignment: .topLeading) {
                surface(screen: screen)

                screenContent
                    .padding(insets)
                    .frame(width: screen.width, height: screen.height)
                    .clipShape(clip(screen: screen))
            }
            .frame(width: screen.width, height: screen.height)
            .ignoresSafeArea()
            .opacity(isCalm && !motion.faded ? 0 : 1)
        }
        .presentationBackground(.clear)
        .animation(stageAnimation, value: progress)
        .animation(stageAnimation, value: isRevealed)
        .onChange(of: plateRest != nil, initial: true) { _, measured in
            if measured { open() }
        }
        .onDisappear {
            shakeManager.stopDetecting()
        }
        .onChange(of: shakeManager.shakeCount) { oldValue, newValue in
            guard newValue > oldValue else { return }
            if shakeManager.isComplete {
                shakeManager.stopDetecting()
            }
            shakeFeedback.shakeLanded(on: progress, accessibilityReduceMotion: accessibilityReduceMotion)
        }
        .task(id: motion.hasOpened) {
            guard motion.hasOpened else { return }
            try? await Task.sleep(for: isCalm ? ShakeMotion.calmDetectionAfterOpen : ShakeMotion.detectionAfterOpen)
            // Starting resets the count, so a tap that beat the plate keeps its shakes.
            guard !Task.isCancelled, motion.leave == nil, shakeManager.shakeCount == 0 else { return }
            shakeManager.startDetecting()
        }
        .task(id: isRevealed) {
            guard isRevealed else { return }
            do {
                try await Task.sleep(for: Self.autoConfirmDelay)
            } catch {
                return
            }
            confirm()
        }
        #if DEBUG || PILLIE_FRAME_PROBE
        .onReceive(NotificationCenter.default.publisher(for: .pillieShakeProbe)) { note in
            switch note.object as? String {
            case "cancel": leave(.cancelled)
            case "confirm": confirm()
            default: break
            }
        }
        #endif
    }

    // MARK: - Surface

    @ViewBuilder
    private func surface(screen: CGRect) -> some View {
        if let from, !isCalm {
            ShakeSurfaceShape.resting(on: from, grown: motion.grown, screen: screen, cutsOutCard: !motion.settled)
                .fill(surfaceColor, style: FillStyle(eoFill: true))
            // Half a point wider than the cut-out, so the two edges never leave a seam.
            // It stays in the tree on the settled screen, where it is the surface's own colour.
            RoundedRectangle(cornerRadius: ShakeMotion.cardRadius, style: .continuous)
                .fill(surfaceColor)
                .frame(width: from.card.width + 1, height: from.card.height + 1)
                .position(x: from.card.midX, y: from.card.midY)
                .opacity(motion.veiled ? 1 : 0)
        } else {
            surfaceColor
        }
    }

    /// The screen's content shows only inside the surface until the surface is the screen.
    private func clip(screen: CGRect) -> ShakeSurfaceShape {
        guard let from, !isCalm, !motion.settled else {
            return ShakeSurfaceShape(frame: screen, radius: 0)
        }
        return .resting(on: from, grown: motion.grown, screen: screen, cutsOutCard: false)
    }

    // MARK: - Opening and leaving

    private func open() {
        guard !motion.hasOpened else { return }
        motion.hasOpened = true
        if isCalm {
            motion.grown = true
            motion.plated = true
            motion.contentShown = true
            motion.contentRisen = true
            motion.settled = true
            withAnimation(ShakeMotion.calmFade) { motion.faded = true }
            return
        }
        #if DEBUG || PILLIE_FRAME_PROBE
        TabSwitchFrameProbe.shared.beginTransition(label: "shake-open", duration: 0.7)
        #endif
        withAnimation(PillieMotion.animation(for: .surfaceOpen)) {
            motion.grown = true
        } completion: {
            if motion.leave == nil { motion.settled = true }
        }
        withAnimation(ShakeMotion.veilIn) { motion.veiled = true }
        motion.plated = true
        motion.contentShown = true
        motion.contentRisen = true
    }

    private func leave(_ leave: ShakeLeave) {
        guard motion.leave == nil else { return }
        shakeManager.stopDetecting()
        from = origin() ?? from
        onLeave(leave)
        if isCalm {
            motion.leave = leave
            withAnimation(ShakeMotion.calmFade) {
                motion.faded = false
            } completion: {
                onDismiss()
            }
            return
        }
        #if DEBUG || PILLIE_FRAME_PROBE
        TabSwitchFrameProbe.shared.beginTransition(
            label: leave == .checkedIn ? "shake-done" : "shake-cancel",
            duration: leave == .checkedIn ? 0.9 : 0.6
        )
        #endif
        motion.settled = false
        motion.contentShown = false
        motion.plated = false
        withAnimation(PillieMotion.animation(for: .surfaceClose)) {
            motion.grown = false
            motion.leave = leave
        }
        withAnimation(ShakeMotion.veilOut) {
            motion.veiled = false
        } completion: {
            onDismiss()
        }
    }

    private func reveal() {
        guard revealedAt == nil else { return }
        revealedAt = PillieClock.now
    }

    private func confirm() {
        guard !hasConfirmed, motion.leave == nil else { return }
        hasConfirmed = true
        onConfirm()
        Task { @MainActor in
            try? await Task.sleep(for: Self.landingLayoutWait)
            leave(.checkedIn)
        }
    }

    // MARK: - Screen

    /// Board "A2 · Touch, refined", Shake: heading, the 372 stage, the streak tile, the two buttons.
    private var screenContent: some View {
        VStack(spacing: 0) {
            header
                .padding(.top, 26)
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .modifier(entrance(0))

            stageArea
                .layoutPriority(1)

            Group {
                if let revealedAt {
                    loggedNote(at: revealedAt)
                } else {
                    streakTile
                }
            }
            .transition(.opacity)
            .padding(.horizontal, PillieTheme.screenHorizontalPadding)
            .modifier(entrance(1))

            actions
                .padding(.top, 44)
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)

            Spacer(minLength: 12)
        }
    }

    private func entrance(_ order: Int) -> ShakeEntrance {
        ShakeEntrance(shown: motion.contentShown, risen: motion.contentRisen, delay: ShakeMotion.contentDelays[order])
    }

    private var header: some View {
        VStack(spacing: 10) {
            Text(eyebrow)
                .font(.pillie(15, weight: .medium))
                .foregroundStyle(foreground.opacity(isRevealed ? 1 : 0.7))
                .paperLineHeight(20, fontSize: 15)

            Text(shownProgress.headline(streak: streak).text(locale: locale))
                .font(.pillie(34, weight: .extraBold))
                .pillieTracking(-0.68)
                .foregroundStyle(foreground)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .paperLineHeight(38, fontSize: 34)
                .contentTransition(.opacity)
        }
        .multilineTextAlignment(.center)
    }

    private var stageArea: some View {
        GeometryReader { proxy in
            let scale = min(
                proxy.size.width / Self.stageSize.width,
                proxy.size.height / Self.stageSize.height,
                1
            )
            stageContent
                .frame(width: Self.stageSize.width, height: Self.stageSize.height)
                .scaleEffect(scale)
                .frame(width: proxy.size.width, height: proxy.size.height)
        }
        .frame(maxHeight: Self.stageSize.height)
        .contentShape(Rectangle())
        .onTapGesture {
            shakeManager.simulateShake()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.string("today.action.shake", locale: locale))
        .accessibilityValue(
            PillieLocalization.formatted(
                "accessibility.shake.progress",
                locale: locale,
                arguments: Int64(shakeManager.shakeCount),
                Int64(shakeManager.requiredShakes)
            )
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityIdentifier("shakeConfirmStage")
    }

    private var stageContent: some View {
        ZStack {
            Image("ShakeHalftone\(shownProgress.halftoneIndex)")
                .resizable()
                .frame(width: Self.halftoneSize.width, height: Self.halftoneSize.height)
                .opacity(isRevealed ? 0.5 : 1)
                .transaction { $0.animation = nil }
                .modifier(StageEntrance(shown: motion.contentShown, risen: motion.contentRisen))
                .accessibilityHidden(true)

            // The plate's place at rest. It sits beside the plate, outside its travel, so the
            // measure never follows the movement it drives.
            Color.clear
                .frame(width: Self.plateDiameter, height: Self.plateDiameter)
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: { rest in
                    plateRest = rest
                }

            if travelFrom != nil {
                // The pill as Home draws it, under the plate until the plate has faded away.
                traveller
                .opacity(motion.plated ? 0 : 1)
                .animation(
                    .linear(duration: 0.01).delay(motion.plated ? ShakeMotion.smallPillHidesAt : ShakeMotion.smallPillShowsAt),
                    value: motion.plated
                )
                .modifier(travel)
                .accessibilityHidden(true)
            }

            if isRevealed {
                heroCounter
                    .opacity(motion.contentShown ? 1 : 0)
                    .animation(ShakeMotion.contentOut, value: motion.contentShown)
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            } else {
                plinth
                    .transition(.scale(scale: 0.5).combined(with: .opacity))
            }

            if travelFrom != nil, isRevealed {
                // The popped blister that lands back on today's slot.
                plate {
                    Image(clip?.poses.last?.shell ?? "ShakeLayerBlisterEmpty")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: (clip?.side ?? 300) * Self.clipScale, height: (clip?.side ?? 300) * Self.clipScale)
                        .blendMode(.multiply)
                }
                .opacity(motion.plated ? 1 : 0)
                .animation(ShakeMotion.plateOut, value: motion.plated)
                .opacity(motion.leave == .checkedIn ? 1 : 0)
                .animation(.linear(duration: 0.08), value: motion.leave)
                .modifier(travel)
                .accessibilityHidden(true)
            }
        }
    }

    /// What Home draws in the slot: the patch or ring dish, or today's blister.
    @ViewBuilder
    private var traveller: some View {
        if let photo = from?.photo {
            Image(photo)
                .resizable()
                .scaledToFill()
                .frame(width: Self.plateDiameter, height: Self.plateDiameter)
                .clipShape(Circle())
        } else {
            PackTodayBlister(
                kind: action.type == .pillSugar ? .sugarPill : .active,
                isPopped: motion.leave == .checkedIn,
                side: Self.plateDiameter
            )
        }
    }

    private var travel: ShakePlateTravel {
        ShakePlateTravel(pill: travelFrom, rest: plateRest, grown: motion.grown, designSide: Self.plateDiameter)
    }

    private func plate(@ViewBuilder on content: () -> some View) -> some View {
        ZStack {
            Circle()
                .fill(Color.white)
                .frame(width: Self.plateDiameter, height: Self.plateDiameter)
                .shadow(color: Color(hex: "D66E68").opacity(0.35), radius: 12, y: 14)
            content()
        }
    }

    @ViewBuilder
    private var plinth: some View {
        let stage = plate {
            if let clip {
                ShakeStopMotionStage(clip: clip, shakes: progress.shakes, onFinished: reveal)
                    .scaleEffect(Self.clipScale)
            } else {
                Text(action.method.emoji)
                    .font(.system(size: 96))
                    .task(id: progress.isDone) {
                        if progress.isDone { reveal() }
                    }
            }
        }
        if travelFrom != nil {
            stage
                .opacity(motion.plated ? 1 : 0)
                .animation(motion.plated ? ShakeMotion.plateIn : ShakeMotion.plateOut, value: motion.plated)
                .modifier(travel)
        } else {
            stage.modifier(StageEntrance(shown: motion.contentShown, risen: motion.contentRisen))
        }
    }

    /// The white streak tile (it was tried as glass and dropped).
    private var streakTile: some View {
        HStack(spacing: 16) {
            PillieIcon(.flame, tone: .coral, size: 22)
                .frame(width: 18, height: 22)
                .accessibilityHidden(true)

            StreakOdometer(digits: digits, progress: progress.fraction, size: .compact)

            Text(PillieLocalization.string("today.streak.title", locale: locale))
                .font(.pillie(16, weight: .bold))
                .foregroundStyle(PillieTheme.textPrimary)
                .paperLineHeight(20, fontSize: 16)
                .lineLimit(2)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.vertical, 12)
        .padding(.horizontal, 22)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
        .shadow(color: PillieTheme.cardShadow, radius: PillieTheme.cardShadowRadius, y: PillieTheme.cardShadowY)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.string("today.streak.title", locale: locale))
        .accessibilityValue("\(progress.isDone ? streak.after : streak.before)")
    }

    private var heroCounter: some View {
        VStack(spacing: 14) {
            flame(side: 48)

            StreakOdometer(digits: digits, progress: 1, size: .hero)

            Text(PillieLocalization.string("today.streak.title", locale: locale))
                .font(.pillie(14, weight: .bold))
                .textCase(.uppercase)
                .pillieTracking(1.68)
                .foregroundStyle(PillieTheme.textPrimary)
        }
        .padding(.top, 28)
        .padding(.bottom, 26)
        .frame(width: 320)
        .background(Color.white, in: RoundedRectangle(cornerRadius: 40))
        .shadow(color: Color(hex: "78283C").opacity(0.28), radius: 20, y: 20)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(PillieLocalization.string("today.streak.title", locale: locale))
        .accessibilityValue("\(streak.after)")
        .accessibilityIdentifier("shakeStreakHero")
    }

    private func loggedNote(at date: Date) -> some View {
        Text(ShakeLoggedNote(action: action, regimen: store.pack.regimen).text(
            loggedAt: date.formatted(.dateTime.hour().minute().locale(locale)),
            locale: locale
        ))
        .font(.pillie(15, weight: .semibold))
        .foregroundStyle(.white)
        .padding(.horizontal, 18)
        .frame(height: 40)
        .background(Color.white.opacity(0.22), in: Capsule())
        .accessibilityIdentifier("shakeLoggedNote")
    }

    private func flame(side: CGFloat) -> some View {
        Image("StreakFlame")
            .resizable()
            .frame(width: side, height: side)
            .accessibilityHidden(true)
    }

    private var actions: some View {
        VStack(spacing: 8) {
            Button {
                if isRevealed {
                    confirm()
                } else {
                    shakeManager.fillToComplete()
                }
            } label: {
                HStack(spacing: 10) {
                    PillieIcon(isRevealed ? .checkCircle : .tapHand, tone: .white, size: 22)
                    Text(PillieLocalization.string(
                        isRevealed ? "global.action.done" : "today.action.tap_instead",
                        locale: locale
                    ))
                }
            }
            .buttonStyle(ShakeTapButtonStyle())
            .accessibilityIdentifier("shakeTapToConfirmFallback")
            .modifier(entrance(2))

            Button {
                leave(.cancelled)
            } label: {
                Text(PillieLocalization.string("global.action.cancel", locale: locale))
                    .font(.pillie(16, weight: .medium))
                    .foregroundStyle(PillieTheme.textPrimary.opacity(0.6))
                    .paperLineHeight(20, fontSize: 16)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 24)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityIdentifier("shakeCancel")
            .opacity(progress.isDone ? 0 : 1)
            .disabled(progress.isDone)
            .modifier(entrance(3))
        }
    }
}

/// The halftone, and a plate that does not travel: they fade in and grow from 0.7 around the plate.
private struct StageEntrance: ViewModifier {
    let shown: Bool
    let risen: Bool

    func body(content: Content) -> some View {
        content
            .opacity(shown ? 1 : 0)
            .scaleEffect(risen ? 1 : ShakeMotion.halftoneFrom)
            .animation(shown ? ShakeMotion.halftoneIn : ShakeMotion.contentOut, value: shown)
            .animation(ShakeMotion.halftoneIn, value: risen)
    }
}

/// The board's dark button: 64 tall, corner 24, with its own soft shadow.
private struct ShakeTapButtonStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.pillie(18, weight: .semibold))
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(.white)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .frame(height: PillieTheme.ctaHeight)
            .background {
                RoundedRectangle(cornerRadius: PillieTheme.buttonRadius, style: .continuous)
                    .fill(PillieTheme.dark)
                    .shadow(color: PillieTheme.dark.opacity(0.22), radius: 9, y: 10)
            }
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.97 : 1)
            .animation(PillieMotion.animation(for: .quick, accessibilityReduceMotion: reduceMotion), value: configuration.isPressed)
    }
}
