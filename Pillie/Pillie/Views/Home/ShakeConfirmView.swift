//
//  ShakeConfirmView.swift
//  Pillie
//

import SwiftUI

struct ShakeConfirmView: View {
    let action: DoseScheduleAction
    let streak: ShakeStreak
    /// What this pill does for the garden, under the week. Nil leaves the screen as it was before the garden.
    let garden: GardenPillRow?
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
    /// The garden's row was tapped: the Garden tab opens once the screen has gone.
    @State private var opensGarden = false
    @State private var isRevealed = false
    @State private var from: ShakeOrigin?
    /// The circle's place on the settled screen, in global points. The plate rests at its centre.
    @State private var circleRest: CGRect?
    /// One per shake that lands: the circle wobbles and the plate wiggles.
    @State private var wobbles = 0
    @State private var motion = Motion()
    @State private var haptics = ShakeHaptics()
    private let performanceTier = PerformanceTier.current

    /// Where each part of the transition stands. Every flag animates on its own curve (`ShakeMotion`).
    private struct Motion: Equatable {
        var hasOpened = false
        /// The coral is the circle and the plate is in its place.
        var grown = false
        /// The coral covers the card's own content.
        var veiled = false
        /// The cream page covers Home around the coral.
        var paged = false
        /// The foil blister on its white plate shows, not the small pill.
        var plated = false
        var contentShown = false
        var contentRisen = false
        var leave: ShakeLeave?
        /// Reduce Motion's whole-screen fade.
        var faded = false
    }

    /// Board "A3 · The circle", on the 390 x 844 phone: the circle is 334 across.
    private static let stageSize = CGSize(width: 390, height: 334)
    private static let circleDiameter: CGFloat = 334
    private static let halftoneSize = CGSize(width: 374, height: 372)
    private static let plateDiameter: CGFloat = 236
    /// The clips were drawn for the old 270 plinth. This puts the blister 203 across on the 236 plate, as on the board.
    private static let clipScale: CGFloat = 0.857
    private static let shakesWithoutAClip = 3
    /// Board section 2: the garden's row sits 12 under the week, and Done 12 under the row.
    private static let gardenRowGap: CGFloat = 12
    /// Today's room under the week: 30, then Done, 10, and Cancel.
    private static let buttonsTop: CGFloat = 30
    /// Time for Home to lay its card out in the taken layout under the cover.
    private static let landingLayoutWait: Duration = .milliseconds(50)

    init(
        action: DoseScheduleAction,
        streak: ShakeStreak,
        garden: GardenPillRow?,
        origin: @escaping () -> ShakeOrigin?,
        onConfirm: @escaping () -> Void,
        onLeave: @escaping (ShakeLeave) -> Void,
        onDismiss: @escaping () -> Void
    ) {
        self.action = action
        self.streak = streak
        self.garden = garden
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

    private var shownProgress: ShakeProgress { progress.shown(revealed: isRevealed) }

    private var clip: ShakeClip? { ShakeClip(action: action) }

    private var stageAnimation: Animation {
        PillieMotion.animation(for: .rewardSpring, accessibilityReduceMotion: accessibilityReduceMotion)
    }

    /// Reduce Motion, a constrained device, or no card to grow from: the screen cross-fades.
    private var isCalm: Bool {
        accessibilityReduceMotion || performanceTier == .constrained || from == nil
    }

    /// Today's pill travels only when Home showed one.
    private var travelFrom: CGRect? { isCalm ? nil : from?.pill }

    /// The plate's place at rest: the circle's centre, at the stage's scale.
    private var plateRest: CGRect? {
        circleRest.map { circle in
            let side = circle.width * Self.plateDiameter / Self.circleDiameter
            return CGRect(x: circle.midX - side / 2, y: circle.midY - side / 2, width: side, height: side)
        }
    }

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

    /// Coral on the screen. On the way it is the card's colour (amber on a late day), and
    /// after a check-in the circle is coral again as it lands.
    private var surfaceColor: Color {
        switch motion.leave {
        case .cancelled: from?.fill ?? PillieTheme.coral
        case .checkedIn: PillieTheme.coral
        case nil: motion.grown ? PillieTheme.coral : from?.fill ?? PillieTheme.coral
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
            }
            .frame(width: screen.width, height: screen.height)
            .ignoresSafeArea()
            .opacity(isCalm && !motion.faded ? 0 : 1)
        }
        .presentationBackground(.clear)
        .animation(stageAnimation, value: progress)
        .animation(stageAnimation, value: isRevealed)
        .onChange(of: circleRest != nil, initial: true) { _, measured in
            if measured { open() }
        }
        .onDisappear {
            shakeManager.stopDetecting()
            haptics.stop()
        }
        .onChange(of: shakeManager.shakeCount) { oldValue, newValue in
            guard newValue > oldValue else { return }
            if shakeManager.isComplete {
                shakeManager.stopDetecting()
            }
            if !isCalm { wobbles += 1 }
        }
        .task(id: motion.hasOpened) {
            guard motion.hasOpened else { return }
            // After the opening frame, and before the first shake can land.
            let total = shakeManager.requiredShakes
            haptics.prepare(shakes: total)
            shakeManager.onShake = { [haptics] count in
                haptics.shakeLanded(ShakeProgress(shakes: count, total: total))
            }
            try? await Task.sleep(for: isCalm ? ShakeMotion.calmDetectionAfterOpen : ShakeMotion.detectionAfterOpen)
            // Starting resets the count, so a tap that beat the plate keeps its shakes.
            guard !Task.isCancelled, motion.leave == nil, shakeManager.shakeCount == 0 else { return }
            shakeManager.startDetecting()
        }
        .task(id: isRevealed) {
            guard isRevealed else { return }
            do {
                try await Task.sleep(for: ShakeMotion.endingHold)
            } catch {
                return
            }
            confirm()
        }
        // The check-in is written when the ending hold is over. Leaving the app once the
        // shakes are done must not lose it, so leaving ends the last clip and the hold.
        // The notification, not `scenePhase`: a full screen cover's scene phase did not
        // change when the app left (seen on the simulator).
        .onReceive(NotificationCenter.default.publisher(for: UIApplication.willResignActiveNotification)) { _ in
            if progress.isDone || isRevealed { confirm() }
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

    /// The cream page with the coral circle open in it, and the halftone inside the coral.
    /// Page and coral wobble together, so the page never opens a gap onto Home.
    @ViewBuilder
    private func surface(screen: CGRect) -> some View {
        if let circle = circleRest {
            let card = isCalm ? nil : from?.card
            ZStack(alignment: .topLeading) {
                ShakeSurfaceShape.resting(on: card, grown: motion.grown, circle: circle, isPage: true)
                    .fill(PillieTheme.bg, style: FillStyle(eoFill: true))
                    .opacity(motion.paged ? 1 : 0)

                ZStack(alignment: .topLeading) {
                    Rectangle().fill(surfaceColor)
                    halftone(in: circle)
                }
                .clipShape(ShakeSurfaceShape.resting(on: card, grown: motion.grown, circle: circle))
                .opacity(motion.veiled ? 1 : 0)
            }
            .frame(width: screen.width, height: screen.height)
            .modifier(ShakeJelly(
                trigger: wobbles,
                anchor: UnitPoint(x: circle.midX / screen.width, y: circle.midY / screen.height)
            ))
        }
    }

    private func halftone(in circle: CGRect) -> some View {
        let scale = circle.width / Self.circleDiameter
        return Image("ShakeHalftone\(shownProgress.halftoneIndex)")
            .resizable()
            .frame(width: Self.halftoneSize.width * scale, height: Self.halftoneSize.height * scale)
            .transaction { $0.animation = nil }
            .modifier(StageEntrance(shown: motion.contentShown, risen: motion.contentRisen))
            .position(x: circle.midX, y: circle.midY)
            .accessibilityHidden(true)
    }

    // MARK: - Opening and leaving

    private func open() {
        guard !motion.hasOpened else { return }
        motion.hasOpened = true
        if isCalm {
            motion.grown = true
            motion.veiled = true
            motion.paged = true
            motion.plated = true
            motion.contentShown = true
            motion.contentRisen = true
            withAnimation(ShakeMotion.calmFade) { motion.faded = true }
            return
        }
        #if DEBUG || PILLIE_FRAME_PROBE
        TabSwitchFrameProbe.shared.beginTransition(label: "shake-open", duration: 0.7)
        #endif
        withAnimation(PillieMotion.animation(for: .surfaceOpen)) { motion.grown = true }
        withAnimation(ShakeMotion.veilIn) { motion.veiled = true }
        withAnimation(ShakeMotion.pageIn) { motion.paged = true }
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
                dismissed()
            }
            return
        }
        #if DEBUG || PILLIE_FRAME_PROBE
        TabSwitchFrameProbe.shared.beginTransition(
            label: leave == .checkedIn ? "shake-done" : "shake-cancel",
            duration: leave == .checkedIn ? 0.9 : 0.6
        )
        #endif
        motion.contentShown = false
        motion.plated = false
        withAnimation(PillieMotion.animation(for: .surfaceClose)) {
            motion.grown = false
            motion.leave = leave
        }
        withAnimation(ShakeMotion.veilOut) {
            motion.veiled = false
            motion.paged = false
        } completion: {
            dismissed()
        }
    }

    private func dismissed() {
        onDismiss()
        if opensGarden {
            NotificationCenter.default.post(name: .pillieOpenTab, object: PillieTab.garden, userInfo: [GardenEvent.OpenSource.userInfoKey: GardenEvent.OpenSource.seedRow])
        }
    }

    private func reveal() {
        guard !isRevealed else { return }
        isRevealed = true
        haptics.revealed()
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

    private func openGarden() {
        opensGarden = true
        confirm()
    }

    // MARK: - Screen

    /// Board "A3 · The circle": the corner buttons, the heading, the circle, the dots that
    /// become the week, the two buttons.
    private var screenContent: some View {
        VStack(spacing: 0) {
            topBar
                .padding(.top, 4)
                .padding(.horizontal, 20)
                .modifier(entrance(0))

            header
                .padding(.top, 14)
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .modifier(entrance(0))

            Spacer(minLength: 16)

            stageArea
                .layoutPriority(1)

            progressSlot
                .padding(.top, 14)
                .modifier(entrance(1))

            actions
                .padding(.horizontal, 20)

            Spacer(minLength: 12)
        }
    }

    private func entrance(_ order: Int) -> ShakeEntrance {
        ShakeEntrance(shown: motion.contentShown, risen: motion.contentRisen, delay: ShakeMotion.contentDelays[order])
    }

    private var topBar: some View {
        HStack {
            Button {
                leave(.cancelled)
            } label: {
                PillieIcon(.x, tone: .ink, size: 16)
                    .frame(width: 40, height: 40)
                    .background(Circle().fill(PillieTheme.cardWhite))
                    .overlay(Circle().strokeBorder(PillieTheme.listLine, lineWidth: 1))
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(PillieLocalization.string("global.action.cancel", locale: locale))
            .accessibilityIdentifier("shakeClose")
            .opacity(progress.isDone ? 0 : 1)
            .disabled(progress.isDone)

            Spacer(minLength: 12)

            if !streak.isEmpty {
                ShakeStreakChip(count: isRevealed ? streak.after : streak.before, isLit: isRevealed, bumps: !isCalm)
            }
        }
        .frame(height: 40)
    }

    private var header: some View {
        VStack(spacing: 4) {
            Text(eyebrow)
                .font(.pillie(15, weight: .medium))
                .foregroundStyle(PillieTheme.textMuted)
                .paperLineHeight(20, fontSize: 15)

            Text(shownProgress.headline(streak: streak).text(locale: locale))
                .font(.pillie(31, weight: .bold))
                .pillieTracking(-0.62)
                .foregroundStyle(PillieTheme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
                .paperLineHeight(38, fontSize: 31)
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
            // The circle's place at rest. It sits beside the plate, outside its travel, so the
            // measure never follows the movement it drives.
            Color.clear
                .frame(width: Self.circleDiameter, height: Self.circleDiameter)
                .onGeometryChange(for: CGRect.self) {
                    $0.frame(in: .global)
                } action: { rest in
                    circleRest = rest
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

            plinth

            if travelFrom != nil, isRevealed {
                // The popped blister that lands back on today's slot, without the pill that came out.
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
        .modifier(ShakeWiggle(trigger: wobbles))
        if travelFrom != nil {
            stage
                .opacity(isRevealed && motion.leave == .checkedIn ? 0 : 1)
                .animation(.linear(duration: 0.08), value: motion.leave)
                .opacity(motion.plated ? 1 : 0)
                .animation(motion.plated ? ShakeMotion.plateIn : ShakeMotion.plateOut, value: motion.plated)
                .modifier(travel)
        } else {
            stage.modifier(StageEntrance(shown: motion.contentShown, risen: motion.contentRisen))
        }
    }

    /// The shake dots, and in their place after the last shake, the week.
    private var progressSlot: some View {
        ZStack(alignment: .top) {
            HStack(spacing: 7) {
                ForEach(0..<progress.total, id: \.self) { index in
                    Circle()
                        .fill(index < progress.shakes ? PillieTheme.textPrimary : PillieTheme.textPrimary.opacity(0.15))
                        .frame(width: 12, height: 12)
                }
            }
            .padding(.top, (ShakeWeekRow.markSide - 12) / 2)
            .opacity(isRevealed ? 0 : 1)
            .animation(.linear(duration: 0.2), value: isRevealed)
            .accessibilityHidden(true)

            if isRevealed {
                ShakeWeekRow(
                    week: streak.week,
                    label: streak.week.heading.text(locale: locale),
                    popsIn: !isCalm
                )
                .transition(.identity)
            }
        }
        .frame(height: ShakeWeekRow.height, alignment: .top)
    }

    /// With a garden row the block keeps its final height from the start, so the circle never
    /// moves: at the reveal Done slides down under the row, into the room Cancel leaves.
    private var actions: some View {
        ZStack(alignment: .top) {
            if let garden, isRevealed {
                ShakeGardenRow(row: garden, popsIn: !isCalm, onTap: openGarden)
                    .padding(.top, Self.gardenRowGap)
                    .opacity(motion.contentShown ? 1 : 0)
                    .animation(ShakeMotion.contentOut, value: motion.contentShown)
                    .transition(.identity)
            }

            buttons
                .padding(.top, garden != nil && isRevealed ? Self.gardenRowGap * 2 + ShakeGardenRow.height : Self.buttonsTop)
                // Calm motion never travels: Done fades out where it was and in under the row.
                .id(isCalm && garden != nil && isRevealed)
                .transition(.opacity)
        }
        .frame(height: garden == nil ? nil : Self.gardenRowGap * 2 + ShakeGardenRow.height + PillieTheme.ctaHeight, alignment: .top)
    }

    private var buttons: some View {
        VStack(spacing: 10) {
            Button {
                if isRevealed {
                    confirm()
                } else {
                    shakeManager.fillToComplete()
                }
            } label: {
                Text(PillieLocalization.string(
                    isRevealed ? "global.action.done" : "today.action.tap_instead",
                    locale: locale
                ))
                .contentTransition(.opacity)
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

/// The last seven days, today on the right (board "A3 · Week fills in · the states").
/// Marks pop in from the left on the Reward spring, today last. Calm motion fades them in.
private struct ShakeWeekRow: View {
    static let markSide: CGFloat = 38
    static let gap: CGFloat = 9
    static let labelGap: CGFloat = 6
    static let labelHeight: CGFloat = 14
    static let height = markSide + labelGap + labelHeight
    /// The band reaches this far past the marks it holds.
    private static let bandInset: CGFloat = 4

    let week: ShakeWeek
    /// What VoiceOver reads for the whole row: the heading.
    let label: String
    let popsIn: Bool

    @Environment(\.locale) private var locale
    @State private var isShown = false

    var body: some View {
        VStack(spacing: Self.labelGap) {
            HStack(spacing: Self.gap) {
                ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                    mark(day)
                        .frame(width: Self.markSide, height: Self.markSide)
                        .scaleEffect(isShown || !popsIn ? 1 : 0)
                        .opacity(isShown || popsIn ? 1 : 0)
                        .animation(appear(at: index), value: isShown)
                }
            }
            .background(alignment: .leading) { band }
            HStack(spacing: Self.gap) {
                ForEach(Array(week.days.enumerated()), id: \.offset) { index, day in
                    weekday(day, isToday: index == week.days.count - 1)
                        .opacity(isShown ? 1 : 0)
                        .animation(appear(at: index), value: isShown)
                }
            }
        }
        .onAppear { isShown = true }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityIdentifier("shakeWeekRow")
    }

    private func appear(at index: Int) -> Animation {
        guard popsIn else { return ShakeMotion.calmFade }
        return PillieMotion.animation(for: .rewardSpring).delay(ShakeMotion.weekMarkDelay(at: index, of: week.days.count))
    }

    @ViewBuilder
    private var band: some View {
        if let first = week.days.firstIndex(where: \.inStreak) {
            let count = CGFloat(week.days.count - first)
            Capsule()
                .fill(PillieTheme.sage)
                .frame(
                    width: count * Self.markSide + (count - 1) * Self.gap + Self.bandInset * 2,
                    height: Self.markSide + Self.bandInset * 2
                )
                .offset(x: CGFloat(first) * (Self.markSide + Self.gap) - Self.bandInset)
                .opacity(isShown ? 1 : 0)
                .animation(
                    popsIn
                        ? PillieMotion.animation(for: .quick).delay(ShakeMotion.weekMarkDelay(at: first, of: week.days.count))
                        : ShakeMotion.calmFade,
                    value: isShown
                )
        }
    }

    @ViewBuilder
    private func mark(_ day: ShakeWeek.Day) -> some View {
        let checkGreen = PillieTheme.IconTone.sage.line
        switch day.mark {
        case .today:
            disc(PillieTheme.dark, check: .white)
        case .taken:
            day.inStreak ? disc(PillieTheme.cardWhite, check: checkGreen) : disc(PillieTheme.sage, check: checkGreen.opacity(0.45))
        case .takenLate:
            day.inStreak ? disc(PillieTheme.cardWhite, check: PillieTheme.amber) : disc(PillieTheme.sage, check: PillieTheme.amber.opacity(0.45))
        case .rest:
            Capsule()
                .fill(day.inStreak ? PillieTheme.verifiedGreen : PillieTheme.hairlineStrong)
                .frame(width: 14, height: 3.5)
        case .missed:
            Circle()
                .strokeBorder(PillieTheme.hairlineStrong, style: StrokeStyle(lineWidth: 1.5, dash: [3.5, 3]))
        case .noRecord:
            Circle()
                .fill(PillieTheme.hairlineStrong)
                .frame(width: 6, height: 6)
        }
    }

    private func disc(_ fill: Color, check: Color) -> some View {
        Circle()
            .fill(fill)
            .overlay {
                PillieIcon(.check, tone: .foreground, size: 18)
                    .foregroundStyle(check)
            }
    }

    private func weekday(_ day: ShakeWeek.Day, isToday: Bool) -> some View {
        Text(day.date.formatted(.dateTime.weekday(.narrow).locale(locale)))
            .font(.pillie(11, weight: isToday ? .extraBold : .bold))
            .foregroundStyle(isToday ? PillieTheme.textPrimary : PillieTheme.textFaint)
            .frame(width: Self.markSide, height: Self.labelHeight)
    }
}

/// The streak in the corner. It turns ink with the new number at the reveal, and bumps.
private struct ShakeStreakChip: View {
    let count: Int
    let isLit: Bool
    let bumps: Bool

    @Environment(\.locale) private var locale

    var body: some View {
        HStack(spacing: 7) {
            PillieIcon(.flame, tone: isLit ? .coralLine : .coral, size: 18)
            Text(count, format: .number.locale(locale))
                .font(.pillie(17, weight: .extraBold))
                .foregroundStyle(isLit ? Color.white : PillieTheme.textPrimary)
                .contentTransition(.numericText(value: Double(count)))
        }
        .padding(.leading, 12)
        .padding(.trailing, 15)
        .frame(height: 40)
        .background(Capsule().fill(isLit ? PillieTheme.dark : PillieTheme.cardWhite))
        .overlay(Capsule().strokeBorder(isLit ? Color.clear : PillieTheme.listLine, lineWidth: 1))
        .keyframeAnimator(initialValue: CGFloat(1), trigger: isLit) { content, scale in
            content.scaleEffect(scale)
        } keyframes: { _ in
            let profile = PillieMotion.profile(for: .rewardSpring)
            let reward = Spring(response: profile.response ?? 0.35, dampingRatio: profile.dampingFraction ?? 0.6)
            KeyframeTrack {
                SpringKeyframe(bumps && isLit ? 1.28 : 1, duration: 0.18, spring: reward)
                SpringKeyframe(1, duration: 0.27, spring: reward)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(verbatim: "\(PillieLocalization.string("today.streak.title", locale: locale)), \(count.formatted(.number.locale(locale)))"))
    }
}

/// The circle squashing like jelly on a shake: 400 ms, each step easing out.
private struct ShakeJelly: ViewModifier {
    let trigger: Int
    let anchor: UnitPoint

    private struct Squash {
        var x: CGFloat = 1
        var y: CGFloat = 1
        var angle: Double = 0
    }

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: Squash(), trigger: trigger) { view, squash in
            view
                .scaleEffect(x: squash.x, y: squash.y, anchor: anchor)
                .rotationEffect(.degrees(squash.angle), anchor: anchor)
        } keyframes: { _ in
            KeyframeTrack(\.x) {
                LinearKeyframe(1.05, duration: 0.1, timingCurve: .easeOut)
                LinearKeyframe(0.96, duration: 0.12, timingCurve: .easeOut)
                LinearKeyframe(1, duration: 0.18, timingCurve: .easeOut)
            }
            KeyframeTrack(\.y) {
                LinearKeyframe(0.95, duration: 0.1, timingCurve: .easeOut)
                LinearKeyframe(1.04, duration: 0.12, timingCurve: .easeOut)
                LinearKeyframe(1, duration: 0.18, timingCurve: .easeOut)
            }
            KeyframeTrack(\.angle) {
                LinearKeyframe(-2, duration: 0.1, timingCurve: .easeOut)
                LinearKeyframe(2, duration: 0.12, timingCurve: .easeOut)
                LinearKeyframe(0, duration: 0.18, timingCurve: .easeOut)
            }
        }
    }
}

/// The plate wiggling on a shake: 340 ms, each step easing out.
private struct ShakeWiggle: ViewModifier {
    let trigger: Int

    private struct Wiggle {
        var x: CGFloat = 0
        var y: CGFloat = 0
        var angle: Double = 0
    }

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: Wiggle(), trigger: trigger) { view, wiggle in
            view
                .rotationEffect(.degrees(wiggle.angle))
                .offset(x: wiggle.x, y: wiggle.y)
        } keyframes: { _ in
            KeyframeTrack(\.x) {
                LinearKeyframe(-9, duration: 0.068, timingCurve: .easeOut)
                LinearKeyframe(8, duration: 0.085, timingCurve: .easeOut)
                LinearKeyframe(-4, duration: 0.085, timingCurve: .easeOut)
                LinearKeyframe(0, duration: 0.102, timingCurve: .easeOut)
            }
            KeyframeTrack(\.y) {
                LinearKeyframe(2, duration: 0.068, timingCurve: .easeOut)
                LinearKeyframe(-2, duration: 0.085, timingCurve: .easeOut)
                LinearKeyframe(1, duration: 0.085, timingCurve: .easeOut)
                LinearKeyframe(0, duration: 0.102, timingCurve: .easeOut)
            }
            KeyframeTrack(\.angle) {
                LinearKeyframe(-7, duration: 0.068, timingCurve: .easeOut)
                LinearKeyframe(6, duration: 0.085, timingCurve: .easeOut)
                LinearKeyframe(-3, duration: 0.085, timingCurve: .easeOut)
                LinearKeyframe(0, duration: 0.102, timingCurve: .easeOut)
            }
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
