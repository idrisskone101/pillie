// xcode: set sdk=iOS

//
//  HomeView.swift
//  Pillie
//

import SwiftUI
import StoreKit

struct HomeView: View {
    @Environment(PillStore.self) var store
    @Environment(\.locale) private var locale
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize
    @Environment(\.requestReview) private var requestReview
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.tabCapsule) private var tabCapsule
    @State private var appeared = false
    @State private var hasAnimatedIn = false
    @State private var showRefillConfirmation = false
    @State private var showShakeConfirm = false
    /// The log the shake cover confirms, kept while it closes: a late log clears `openCatchUp` at once.
    @State private var shakeLog: PillStore.TodayLog?
    /// The shake screen's life: what the card under the cover shows, and its way back (ENG-266).
    @State private var shake = ShakeStage.idle
    /// The slot as it was when the shake screen opened. It waits until the way back has settled.
    @State private var stripAtShake: HomeStrip?
    @State private var cardSpot = ScreenSpot()
    @State private var pillSpot = ScreenSpot()
    @State private var shakeStreakChange = StreakChange.none
    @State private var showBlockingSetup = false
    @State private var blockingEditorSurface: AnalyticsBlockerSetupSurface = .homeBlockingCard
    @State private var showBlockingPaywall = false
    @State private var blockingPaywallSurface: AnalyticsPaywallSurface = .homeBlockingCard
    @State private var showTrialStatusSheet = false
    @State private var showTrialKeepPlusPaywall = false
    @State private var showPlusSetup = false
    @State private var trialEndPaywallPresentation = TrialEndPaywallPresentationState()
    #if DEBUG
    @State private var showDeveloperMenu = false
    /// A QA deep link landed while the Trial-End Paywall was up: present the
    /// new scenario's wall once the old cover finishes dismissing.
    @State private var debugRepresentsTrialEndPaywall = false
    #endif

    /// The presented Trial-End Paywall snapshot as an item binding: the cover and
    /// its content are one atomic unit, so the paywall can never present blank.
    private var trialEndPaywallItem: Binding<TrialEndPaywallContent?> {
        Binding(
            get: { trialEndPaywallPresentation.presentedContent },
            set: { newValue in
                if let newValue {
                    trialEndPaywallPresentation.present(newValue)
                } else {
                    trialEndPaywallPresentation.dismiss()
                }
            }
        )
    }
    @State private var reviewPromptShownLogged = false
    /// The card colour last drawn, so its next change can pick its motion.
    @State private var shownTone: HomeCardTone?
    /// The screen's bottom edge in global points, read once per layout for the Take button's ride.
    @State private var screenBottom: CGFloat?
    @AppStorage(BlockingCardDismissal.dismissedKey) private var blockingCardDismissed = false
    /// Seconds since the reference date; 0 while there is no dated dismissal.
    @AppStorage(BlockingCardDismissal.dismissedAtKey) private var blockingCardDismissedAt = 0.0
    @AppStorage(BlockingCardDismissal.returnedKey) private var blockingCardReturned = false
    @AppStorage(PlusSetupProgress.finishedStorageKey) private var plusSetupFinished = false
    @Bindable private var blockingManager = AppBlockingManager.shared
    private let homeFeedback = HomeActionInteractionFeedback()

    private var unifiedStateTransition: Animation {
        PillieMotion.animation(
            for: .standard,
            accessibilityReduceMotion: accessibilityReduceMotion
        )
    }

    /// The card's colour change, chosen from the colour it is leaving (ENG-251).
    /// A change while the app is away is simply there when it opens.
    private func toneChange(to tone: HomeCardTone) -> Animation? {
        // Under the shake screen the card changes unseen; its way back has its own motion.
        guard scenePhase == .active, !shake.isActive else { return nil }
        return PillieMotion.animation(
            for: HomeCardTone.change(from: shownTone ?? tone, to: tone),
            accessibilityReduceMotion: accessibilityReduceMotion
        )
    }

    /// A strip arriving or leaving. A change while the app is away is simply there when it opens.
    private var slotChange: Animation? {
        scenePhase == .active ? unifiedStateTransition : nil
    }

    private var ctaStateTransition: AnyTransition {
        if accessibilityReduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .scale(scale: 0.97).combined(with: .opacity),
            removal: .opacity
        )
    }

    /// Whether the home state is Reminder-Only Onboarding Completion (and which
    /// variant), derived live from entitlement + Screen Time + saved blocker config.
    /// Resolves to `.active` once Protection Plan Activation is reached, which hides
    /// the enable-blocking-later card.
    private var blockingPresentation: BlockingStatusPresentation {
        let blocking = AppBlockingManager.shared
        let outcome = ProtectionPlanCompletion.outcome(
            for: ProtectionPlanCompletion.State(
                isEntitled: SubscriptionManager.shared.hasPlusAccess,
                screenTimeAuthorized: blocking.authorizationStatus == .approved,
                // A non-empty saved selection — independent of the blocking pause toggle.
                blockerConfigSaved: blocking.hasAppsSelected
            )
        )
        return BlockingStatusPresentation.make(
            outcome: outcome,
            isEntitled: SubscriptionManager.shared.hasPlusAccess
        )
    }

    private func handleBlockingCardAction() {
        if SubscriptionManager.shared.hasPlusAccess {
            blockingEditorSurface = .homeBlockingCard
            showBlockingSetup = true
        } else {
            // Free: go straight to the paywall (it reports paywallViewed itself).
            blockingPaywallSurface = .homeBlockingCard
            showBlockingPaywall = true
        }
    }

    private var blockingCardDismissal: BlockingCardDismissal {
        get {
            BlockingCardDismissal(
                isDismissed: blockingCardDismissed,
                dismissedAt: blockingCardDismissedAt > 0
                    ? Date(timeIntervalSinceReferenceDate: blockingCardDismissedAt)
                    : nil,
                hasReturned: blockingCardReturned
            )
        }
        nonmutating set {
            blockingCardDismissed = newValue.isDismissed
            blockingCardDismissedAt = newValue.dismissedAt?.timeIntervalSinceReferenceDate ?? 0
            blockingCardReturned = newValue.hasReturned
        }
    }

    private func dismissBlockingCard() {
        var dismissal = blockingCardDismissal
        dismissal.dismiss(at: PillieClock.now)
        withAnimation(unifiedStateTransition) { blockingCardDismissal = dismissal }
    }

    /// Brings a dismissed setup card back once after a late or missed
    /// check-in. The locked card that sells Plus keeps its X for good.
    private func refreshBlockingCardDismissal() {
        guard blockingPresentation == .incompleteEntitled else { return }
        var dismissal = blockingCardDismissal
        dismissal.refresh(now: PillieClock.now, slips: store.recentCheckInSlips())
        guard dismissal != blockingCardDismissal else { return }
        withAnimation(unifiedStateTransition) { blockingCardDismissal = dismissal }
    }

    /// Copy for the enable-blocking-later card, or `nil` when blocking is active or the
    /// card was dismissed — in which case it does not occupy this Home pass.
    private var blockingCardContent: BlockingStatusCardContent? {
        guard !blockingCardDismissed else { return nil }
        return BlockingStatusCardContent.make(
            for: blockingPresentation,
            heldForPlusSetup: PlusSetupProgress.holdsBlockingCard(
                trialDay: trialPresentation?.currentDay,
                finished: plusSetupFinished
            ),
            locale: locale
        )
    }

    /// Copy + gating for the Protection Off State card (#167): Plus Access ended
    /// for a user with saved blocker config, so blocking stopped but the setup is
    /// preserved inert. Persistent — no dismissal state — until access returns.
    /// Its CTA reopens the Trial-End Paywall (#169); the Settings paywall remains
    /// the fallback for lapsed payers who never held a Reverse Trial.
    private var protectionOffContent: ProtectionOffCardContent? {
        ProtectionOffCardContent.make(
            hasPlusAccess: SubscriptionManager.shared.hasPlusAccess,
            blockerConfigSaved: AppBlockingManager.shared.hasAppsSelected,
            locale: locale
        )
    }

    /// The Trial-End Paywall's copy + cohort (#169), or `nil` when it must not
    /// exist: entitled, trial still active, or never granted. Derived live so
    /// the sheet can never outlive a purchase or show mid-trial.
    private var trialEndPaywallContent: TrialEndPaywallContent? {
        TrialEndPaywallContent.make(
            state: SubscriptionManager.shared.plusAccessState,
            blockerConfigSaved: AppBlockingManager.shared.hasAppsSelected,
            stats: trialEndOwnStats,
            calendar: Calendar.current,
            now: trialEndEvaluationDate,
            locale: locale,
            hardPaywallEnabled: SubscriptionManager.shared.hardPaywallEnabled,
            termsCohort: SubscriptionManager.shared.trialTermsCohort
        )
    }

    private var trialEndEvaluationDate: Date {
        #if DEBUG
        SubscriptionManager.shared.debugTrialEndEvaluationDate ?? Date()
        #else
        Date()
        #endif
    }

    /// The user's own trial record for the loss-framed sheet. Raw optionals:
    /// a stat that cannot be read stays `nil` and drops its row (ADR 0002 —
    /// never a zero shown as a brag). The intercept counter is the lifetime
    /// total, which only ever accrues under Plus Access (#161).
    private var trialEndOwnStats: TrialEndOwnStats {
        guard let clock = SubscriptionManager.shared.plusAccessState.trialClock else { return .none }
        let calendar = Calendar.current
        let expiry = clock.expiryMoment(calendar: calendar)
        let lastProtectedDay = calendar.date(byAdding: .day, value: -1, to: expiry) ?? expiry
        let record = store.doseRecord(from: clock.grantDate, to: lastProtectedDay)
        return TrialEndOwnStats(
            blocksIntercepted: BlockerInterventionSharedState().counter.lifetimeTotal,
            dosesTaken: record.due > 0 ? record.taken : nil,
            dosesDue: record.due > 0 ? record.due : nil,
            currentStreak: store.currentStreak
        )
    }

    /// Auto-present the Trial-End Paywall exactly once, on the first Home pass
    /// at-or-after expiry (#169). The decision defers until RevenueCat resolves
    /// entitlement; the persisted flag makes it once-only — afterwards the
    /// Protection Off card is the way back.
    private func autoPresentTrialEndPaywallIfNeeded() {
        let manager = SubscriptionManager.shared
        guard TrialEndPaywallAutoPresentation.shouldPresent(
            state: manager.plusAccessState,
            terms: trialEndPaywallContent?.terms ?? .legacy,
            termsCohort: trialEndPaywallContent?.termsCohort ?? .preCutover,
            entitlementResolved: manager.hasResolvedEntitlement,
            configurationResolved: manager.hasResolvedHardPaywallConfiguration,
            alreadyShown: UserDefaults.standard.bool(
                forKey: TrialEndPaywallAutoPresentation.shownStorageKey),
            rollbackAlreadyShown: UserDefaults.standard.bool(
                forKey: TrialEndPaywallAutoPresentation.rollbackShownStorageKey),
            calendar: Calendar.current,
            now: trialEndEvaluationDate
        ), trialEndPaywallContent != nil else { return }
        UserDefaults.standard.set(true, forKey: TrialEndPaywallAutoPresentation.shownStorageKey)
        if trialEndPaywallContent?.terms == .legacy,
           trialEndPaywallContent?.termsCohort == .postCutover {
            UserDefaults.standard.set(
                true,
                forKey: TrialEndPaywallAutoPresentation.rollbackShownStorageKey
            )
        }
        if let content = trialEndPaywallContent {
            presentTrialEndPaywall(content)
        }
    }

    /// The Trial-End Paywall presentation must not be written synchronously from
    /// a body re-evaluation trigger (`.onAppear` / `.onChange` of the `@Observable`
    /// subscription state): a mid-update write is rolled back when the update
    /// finishes, which previously left the cover presenting a nil snapshot — a
    /// blank white screen. Deferring one tick lands the write in a clean update.
    private func presentTrialEndPaywall(_ content: TrialEndPaywallContent) {
        DispatchQueue.main.async {
            trialEndPaywallPresentation.present(content)
        }
    }

    /// Whether a higher-priority Home "ask" card (Refill or Blocking) would render this
    /// pass. Feeds the Review Prompt's `higherPriorityCardShowing` input so the
    /// lowest-priority rating ask yields — at most one ask per Home visit (#132).
    private var higherPriorityCardShowing: Bool {
        protectionOffContent != nil || blockingCardContent != nil || store.isRefillDue
    }

    /// Copy + gating for the Home Review Prompt's Sentiment Gate card (#132). `nil` unless
    /// the user has reached Review Prompt Eligibility — an unbroken Streak past the
    /// method-aware threshold, never answered, not in cooldown or capped — and no
    /// higher-priority card is showing. Eligibility math lives in `ReviewPromptEligibility`
    /// and `OnboardingCheckIn` (on-device). Shown to free and Plus users alike.
    private var reviewPromptContent: ReviewPromptCardContent? {
        ReviewPromptCardContent.make(
            decision: store.homeReviewPromptDecision(higherPriorityCardShowing: higherPriorityCardShowing),
            locale: locale
        )
    }

    /// The in-trial indicator + status sheet surface (#166), or `nil` when no
    /// indicator should exist: entitled (a mid-trial purchase hides it on the
    /// next Home pass), expired, or never granted. Derived live so day counts
    /// and expiry can never drift from the Reverse Trial clock.
    private var trialPresentation: TrialStatusPresentation? {
        TrialStatusPresentation.make(
            state: SubscriptionManager.shared.plusAccessState,
            protectionActive: plusSetupProgress.isDone(.blocking),
            calendar: Calendar.current,
            now: Date(),
            locale: locale,
            hardPaywallEnabled: SubscriptionManager.shared.hardPaywallEnabled,
            termsCohort: SubscriptionManager.shared.trialTermsCohort
        )
    }

    private var plusSetupProgress: PlusSetupProgress {
        PlusSetupProgress.live(store: store)
    }

    private var firstReminderLabel: String {
        store.firstReminderHandoff?.localizedLine(locale: locale) ?? ""
    }

    /// The "Took it" chip's action while Today waits on the first reminder.
    private var logBeforeFirstReminder: (() -> Void)? {
        guard case .dueActionAwaitingFirstReminder(_, let requiresShakeConfirm) = todayActionState
        else { return nil }
        return { startTodayAction(requiresShakeConfirm: requiresShakeConfirm) }
    }

    private var todayActionState: TodayActionState {
        TodayActionState.resolve(
            TodayActionState.Input(
                isRefillDue: store.isRefillDue,
                isTodayTaken: store.isTodayTaken,
                todayDueAction: store.todayDueAction,
                isPlus: SubscriptionManager.shared.hasPlusAccess,
                reduceMotionEnabled: accessibilityReduceMotion,
                catchUp: store.openCatchUp,
                isCaughtUpToday: store.isCaughtUpToday,
                awaitsFirstReminder: store.firstReminderHandoff?.isComing == true
            )
        )
    }

    /// Home in the A2 order: header, trial chip, the slot, the card, the blocking line.
    private var screenState: HomeScreenState {
        let today = store.today
        let dueAction = store.dueAction(on: today)
        let isLate = if case .late = store.doseStanding(on: today) { true } else { false }
        let card = HomeCard(method: store.pack.method)
        let actionState = todayActionState
        let take = card == .pack ? HomeTakeAction(actionState) : nil
        return HomeScreenState(
            streak: store.currentStreak,
            strip: HomeStrip.first(
                remindersOff: store.firstReminderHandoff == .remindersOff,
                plusSetup: plusSetupProgress.showsStrip(
                    inTrial: trialPresentation != nil,
                    finished: plusSetupFinished
                ) ? plusSetupProgress : nil,
                blockingSetup: blockingCardContent,
                protectionOff: protectionOffContent,
                // A finished pill pack restarts from its card's button (ENG-256).
                refill: store.isRefillDue && card != .pack,
                reviewPrompt: reviewPromptContent
            ),
            card: card,
            tone: HomeCardTone.resolve(
                isDone: store.isTodayTaken || store.isCaughtUpToday,
                isRefillDue: store.isRefillDue,
                hasDueAction: store.todayDueAction != nil || store.openCatchUp != nil,
                isLate: isLate || (store.todayDueAction == nil && store.openCatchUp != nil),
                isBreak: dueAction?.type.isBreakType == true
            ),
            // `blockingEnabled` outlives Plus, so the line also needs access.
            showsBlockingLine: blockingManager.isEffectivelyOn && SubscriptionManager.shared.hasPlusAccess,
            take: take,
            dueTag: HomeDueTag.resolve(
                awaitsFirstReminder: { if case .dueActionAwaitingFirstReminder = actionState { true } else { false } }(),
                startedAfterReminder: store.reminderClock.reminder(on: today).map { reminder in
                    // A pack started now, from new pack day's button, starts after a passed reminder.
                    if take == .startPackAndTake { return PillieClock.now >= reminder }
                    // Past midnight the pill is due at the next reminder, so the tag says its time again.
                    guard let startedAt = store.pack.startedAt,
                          Calendar.current.isDate(startedAt, inSameDayAs: PillieClock.now) else { return false }
                    return DoseStanding.startedAfterReminder(packStartedAt: startedAt, day: today, reminder: reminder)
                } ?? false
            )
        )
    }

    /// The Take button rides 10 above the tab capsule (ENG-253). The taken card's
    /// note and Undo stay in place.
    private func takeButtonCeiling(_ state: HomeScreenState) -> CGFloat? {
        guard let screenBottom, !dynamicTypeSize.isAccessibilitySize, state.take != .undo else { return nil }
        return screenBottom - TabCapsuleLayout.bottomInset - TabCapsuleLayout.capsuleHeight - 10
    }

    var body: some View {
        let _ = store.protocolChangeVersion
        let state = screenState
        // One thing travels: a strip that became due under the shake screen waits for the card to land.
        let strip = shake.isActive ? stripAtShake : state.strip
        ZStack(alignment: .bottom) {
            ScrollView(.vertical, showsIndicators: false) {
                VStack(alignment: .leading, spacing: 0) {
                    HomeHeader(date: dateString, streak: state.streak, onAvatarTap: developerMenuAction)
                        .animation(unifiedStateTransition, value: state.streak)
                        .padding(.top, 10)
                        .modifier(FadeInUp(appeared: appeared, delay: 0))

                    if let trial = trialPresentation {
                        TrialIndicatorBadge(
                            label: trial.indicatorLabel,
                            onTap: {
                                ProductAnalyticsTelemetry.live.trialBadgeTapped()
                                showTrialStatusSheet = true
                            }
                        )
                        .padding(.top, 14)
                        .modifier(FadeInUp(appeared: appeared, delay: 0.05))
                        .transition(ctaStateTransition)
                    }

                    VStack(alignment: .leading, spacing: 0) {
                        if let strip {
                            // One thing travels: the strip fades where it stands and the card
                            // moves into or out of its place (MOTION.md).
                            HomeSlot(strip: strip, onAction: handleStripAction)
                                .padding(.bottom, 16)
                                .modifier(FadeInUp(appeared: appeared, delay: 0.1))
                                .transition(.opacity)
                        }

                        // At Accessibility Dynamic Type sizes the primary action belongs
                        // in the scroll flow. Keeping the regular floating treatment here
                        // would cover the expanded card below it and squeeze the long
                        // localized label into the edge of the screen. The pill card
                        // carries its own button.
                        if dynamicTypeSize.isAccessibilitySize, state.card != .pack {
                            floatingButton
                                .padding(.bottom, 16)
                                .modifier(FadeInUp(appeared: appeared, delay: 0.12))
                        }

                        homeCard(state)
                            .environment(\.packCardSurface, cardSurface(state))
                            .environment(\.packCardFooterCeiling, takeButtonCeiling(state))
                            .environment(\.packCardTodaySpot, pillSpot)
                            .onGeometryChange(for: CGRect.self) {
                                $0.frame(in: .global)
                            } action: { frame in
                                cardSpot.frame = frame
                            }
                            .animation(toneChange(to: state.tone), value: state.tone)
                            .onChange(of: state.tone) { _, tone in shownTone = tone }
                            .modifier(FadeInUp(appeared: appeared, delay: 0.15))

                        if state.showsBlockingLine {
                            HomeBlockingLine(selection: blockingManager.selectionState) {
                                blockingEditorSurface = .homeBlockingLine
                                showBlockingSetup = true
                            }
                            .padding(.top, 20)
                            .modifier(FadeInUp(appeared: appeared, delay: 0.2))
                            .transition(.opacity)
                        }
                    }
                    .padding(.top, strip == nil ? 18 : 8)
                    .animation(slotChange, value: strip)
                }
                .padding(.horizontal, PillieTheme.screenHorizontalPadding)
                .padding(
                    .bottom,
                    dynamicTypeSize.isAccessibilitySize || state.card == .pack
                        ? PillieTheme.scrollBottomPaddingDefault
                        : PillieTheme.scrollBottomPaddingWithCTA
                )
            }

            // The compact layout keeps the action persistently reachable. At large
            // accessibility sizes it is rendered above in document order instead.
            // The pill card's button lives in the card (ENG-263).
            if !dynamicTypeSize.isAccessibilitySize, state.card != .pack {
                floatingButton
                    .padding(.horizontal, 24)
                    .padding(.bottom, 100)
            }
        }
        .background(PillieTheme.bg.ignoresSafeArea())
        .onGeometryChange(for: CGFloat.self) { proxy in
            proxy.frame(in: .global).maxY + proxy.safeAreaInsets.bottom
        } action: { bottom in
            screenBottom = bottom
        }
        .onAppear {
            autoPresentTrialEndPaywallIfNeeded()
            StreakChangeReport.record(store)
            refreshBlockingCardDismissal()
            guard !hasAnimatedIn else { return }
            hasAnimatedIn = true
            withAnimation(PillieTheme.fadeInUpCurve) {
                appeared = true
            }
        }
        // Coming back from Settings can turn notifications on or off, and a
        // reminder can have passed while the app was away.
        .task(id: scenePhase) {
            refreshBlockingCardDismissal()
            await NotificationPermission.shared.refresh()
        }
        // The day rolling over bumps this too; logs, undos and pack changes report their own reason first.
        .onChange(of: store.protocolChangeVersion) { _, _ in
            StreakChangeReport.record(store)
            refreshBlockingCardDismissal()
        }
        // Entitlement usually resolves after the first render; the auto-present
        // decision defers until it has (#169), so re-run the check then — and
        // when the grant date changes (QA deep links age or clear the trial).
        .onChange(of: SubscriptionManager.shared.hasResolvedEntitlement) { _, _ in
            autoPresentTrialEndPaywallIfNeeded()
        }
        .onChange(of: SubscriptionManager.shared.hasResolvedHardPaywallConfiguration) { _, _ in
            autoPresentTrialEndPaywallIfNeeded()
        }
        .onChange(of: SubscriptionManager.shared.trialGrantDate) { _, _ in
            autoPresentTrialEndPaywallIfNeeded()
        }
        .onChange(of: SubscriptionManager.shared.hasPlusAccess) { previous, current in
            guard TrialEndPaywallAutoPresentation.shouldReevaluate(
                previousPlusAccess: previous,
                currentPlusAccess: current
            ) else { return }
            autoPresentTrialEndPaywallIfNeeded()
        }
        .alert(startNewConfirmation.title, isPresented: $showRefillConfirmation) {
            Button(PillieLocalization.string(
                "today.pack.start_new.confirm",
                locale: locale
            )) {
                startNewPackOrCycle()
                ProductAnalyticsTelemetry.live.newPackOrCycleStarted()
            }
            Button(PillieLocalization.string("global.action.not_now", locale: locale), role: .cancel) {}
        } message: {
            Text(startNewConfirmation.body)
        }
        .sheet(isPresented: $showBlockingSetup) {
            BlockedAppsEditor(surface: blockingEditorSurface)
        }
        .fullScreenCover(isPresented: $showBlockingPaywall) {
            HonestPaywallHost(
                entry: blockingPaywallSurface.paywallEntry,
                surface: blockingPaywallSurface,
                onDismiss: { showBlockingPaywall = false }
            )
        }
        .sheet(isPresented: $showTrialStatusSheet) {
            if let trial = trialPresentation {
                TrialStatusSheet(
                    content: trial.sheetContent,
                    onKeepPlus: {
                        // The quiet buy-early path: into the existing purchase
                        // flow (it reports paywallViewed itself).
                        showTrialStatusSheet = false
                        showTrialKeepPlusPaywall = true
                    },
                    onDismiss: { showTrialStatusSheet = false }
                )
                .onAppear {
                    ProductAnalyticsTelemetry.live.trialStatusSheetViewed()
                }
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
            }
        }
        .fullScreenCover(
            item: trialEndPaywallItem,
            onDismiss: {
                trialEndPaywallPresentation.dismiss()
                #if DEBUG
                if debugRepresentsTrialEndPaywall {
                    debugRepresentsTrialEndPaywall = false
                    autoPresentTrialEndPaywallIfNeeded()
                }
                #endif
            }
        ) { _ in
            HonestPaywallHost(
                entry: .trialEndAutoPresent,
                surface: .trialEnd,
                trialStats: trialEndOwnStats,
                onDismiss: { trialEndPaywallPresentation.dismiss() }
            )
        }
        .sheet(isPresented: $showPlusSetup) {
            PlusSetupSheet(opening: .opening(for: plusSetupProgress))
                .presentationDragIndicator(.hidden)
                .presentationBackground(PillieTheme.bg)
                .presentationCornerRadius(PillieTheme.cardRadius)
        }
        .fullScreenCover(isPresented: $showTrialKeepPlusPaywall) {
            HonestPaywallHost(
                entry: .trialStatus,
                surface: .trialStatus,
                onDismiss: { showTrialKeepPlusPaywall = false }
            )
        }
        .fullScreenCover(isPresented: $showShakeConfirm, onDismiss: {
            if shake == .covered || shake == .landed { shake = .idle }
            shakeLog = nil
        }) {
            if let shown = shakeLog ?? store.todayLog {
                ShakeConfirmView(
                    action: shown.action,
                    streak: shakeStreakChange,
                    origin: { shakeOrigin(tone: state.tone) },
                    onConfirm: { landCheckIn(shown) },
                    onLeave: shakeLeft,
                    onDismiss: { withoutAnimation { showShakeConfirm = false } }
                )
            }
        }
        .task(id: shake) {
            guard let next = shake.next else { return }
            try? await Task.sleep(for: next.after)
            guard !Task.isCancelled else { return }
            advanceShake(to: next.stage)
        }
        #if DEBUG || PILLIE_FRAME_PROBE
        .onReceive(NotificationCenter.default.publisher(for: .pillieShakeProbe)) { note in
            switch note.object as? String {
            case "open": startTodayAction(requiresShakeConfirm: true)
            case "undo": undoTodayAction()
            default: break
            }
        }
        #endif
        #if DEBUG
        .sheet(isPresented: $showDeveloperMenu) {
            DeveloperMenuView()
        }
        .onReceive(NotificationCenter.default.publisher(for: .pillieDebugQADidApply)) { _ in
            // Re-presenting before the cover's dismissal finishes lets its
            // late onDismiss clear the new wall, so wait for onDismiss.
            guard trialEndPaywallPresentation.presentedContent == nil else {
                debugRepresentsTrialEndPaywall = true
                trialEndPaywallPresentation.dismiss()
                return
            }
            DispatchQueue.main.async {
                autoPresentTrialEndPaywallIfNeeded()
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: .pillieDebugPresentHonestPaywall)) { note in
            switch note.object as? String {
            case "duringTrial", "c1":
                showTrialKeepPlusPaywall = true
            case "settingsFree", "c3":
                blockingPaywallSurface = .homeBlockingCard
                showBlockingPaywall = true
            default:
                break
            }
        }
        #endif
    }

    // MARK: - Floating Button

    @ViewBuilder
    private var floatingButton: some View {
        let state = todayActionState
        Group {
            switch state {
            case .refillDue:
                Button {
                    showRefillConfirmation = true
                    ProductAnalyticsTelemetry.live.newPackOrCyclePrompted()
                } label: {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            accessibilityFloatingButtonLabel(
                                state.localizedPrimaryLabel(locale: locale)
                            )
                        } else {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.triangle.2.circlepath")
                                    .font(.system(size: 16, weight: .semibold))
                                Text(state.localizedPrimaryLabel(locale: locale))
                            }
                        }
                    }
                }
                .buttonStyle(.pillieDark)
                .transition(ctaStateTransition)
            case .completed:
                Button {
                    undoTodayAction()
                } label: {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            accessibilityFloatingButtonLabel(
                                state.localizedPrimaryLabel(locale: locale)
                            )
                        } else {
                            HStack(spacing: 8) {
                                Image(systemName: "arrow.uturn.backward")
                                    .font(.system(size: 16, weight: .semibold))
                                Text(state.localizedPrimaryLabel(locale: locale))
                            }
                        }
                    }
                }
                .buttonStyle(PillieTakenButtonStyle())
                .transition(ctaStateTransition)
            case .noActionDue:
                Button {
                    // No due action for today.
                } label: {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            accessibilityFloatingButtonLabel(
                                state.localizedPrimaryLabel(locale: locale)
                            )
                        } else {
                            HStack(spacing: 8) {
                                Image(systemName: "calendar")
                                    .font(.system(size: 16, weight: .semibold))
                                Text(state.localizedPrimaryLabel(locale: locale))
                            }
                        }
                    }
                }
                .buttonStyle(PillieTakenButtonStyle())
                .allowsHitTesting(false)
                .transition(ctaStateTransition)
            case .dueAction(_, let requiresShakeConfirm):
                Button {
                    startTodayAction(requiresShakeConfirm: requiresShakeConfirm)
                } label: {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            accessibilityFloatingButtonLabel(
                                state.localizedPrimaryLabel(locale: locale)
                            )
                        } else {
                            HStack(spacing: 8) {
                                Circle()
                                    .fill(.white.opacity(0.2))
                                    .frame(width: 32, height: 32)
                                    .overlay(
                                        Image(systemName: "checkmark")
                                            .font(.system(size: 14, weight: .semibold))
                                            .foregroundStyle(.white)
                                    )
                                Text(state.localizedPrimaryLabel(locale: locale))
                            }
                        }
                    }
                }
                .buttonStyle(.pillieDark)
                .transition(ctaStateTransition)
            case .dueActionAwaitingFirstReminder:
                // The line is information; only the chip logs.
                HStack(spacing: 8) {
                    Group {
                        if dynamicTypeSize.isAccessibilitySize {
                            accessibilityFloatingButtonLabel(firstReminderLabel)
                        } else {
                            HStack(spacing: 8) {
                                Image(systemName: "bell")
                                    .font(.system(size: 16, weight: .semibold))
                                Text(firstReminderLabel)
                            }
                        }
                    }
                    .accessibilityElement(children: .combine)

                    if let log = logBeforeFirstReminder {
                        Spacer(minLength: 0)
                        Button(action: log) {
                            Text(state.localizedPrimaryLabel(locale: locale))
                                .font(.pillie(15, weight: .semibold))
                                .foregroundStyle(.white)
                                .padding(.horizontal, 18)
                                .frame(height: PillieTheme.ctaHeight - 24)
                                .background(PillieTheme.dark, in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .fixedSize()
                        .accessibilityIdentifier("firstReminderTookIt")
                    }
                }
                .padding(.leading, 22)
                .padding(.trailing, 12)
                .takenCapsule()
                .onAppear { ProductAnalyticsTelemetry.live.firstReminderStateShown() }
                .transition(ctaStateTransition)
            }
        }
        .animation(unifiedStateTransition, value: store.isTodayTaken)
        .animation(unifiedStateTransition, value: store.isRefillDue)
        .animation(unifiedStateTransition, value: store.todayDueAction == nil)
        .animation(unifiedStateTransition, value: store.openCatchUp == nil)
    }

    private func accessibilityFloatingButtonLabel(_ label: String) -> some View {
        Text(label)
            .lineLimit(1)
            .minimumScaleFactor(0.55)
            .allowsTightening(true)
            .frame(maxWidth: .infinity)
    }

    // MARK: - Card and slot

    /// The card sits straight in the scroll content, never in a lazy container, so the
    /// shake screen (ENG-266) can grow it from its own frame.
    @ViewBuilder
    private func homeCard(_ state: HomeScreenState) -> some View {
        switch state.card {
        case .pack:
            HomePackCard(
                holdsTodayLog: shake.holdsTodayLog,
                logArrival: logArrival,
                take: state.take,
                dueTag: state.dueTag,
                onTake: handleTake
            )
        case .countdown(let method):
            HomeCountdownCard(method: method, holdsTodayLog: shake.holdsTodayLog)
        }
    }

    private func handleTake(_ take: HomeTakeAction) {
        switch take {
        case .take(let requiresShakeConfirm):
            startTodayAction(requiresShakeConfirm: requiresShakeConfirm)
        case .startPackAndTake:
            store.startNewPack()
            ProductAnalyticsTelemetry.live.newPackOrCycleStarted()
            if case .take(let requiresShakeConfirm)? = HomeTakeAction(todayActionState) {
                startTodayAction(requiresShakeConfirm: requiresShakeConfirm)
            }
        case .undo:
            undoTodayAction()
        }
    }

    private func undoTodayAction() {
        let feedbackResponse = homeFeedback.undoTodayAction(
            accessibilityReduceMotion: accessibilityReduceMotion
        )
        withAnimation(feedbackResponse.motionProfile.animation) {
            if store.isTodayTaken {
                store.unmarkTodayAsTaken()
            } else {
                store.undoCatchUp()
            }
        }
        ProductAnalyticsTelemetry.live.todayActionUndone()
        StreakChangeReport.record(store, reason: .undone)
    }

    private func handleStripAction(_ action: HomeStrip.Action) {
        switch action {
        case .openPlusSetup:
            showPlusSetup = true
        case .protectionOffPrimary:
            // The Trial-End Paywall is this card's re-entry point after expiry
            // (#169); the Settings paywall stays the fallback for lapsed payers
            // with no expired trial. Each reports paywallViewed itself.
            if let content = trialEndPaywallContent {
                presentTrialEndPaywall(content)
            } else {
                blockingPaywallSurface = .protectionOffCard
                showBlockingPaywall = true
            }
        case .blockingSetupPrimary:
            handleBlockingCardAction()
        case .blockingSetupDismiss:
            dismissBlockingCard()
        case .refill:
            showRefillConfirmation = true
        case .reviewPositive:
            handleReviewPromptPositive()
        case .reviewNegative:
            handleReviewPromptNegative()
        case .reviewDismiss:
            withAnimation(unifiedStateTransition) {
                store.softDismissReviewPrompt()
            }
        case .reviewShown:
            guard !reviewPromptShownLogged else { return }
            reviewPromptShownLogged = true
            ProductAnalyticsTelemetry.live.reviewPromptShown()
        }
    }

    private var developerMenuAction: (() -> Void)? {
        #if DEBUG
        { showDeveloperMenu = true }
        #else
        nil
        #endif
    }

    // MARK: - Helpers

    private var dateString: String {
        store.civilDay.formatted(
            Date.FormatStyle()
                .weekday(.wide)
                .day()
                .month(.wide)
                .locale(locale)
        )
    }

    private var startNewConfirmation: CycleNounPresentation.StartNewConfirmation {
        CycleNounPresentation.startNewConfirmation(
            for: store.pack.method,
            locale: locale
        )
    }

    private func startTodayAction(requiresShakeConfirm: Bool) {
        ProductAnalyticsTelemetry.live.todayActionStarted()
        if requiresShakeConfirm {
            shakeLog = store.todayLog
            stripAtShake = screenState.strip
            shake = .covered
            shakeStreakChange = StreakChange(
                before: store.currentStreak,
                after: store.streakAfterCompletingToday
            )
            // The card grows into the screen itself, so the cover arrives with no slide of its own.
            withoutAnimation { showShakeConfirm = true }
            tabCapsule?.setCovered(true)
        } else {
            completeTodayAction()
        }
    }

    /// `shown` is the log the shake cover displayed, which can outlast its live day.
    private func completeTodayAction(shown: PillStore.TodayLog? = nil) {
        guard let shown = shown ?? store.todayLog else { return }
        let feedbackResponse = homeFeedback.commitTodayAction(
            accessibilityReduceMotion: accessibilityReduceMotion
        )
        let source: AnalyticsSource = if case .dueActionAwaitingFirstReminder = todayActionState {
            .firstReminder
        } else {
            .home
        }
        // Under the shake screen the card changes unseen, so it is simply in its new layout.
        let logged = withAnimation(shake.isActive ? nil : feedbackResponse.motionProfile.animation) {
            store.complete(shown)
        }
        guard logged else { return }
        ProductAnalyticsTelemetry.live.todayActionCompleted(source: source)
        StreakChangeReport.record(store, reason: .logged)
    }

    // MARK: - Shake screen (ENG-266)

    /// Where the shake screen grows from and lands: the card and today's pill as they are on screen now.
    private func shakeOrigin(tone: HomeCardTone) -> ShakeOrigin? {
        guard let card = cardSpot.frame, card.width > 0, card.height > 0 else { return nil }
        return ShakeOrigin(
            card: card,
            pill: pillSpot.frame,
            fill: tone == .late ? PillieTheme.lateAmber : PillieTheme.coral
        )
    }

    /// The shake screen cross-fades instead of growing: Reduce Motion, a constrained device, or no card frame.
    private var isCalm: Bool {
        accessibilityReduceMotion || PerformanceTier.current == .constrained || cardSpot.frame == nil
    }

    /// The check-in under the cover. The card takes its taken layout at once: still coral with
    /// the pill popped, or with Reduce Motion already sage with its ring and check.
    private func landCheckIn(_ shown: PillStore.TodayLog) {
        withoutAnimation {
            shake = .landed
            completeTodayAction(shown: shown)
        }
    }

    private func shakeLeft(_ leave: ShakeLeave) {
        tabCapsule?.setCovered(false)
        // With calm motion the card is already done under the fading cover.
        if leave == .checkedIn, shake == .landed, !isCalm {
            shake = .returning
        }
    }

    private func advanceShake(to stage: ShakeStage) {
        switch stage {
        case .washing:
            withAnimation(ShakeMotion.wash) { shake = .washing }
        default:
            // The wash has covered the card, so the plain sage surface takes over unseen.
            withoutAnimation { shake = stage }
        }
    }

    private var logArrival: PackCardLogArrival {
        switch shake {
        case .landed, .returning: isCalm ? .inPlace : .lands
        case .idle, .covered, .washing: .pops
        }
    }

    /// The card's surface, with the check-in's wash while the shake screen lands on it.
    private func cardSurface(_ state: HomeScreenState) -> PackCardSurface {
        var surface = state.tone.surface
        if shake.keepsCoral, state.tone == .done, !isCalm {
            let coral = HomeCardTone.due.surface
            surface.wash = PackCardWash(from: coral.fill, shadow: coral.shadow, spread: shake == .washing ? 1 : 0)
        }
        return surface
    }

    private func withoutAnimation(_ body: () -> Void) {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction, body)
    }

    /// Positive Sentiment Gate response: fire Apple's Native Review Request immediately
    /// (the system sheet animates over the card) and permanently suppress the prompt in
    /// the same action. Pillie never waits to confirm the sheet appeared or that a rating
    /// was left — every fire is best-effort (#132 / ADR 0005).
    private func handleReviewPromptPositive() {
        requestReview()
        withAnimation(unifiedStateTransition) {
            store.recordReviewPromptAnswered()
        }
        ProductAnalyticsTelemetry.live.reviewPromptPositiveTapped()
    }

    /// Negative Sentiment Gate response: open the Feedback Escape Hatch — a pre-filled,
    /// pre-addressed Mail composer to Pillie support — and permanently suppress the
    /// prompt. A device with no Mail account is tolerated (the prompt is still marked
    /// answered) and never blocked on. The feedback text is private and never reported.
    private func handleReviewPromptNegative() {
        if let mailURL = FeedbackEscapeHatch.mailURL(locale: locale) {
            openURL(mailURL)
        }
        withAnimation(unifiedStateTransition) {
            store.recordReviewPromptAnswered()
        }
        ProductAnalyticsTelemetry.live.reviewPromptNegativeTapped()
    }

    private func startNewPackOrCycle() {
        let feedbackResponse = homeFeedback.commitNewPackOrCycle(
            accessibilityReduceMotion: accessibilityReduceMotion
        )
        withAnimation(feedbackResponse.motionProfile.animation) {
            store.startNewPack()
        }
    }
}

// MARK: - Taken Button Style

private struct PillieTakenButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label.takenCapsule()
    }
}

private extension View {
    func takenCapsule() -> some View {
        font(.pillie(18, weight: .semibold))
            .foregroundStyle(PillieTheme.textPrimary)
            .pillieAdaptiveLineLimit(minimumScaleFactor: 0.65)
            .frame(maxWidth: .infinity)
            .frame(height: PillieTheme.ctaHeight)
            .background(PillieTheme.sage)
            .clipShape(Capsule())
    }
}

#Preview {
    HomeView()
        .environment(PillStore.previewStore())
}
