//
//  PillieApp.swift
//  Pillie
//
//  Created by Idriss Kone on 2026-02-17.
//

import SwiftUI
import SwiftData
import UIKit
import UserNotifications
import FamilyControls
import BackgroundTasks
import RevenueCat
import os

@main
struct PillieApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    @Environment(\.scenePhase) private var scenePhase

    private let container: ModelContainer
    @State private var store: PillStore
    @State private var languagePreference = AppLanguagePreference()
    @State private var showFirstInterventionConfirmation = false
    /// The missed dose page covers the whole app, so it opens from here. Cards ask for it
    /// through `\.openMissedDosePage`, and debug links set it straight.
    @State private var missedDosePageRequest: MissedDosePageRequest?
    @State private var showsPaywallReview = false
    #if DEBUG
    @State private var showsPackCardGallery = false
    /// `pillie://debug/pack-card?card=a2-late` shows that one card.
    @State private var packCardGalleryCard: String?
    @State private var iconGalleryRoute: PillieIconGalleryView.Route?
    @State private var plantGalleryRoute: GardenPlantGalleryView.Route?
    @State private var showsCountdownCardGallery = false
    /// `pillie://debug/countdown-card?card=patch-late` shows that one card.
    @State private var countdownCardGalleryCard: String?
    #endif
    private static var isRunningTests: Bool {
        ProcessRuntime.isRunningTests
    }

    /// True once the user has progressed through any onboarding step on this
    /// device; false on a genuinely fresh install.
    private static func hasExistingAppState(in defaults: UserDefaults) -> Bool {
        defaults.object(forKey: OnboardingFlow.stepStorageKey) != nil
            || defaults.bool(forKey: OnboardingTelemetry.onboardingStartedEmittedKey)
    }

    private static func recordInstallCohortIfNeeded(at date: Date = Date()) {
        let defaults = UserDefaults.standard
        let assignment = TrialInstallCohort.recordAssignment(
            at: date,
            hasExistingAppState: hasExistingAppState(in: defaults),
            store: KeychainTrialGrantStore(),
            fallbackAssignment: TrialInstallCohort.storedAssignment(in: defaults)
        )
        defaults.set(assignment.rawValue, forKey: TrialInstallCohort.assignmentStorageKey)
        TrialDayRule.recordAssignment(
            hasExistingAppState: hasExistingAppState(in: defaults),
            store: KeychainTrialGrantStore(),
            defaults: defaults
        )
    }

    init() {
        PillieFontRegistration.registerFontsIfNeeded()
        #if DEBUG
        // A seed from the last run's debug link must not steer this run's
        // walk through onboarding.
        UserDefaults.standard.removeObject(forKey: BlockingRehearsalDebugSeed.storageKey)
        #endif

        if !Self.isRunningTests {
            PillStore.recordFollowUpDefaults(hasExistingAppState: Self.hasExistingAppState(in: .standard))
            Self.recordInstallCohortIfNeeded()
            HistoryDiscoveryAnnouncement.seedForFreshInstallIfNeeded(
                hasExistingAppState: Self.hasExistingAppState(in: .standard)
            )
            WhatsNewSeenVersion.seedForFreshInstallIfNeeded(
                hasExistingAppState: Self.hasExistingAppState(in: .standard),
                current: WhatsNewSeenVersion.current()
            )
        }

        let schema = Schema([PillPack.self, PillDay.self])
        let config: ModelConfiguration
        if Self.isRunningTests {
            config = ModelConfiguration(isStoredInMemoryOnly: true)
        } else {
            // Default app-support URL for now.
            // Phase 5: switch to shared App Group container URL.
            config = ModelConfiguration(for: PillPack.self, PillDay.self)
        }
        let container: ModelContainer
        do {
            container = try ModelContainer(for: schema, configurations: [config])
        } catch {
            // Without the store there are no packs to show and no reminders to
            // rebuild. Running on an empty store would look like lost data and
            // could clear the reminders already scheduled, so stop with the cause.
            fatalError("Pillie store failed to open: \(error)")
        }
        self.container = container

        if !Self.isRunningTests {
            DataMigration.migrateFromUserDefaultsIfNeeded(context: container.mainContext)
        }

        let initialStore = PillStore(modelContext: container.mainContext)
        self._store = State(initialValue: initialStore)
        AppDelegate.store = initialStore

        if !Self.isRunningTests {
            // Background launches (a lock-screen Check in, the Screen Time refresh
            // task) never create the scene, so the trial clock must learn the pack's
            // break days here, before anything reads Plus Access or mirrors it.
            SubscriptionManager.shared.updateActiveDaySchedule(pack: initialStore.activePack)
            AnalyticsManager.shared.configure()
            // Re-plan blocking and reminders the moment Plus flips (ADR 0004).
            // Installed during onboarding too: the trial is granted mid-onboarding
            // and this launch can live on into Home (ENG-170); scheduling already
            // waits for notification permission. Set before configure() so the
            // initial entitlement refresh is covered too.
            SubscriptionManager.shared.onEntitlementChange = { _ in
                guard let store = AppDelegate.store else { return }
                Self.reconcileScreenTimeState(store)
                NotificationManager.shared.requestReschedule(from: store, reason: "entitlement-change")
            }
            if SubscriptionLaunchPolicy.shouldConfigureRevenueCat(
                isRunningTests: Self.isRunningTests
            ) {
                // RevenueCat must resolve paid access and issue #257's remote
                // hard-wall switch even while onboarding is active. Otherwise a
                // user who resumes onboarding after trial expiry can reach Home
                // with both commerce states unresolved and bypass the wall.
                SubscriptionManager.shared.configure()
            }
            // For returning users, RevenueCat configuration synchronously applies
            // cached entitlement state first, so `is_plus` is resolved at capture.
            ProductAnalyticsTelemetry.live.appLaunched(garden: GardenStore.launchPerson())
        }
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .environment(store)
                .environment(languagePreference)
                .environment(\.locale, languagePreference.locale)
                .modelContainer(container)
                .preferredColorScheme(.light)
                .alert(
                    PillieLocalization.string("today.intervention.alert.title"),
                    isPresented: $showFirstInterventionConfirmation
                ) {
                    Button(PillieLocalization.string("global.action.ok"), role: .cancel) {}
                } message: {
                    Text(PillieLocalization.string("today.intervention.alert.body"))
                }
                .onAppear {
                    AppDelegate.store = store
                    SubscriptionManager.shared.updateActiveDaySchedule(pack: store.activePack)
                }
                .onOpenURL { url in
                    open(IncomingLink(url))
                }
                .missedDosePage($missedDosePageRequest)
                .fullScreenCover(isPresented: $showsPaywallReview) {
                    PaywallReviewPage()
                        .environment(store)
                }
                #if DEBUG
                .fullScreenCover(isPresented: $showsPackCardGallery) {
                    PackCardGalleryView(only: packCardGalleryCard)
                }
                .fullScreenCover(isPresented: $showsCountdownCardGallery) {
                    CountdownCardGalleryView(only: countdownCardGalleryCard)
                }
                .fullScreenCover(item: $iconGalleryRoute) { route in
                    NavigationStack {
                        PillieIconGalleryView(route: route)
                    }
                }
                .fullScreenCover(item: $plantGalleryRoute) { route in
                    NavigationStack {
                        GardenPlantGalleryView(route: route)
                            .id(route.id)
                    }
                }
                #endif
                .onChange(of: languagePreference.selection) {
                    // Scheduled reminders hold their words, so rebuild them in the new language.
                    NotificationManager.shared.requestReschedule(from: store, reason: "language-change")
                }
                .onChange(of: scenePhase) { _, newPhase in
                    guard !Self.isRunningTests else { return }
                    if newPhase == .active {
                        // Returning to the foreground may cross a reminder the
                        // store's timer missed while suspended — refresh the day-relative read model before anything below
                        // (Screen Time reconcile, reminder replan) consumes it.
                        store.refreshDayContextIfNeeded()
                        // A Reverse Trial can expire while suspended (local midnight
                        // after day 14). Re-derive Plus Access before the consumers
                        // below read it — a flip fires onEntitlementChange, and the
                        // Screen Time reconcile drops blocking (ADR 0007: blocking
                        // must never outlive Plus Access).
                        let shouldRunPostOnboardingWork = TrialAccessLifecycle.handleForeground(
                            isOnboardingActive: Self.isOnboardingActive,
                            refreshAccess: {
                                SubscriptionManager.shared.updateActiveDaySchedule(
                                    pack: store.activePack
                                )
                                // First open at-or-after expiry records `trial_expired`
                                // exactly once (#167), after access re-evaluation.
                                recordTrialExpiredIfNeeded()
                            },
                            // A saved onboarding selection can already have applied
                            // shields. Remove them at expiry even if the user remains
                            // on protectionPlanReady; only reminder work stays gated.
                            reconcileProtection: reconcileScreenTimeState
                        )
                        ProductAnalyticsTelemetry.live.appBecameActive()
                        // Shield intercepts accumulated while we weren't running
                        // (#161): flush the App Group delta as one aggregated
                        // blocker_intervention_fired. Before the onboarding guard —
                        // blocking fires for any user whose Protection Plan is live.
                        flushBlockerInterventions()
                        // A win-back push within a day of an open is skipped (ENG-173).
                        WinbackStorage.recordAppOpen()
                        guard shouldRunPostOnboardingWork else { return }
                        StreakChangeReport.record(store)
                        NotificationManager.shared.requestReschedule(from: store, reason: "app-became-active")
                    } else if newPhase == .background {
                        // Flush buffered analytics before the app is suspended/killed.
                        // TikTok installs that bounce mid-onboarding otherwise lose their
                        // early funnel events (app_launched, onboarding_started), which
                        // is a major contributor to the ~25% coverage gap (#140).
                        AnalyticsManager.shared.flush()
                        // Schedule BGAppRefreshTask when going to background
                        AppDelegate.scheduleScreenTimeReconcileTask()
                    }
                }
                .onReceive(NotificationCenter.default.publisher(for: .NSCalendarDayChanged)) { _ in
                    guard !Self.isRunningTests else { return }
                    TrialAccessLifecycle.handle(
                        .calendarDayChanged,
                        refreshAccess: {
                            // A trial can expire while Pillie remains foregrounded
                            // across local midnight. Reconcile immediately so Home's
                            // existing access-change observer presents the hard wall.
                            SubscriptionManager.shared.updateActiveDaySchedule(
                                pack: store.activePack
                            )
                            recordTrialExpiredIfNeeded()
                        },
                        reconcileProtection: reconcileScreenTimeState
                    )
                }
                .onReceive(
                    NotificationCenter.default.publisher(
                        for: UIApplication.significantTimeChangeNotification
                    )
                ) { _ in
                    guard !Self.isRunningTests else { return }
                    TrialAccessLifecycle.handle(
                        .significantTimeChanged,
                        refreshAccess: {
                            // Clock and time-zone changes can cross the trial's
                            // local-day expiry boundary without changing scene phase.
                            SubscriptionManager.shared.updateActiveDaySchedule(
                                pack: store.activePack
                            )
                            recordTrialExpiredIfNeeded()
                        },
                        reconcileProtection: reconcileScreenTimeState
                    )
                }
        }
    }

    /// Records `trial_expired` on the first app open at-or-after Reverse Trial
    /// expiry (#167). The decision defers until RevenueCat has resolved
    /// entitlement this launch, so a mid-trial converter is never misread as
    /// expired; the persisted flag makes the event exactly-once.
    private func recordTrialExpiredIfNeeded() {
        let manager = SubscriptionManager.shared
        guard TrialExpiredEvent.shouldFire(
            state: manager.plusAccessState,
            entitlementResolved: manager.hasResolvedEntitlement,
            alreadyFired: UserDefaults.standard.bool(forKey: TrialExpiredEvent.firedStorageKey),
            calendar: .current,
            now: Date()
        ) else { return }
        ProductAnalyticsTelemetry.live.trialExpired()
        UserDefaults.standard.set(true, forKey: TrialExpiredEvent.firedStorageKey)
    }

    private func flushBlockerInterventions() {
        let count = BlockerInterventionSharedState().flushUnflushed()
        guard count > 0 else { return }
        ProductAnalyticsTelemetry.live.blockerInterventionFired(count: count)

        let manager = SubscriptionManager.shared
        let defaults = UserDefaults.standard
        guard FirstInterventionConfirmation.shouldPresent(
            flushedCount: count,
            state: manager.plusAccessState,
            alreadyShown: defaults.bool(forKey: FirstInterventionConfirmation.shownStorageKey),
            calendar: .current,
            now: Date()
        ) else { return }

        defaults.set(true, forKey: FirstInterventionConfirmation.shownStorageKey)
        showFirstInterventionConfirmation = true
    }

    private func reconcileScreenTimeState() {
        Self.reconcileScreenTimeState(store)
    }

    private static func reconcileScreenTimeState(_ store: PillStore) {
        AppBlockingManager.shared.updateAuthorizationStatus()
        store.reconcileBlocking()
    }

    private static var isOnboardingActive: Bool {
        OnboardingFlow.isOnboardingActive(
            rawStep: UserDefaults.standard.integer(forKey: OnboardingFlow.stepStorageKey)
        )
    }

    private func open(_ link: IncomingLink) {
        switch link {
        case .soundFile(let url):
            IncomingSoundFile.receive(
                url,
                decision: .decide(
                    isOnboarded: !Self.isOnboardingActive,
                    hasPlus: SubscriptionManager.shared.hasPlusAccess
                )
            )
        case .paywallReview:
            Task {
                guard await PaywallReviewAccess.isOpen() else { return }
                showsPaywallReview = true
            }
        #if DEBUG
        case .debug(let url):
            handleDebugDeepLink(url)
        #endif
        case .unknown:
            os.Logger(subsystem: "com.idrisskone.pillie", category: "links")
                .info("Pillie ignored a link it does not open")
        }
    }

    #if DEBUG
    private static func debugFixedNow(from raw: String) -> Date? {
        if let seconds = TimeInterval(raw) {
            return Date(timeIntervalSince1970: seconds)
        }
        return try? Date(raw, strategy: .iso8601)
    }

    private func handleDebugDeepLink(_ url: URL) {
        guard url.scheme == "pillie", url.host == "debug" else { return }
        applyDebugLanguage(from: url)
        applyDebugTrialDayRule(from: url)
        applyDebugBlockingPicks(from: url)
        applyDebugPaywallConcept(from: url)
        BlockingRehearsalDebugSeed.arm(with: url)
        // After the link runs, so a grant the link writes takes the length.
        defer { applyDebugTrialLength(from: url) }

        switch url.path {
        case "/garden":
            GardenStore.open(GardenDebugLink(url), today: DayStamp(store.today))
        case "/garden-action":
            GardenStore.act(url)
        case "/missed-dose":
            MissedDoseSwitch.open(url)
        case "/missed-dose/pill":
            PillQuestionDebugLink.apply(url, store: store)
            reconcileScreenTimeState()
        case "/missed-dose/new-pack":
            NewPackQuestionDebugLink.apply(url, store: store)
            reconcileScreenTimeState()
        case "/missed-dose/page":
            missedDosePageRequest = MissedDosePageDebugLink.request(url, now: PillieClock.now, calendar: .current)
        case "/posthog-smoke":
            ProductAnalyticsTelemetry.live.appLaunched(source: .home)
            ProductAnalyticsTelemetry.live.onboardingStarted(step: .welcome)
            ProductAnalyticsTelemetry.live.onboardingStepViewed(.welcome)
            AnalyticsManager.shared.flush()
        case "/error-tracking-smoke":
            // QA control (#179): fire a deliberate handled error so PostHog shows
            // both an `app_error` and a `$exception` for the same failure. Debug
            // builds have no token, so verify via the OSLog analytics mirror.
            let smokeError = NSError(
                domain: "com.idrisskone.pillie.debug-smoke", code: 179,
                userInfo: [NSLocalizedDescriptionKey: "deliberate error-tracking smoke test"]
            )
            ProductAnalyticsTelemetry.live.trackError(
                .debug, error: smokeError, context: ["operation": "smoke"]
            )
            AnalyticsManager.shared.flush()
        case "/plus-app-blocking-setup":
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            let forceHardPaywall = queryItems?
                .first(where: { $0.name == "terms" })?.value == "hard"
            if forceHardPaywall {
                let expired = queryItems?
                    .first(where: { $0.name == "expired" })?.value == "1"
                let scenario = OnboardingHardPaywallDebugScenario.make(expired: expired)
                SubscriptionManager.shared.setPlusForTesting(false)
                SubscriptionManager.shared.debugOverrideTrialGrantDate(
                    scenario.grantDate,
                    termsCohort: scenario.termsCohort
                )
                UserDefaults.standard.removeObject(
                    forKey: TrialEndPaywallAutoPresentation.shownStorageKey
                )
            } else {
                SubscriptionManager.shared.setPlusForTesting(true)
            }
            UserDefaults.standard.set(false, forKey: OnboardingFlow.selectedFreePlanStorageKey)
            UserDefaults.standard.set(OnboardingFlow.Step.appBlocking.rawValue, forKey: OnboardingFlow.stepStorageKey)
        case "/screen-time-refused":
            // QA control (ENG-166): make simulator Screen Time authorization fail
            // the way a real iPhone does, for this launch only.
            // `reason=none` lets the next request succeed again.
            let reason = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "reason" })?.value
            AppBlockingManager.shared.debugSimulatorRefusal = ScreenTimeRefusal(
                rawValue: reason ?? ScreenTimeRefusal.heldByAnotherApp.rawValue
            )
            AppBlockingManager.shared.updateAuthorizationStatus()
        case "/screen-time-unasked":
            // QA control: simulator Screen Time is approved from first launch.
            // This puts it back to "never asked" for this launch, so the
            // blocked-apps editor opens on its lead-in. The next request
            // resolves it: approved, or refused per `/screen-time-refused`.
            AppBlockingManager.shared.debugSimulatorNeverAsked = true
            AppBlockingManager.shared.updateAuthorizationStatus()
        case "/onboarding-question":
            // QA control: land on one onboarding step by its case name, e.g.
            // `?step=missFeeling`.
            let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "step" })?.value
            if let step = OnboardingFlow.Step.allCases.first(where: { "\($0)" == name }) {
                UserDefaults.standard.set(step.rawValue, forKey: OnboardingFlow.stepStorageKey)
            }
        case "/trial-granted-moment":
            // Legacy QA shortcut (#164): the retired step migrates to app-blocking
            // setup (#204), which writes the grant and fires `trial_granted` once.
            SubscriptionManager.shared.setPlusForTesting(false)
            SubscriptionManager.shared.debugOverrideTrialGrantDate(nil)
            UserDefaults.standard.set(false, forKey: OnboardingFlow.selectedFreePlanStorageKey)
            UserDefaults.standard.set(OnboardingFlow.Step.trialGranted.rawValue, forKey: OnboardingFlow.stepStorageKey)
        case "/trial-eve-of-break":
            DebugQA.apply(.trialEveOfBreak, store: store)
            reconcileScreenTimeState()
        case "/trial-break-week":
            DebugQA.apply(.trialMidBreak, store: store)
            reconcileScreenTimeState()
        case "/trial-grant":
            // QA control (#160): start a Reverse Trial now — every Plus feature
            // should unlock exactly as if the entitlement flipped on. A fresh
            // trial also re-opens the one-shot `trial_expired` window (#167) so
            // expiry stays demoable across repeated QA runs. The warning-sent
            // dedupe resets with it so the day-10/13/15 events re-fire too (#168).
            UserDefaults.standard.removeObject(forKey: TrialExpiredEvent.firedStorageKey)
            UserDefaults.standard.removeObject(forKey: TrialExpiryWarningDelivery.sentDaysStorageKey)
            UserDefaults.standard.removeObject(forKey: TrialEndPaywallAutoPresentation.shownStorageKey)
            WinbackStorage.clear()
            SubscriptionManager.shared.updateActiveDaySchedule(pack: store.activePack)
            SubscriptionManager.shared.grantReverseTrial()
            reconcileScreenTimeState()
        case "/trial-activation-hub":
            // QA seam (#219): FamilyControls selections cannot be made on the
            // simulator, so seed the three acceptance states without changing
            // production behavior. `state` is unconfigured, partial, or full.
            let state = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "state" })?.value ?? "unconfigured"
            let forceHardPaywall = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "terms" })?.value == "hard"
            let hasBlocking = state == "partial" || state == "full"
            let fullyConfigured = state == "full"

            SubscriptionManager.shared.setPlusForTesting(false)
            if forceHardPaywall {
                let scenario = OnboardingHardPaywallDebugScenario.make(expired: false)
                SubscriptionManager.shared.debugOverrideTrialGrantDate(
                    scenario.grantDate,
                    termsCohort: scenario.termsCohort
                )
            } else {
                SubscriptionManager.shared.debugOverrideTrialGrantDate(Date())
            }
            UserDefaults.standard.removeObject(
                forKey: FirstInterventionConfirmation.shownStorageKey
            )
            UserDefaults.standard.removeObject(forKey: PlusSetupProgress.finishedStorageKey)
            UserDefaults.standard.set(false, forKey: OnboardingFlow.selectedFreePlanStorageKey)
            UserDefaults.standard.set(OnboardingFlow.Step.complete.rawValue, forKey: OnboardingFlow.stepStorageKey)

            AppBlockingManager.shared.debugBlockerConfiguredOverride = hasBlocking
            AppBlockingManager.shared.blockingEnabled = hasBlocking

            store.customDueReminderTitle = fullyConfigured ? "My daily reminder" : ""
            store.customDueReminderBody = ""
            store.customRetryReminderTitle = ""
            store.customRetryReminderBody = ""
            store.autoReminderIntervalMinutes = fullyConfigured ? 30 : 10
            store.autoReminderRetryLimit = 3
            store.autoRemindersConfigured = fullyConfigured
            reconcileScreenTimeState()
        case "/trial-age":
            // QA control (#160): age the existing (or a fresh) trial back by
            // ?days=N (default 15, i.e. past the day-14 rollover) so expiry
            // gating is demoable without waiting two weeks.
            let days = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "days" })?.value.flatMap(Int.init) ?? 15
            let baseline = SubscriptionManager.shared.trialGrantDate ?? Date()
            let agedGrant = Calendar.current.date(byAdding: .day, value: -days, to: baseline) ?? baseline
            SubscriptionManager.shared.debugOverrideTrialGrantDate(agedGrant)
            reconcileScreenTimeState()
        case "/trial-clear":
            // QA control (#160): remove the persisted grant entirely, including
            // the one-shot `trial_expired` flag (#167), the warning-sent
            // dedupe (#168), and the finished Plus setup strip (ENG-135).
            UserDefaults.standard.removeObject(forKey: PlusSetupProgress.finishedStorageKey)
            UserDefaults.standard.removeObject(forKey: TrialExpiredEvent.firedStorageKey)
            UserDefaults.standard.removeObject(forKey: TrialExpiryWarningDelivery.sentDaysStorageKey)
            UserDefaults.standard.removeObject(forKey: TrialEndPaywallAutoPresentation.shownStorageKey)
            WinbackStorage.clear()
            UserDefaults.standard.removeObject(forKey: EarlyGiftContent.offerShownStorageKey)
            SubscriptionManager.shared.debugOverrideTrialGrantDate(nil)
            SubscriptionManager.shared.debugSetEarlyGift(start: nil, code: nil)
            SubscriptionManager.shared.debugSetPlanEnd(nil)
            reconcileScreenTimeState()
        case "/plan-end":
            // QA shortcut: a paid plan that ends `days` from now (default 0).
            // Ahead, she is a subscriber who turned renewal off; at or past it,
            // her Plus is gone and the wall names the plan. `tap=warning` runs
            // the warning's tap, since the simulator cannot tap a banner.
            // Lasts until relaunch: RevenueCat leaves a QA entitlement alone.
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
            let days = value("days").flatMap(Int.init) ?? 0
            let endsAt = Calendar.current.date(byAdding: .day, value: days, to: Date()) ?? Date()
            SubscriptionManager.shared.debugSetPlanEnd(PlanEnd(endsAt: endsAt))
            DebugQA.apply(days > 0 ? .plusSubscriber : .trialExpiredNewUserReturning, store: store)
            if let tap = value("tap").flatMap(PlanEndNoticeTap.Kind.init(rawValue:)) {
                PlanEndNoticeTap.open(tap)
            }
            reconcileScreenTimeState()
        case "/fixed-now":
            // QA control: pin the dose clock. `at` is unix seconds or ISO 8601;
            // `at=off` returns to the real clock.
            let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first(where: { $0.name == "at" })?
                .value
            if raw == "off" {
                PillieClock.setFixedNowForTesting(nil)
            } else if let raw, let date = Self.debugFixedNow(from: raw) {
                PillieClock.setFixedNowForTesting(date)
            } else {
                os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                    .error("Pillie QA fixed-now ignored unreadable at=\(raw ?? "nil", privacy: .public)")
                return
            }
            store.debugClockDidMove()
        case "/time-zone":
            // QA control: the phone lands in another time zone. `id` is a zone identifier
            // such as America/Los_Angeles; `id=off` returns to the simulator's own zone.
            let raw = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first(where: { $0.name == "id" })?
                .value
            guard let zone = raw == "off" ? NSTimeZone.system : raw.flatMap(TimeZone.init(identifier:)) else {
                return
            }
            NSTimeZone.default = zone
            store.debugClockDidMove()
        case "/notification-complete":
            // QA control: run the reminder's Complete action for today while Home is open.
            NotificationManager.shared.completeReminder(store: store, dueDate: store.today)
        case "/blocking-picks":
            // QA control (ENG-255): only `picks=`, applied above for every
            // link, so an open screen can change picks without moving.
            break
        case "/plus-home":
            // QA shortcut: land on the onboarded main app as a Plus subscriber so the
            // Plus-gated Settings surfaces (e.g. Reminder Messages) are reachable.
            SubscriptionManager.shared.setPlusForTesting(true)
            UserDefaults.standard.set(false, forKey: OnboardingFlow.selectedFreePlanStorageKey)
            UserDefaults.standard.set(OnboardingFlow.Step.complete.rawValue, forKey: OnboardingFlow.stepStorageKey)
        case "/sound-draft":
            // QA shortcut: Settings > Reminder sound on "Pick the best part" with a
            // bundled sound prepared through the real import, since a simulator
            // has no microphone. `preset` is a PresetSound raw value.
            let name = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "preset" })?.value
            guard let preset = name.flatMap(PresetSound.init(rawValue:)) else {
                os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                    .error("Pillie QA sound-draft ignored unknown preset \(name ?? "nil", privacy: .public)")
                return
            }
            SubscriptionManager.shared.setPlusForTesting(true)
            NotificationCenter.default.post(name: .pillieOpenTab, object: PillieTab.settings)
            ReminderSoundDebugDraft.request(preset)
        case "/sound-shared":
            // QA shortcut: a sound file someone sent, opened in Pillie. It goes
            // through the same router as a real one. `kind=text` sends a text
            // file named like a voice memo, which the import refuses.
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            let name = items?.first(where: { $0.name == "preset" })?.value ?? PresetSound.owl.rawValue
            let kind = items?.first(where: { $0.name == "kind" })?.value
                .flatMap(ReminderSoundDebugShared.Kind.init(rawValue:)) ?? .audio
            guard let preset = PresetSound(rawValue: name) else {
                os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                    .error("Pillie QA sound-shared ignored unknown preset \(name, privacy: .public)")
                return
            }
            SubscriptionManager.shared.setPlusForTesting(true)
            Task {
                do {
                    let file = try ReminderSoundDebugShared.write(preset, kind: kind)
                    open(IncomingLink(file))
                } catch {
                    os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                        .error("Pillie QA sound-shared could not write its file: \(error.localizedDescription, privacy: .public)")
                }
            }
        case "/request-notification-permission":
            // QA control (#168): surface the system notification prompt on
            // installs seeded past onboarding, where the real permission step
            // never ran and scheduling would otherwise be silently dropped.
            NotificationManager.shared.requestAuthorization()
        case "/dump-pending-notifications":
            // QA control (#168): print every pending notification request to
            // OSLog so scheduled reminders/warnings are verifiable on the
            // simulator. Stream with:
            //   log stream --predicate 'subsystem == "com.idrisskone.pillie"' --level debug
            let grantDescription = SubscriptionManager.shared.trialGrantDate?.description ?? "none"
            UNUserNotificationCenter.current().getNotificationSettings { settings in
                os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                    .debug("Pillie QA auth status: \(settings.authorizationStatus.rawValue, privacy: .public) trialGrant=\(grantDescription, privacy: .public)")
            }
            UNUserNotificationCenter.current().getPendingNotificationRequests { requests in
                let logger = os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                logger.debug("Pillie QA pending requests: \(requests.count, privacy: .public)")
                for request in requests.sorted(by: { $0.identifier < $1.identifier }) {
                    let fireDate = (request.trigger as? UNCalendarNotificationTrigger)?.nextTriggerDate()
                    logger.debug(
                        "Pillie QA pending: \(request.identifier, privacy: .public) fire=\(fireDate?.description ?? "-", privacy: .public) category=\(request.content.categoryIdentifier, privacy: .public) title=\(request.content.title, privacy: .public) body=\(request.content.body, privacy: .public)"
                    )
                }
            }
        case "/intervention-seed":
            // QA control (#161): record N shield intercepts exactly as the
            // shield extension does, so the foreground flush is demoable
            // without firing a real shield (simulator Screen Time is not
            // trusted). Background and reopen the app to trigger the flush.
            let count = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "count" })?.value.flatMap(Int.init) ?? 5
            let state = BlockerInterventionSharedState()
            for _ in 0..<max(0, count) { state.recordIntercept() }
        case "/update-trial-announcement":
            // QA shortcut (#165): pre-seed the onboarded-free existing-user state —
            // onboarding complete, no entitlement, no trial grant, update window
            // open. Relaunch the app after opening this link: the next launch
            // grants the trial, fires `trial_granted` (source: update), and shows
            // the one-time announcement sheet.
            SubscriptionManager.shared.setPlusForTesting(false)
            SubscriptionManager.shared.debugOverrideTrialGrantDate(nil)
            UserDefaults.standard.removeObject(forKey: ExistingUserTrialGrant.handledStorageKey)
            UserDefaults.standard.set(false, forKey: OnboardingFlow.selectedFreePlanStorageKey)
            UserDefaults.standard.set(OnboardingFlow.Step.complete.rawValue, forKey: OnboardingFlow.stepStorageKey)
        case "/honest-paywall":
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            let board = queryItems?.first(where: { $0.name == "board" })?.value
            switch board {
            case "duringTrial", "c1":
                DebugQA.apply(.trialActive, store: store)
                DispatchQueue.main.async {
                    NotificationCenter.default.post(
                        name: .pillieDebugPresentHonestPaywall,
                        object: "duringTrial"
                    )
                }
            case "settingsFree", "c3":
                DebugQA.apply(.existingUserTrialAnnouncement, store: store)
                DispatchQueue.main.async {
                    NotificationCenter.default.post(
                        name: .pillieDebugPresentHonestPaywall,
                        object: "settingsFree"
                    )
                }
            case "trialEndedReturningHard", "c2c":
                DebugQA.apply(.trialExpiredNewUserReturning, store: store)
            case "trialEndedReturningLegacy", "c2b":
                DebugQA.apply(.trialExpiredGrandfatherReturning, store: store)
            default:
                break
            }
            // `success=annual|monthly|lifetime|restored|trial` plays the success screen.
            if let success = queryItems?.first(where: { $0.name == "success" })?.value {
                UserDefaults.standard.set(success, forKey: HonestPaywallScreen.debugSuccessStateKey)
            }
        case "/trial-end-paywall":
            // QA shortcut (#169): Home with an expired trial, so the Trial-End
            // Paywall auto-presents. Reuses the developer-menu scenarios, which
            // age the trial by active pill days. `terms=soft` is the closable
            // pre-cutover wall (anything else is the hard wall), `cohort=blocker`
            // the loss-framed blocker cohort, `success=1` (or a plan, as on
            // /honest-paywall) the post-purchase state, `subscriber=1` an active Plus entitlement.
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            func query(_ name: String) -> String? {
                queryItems?.first(where: { $0.name == name })?.value
            }
            let blocker = query("cohort") == "blocker"
            let scenario: DebugQAScenario = switch (query("terms") == "soft", blocker) {
            case (false, true): .trialExpiredNewUserBlocker
            case (false, false): .trialExpiredNewUserReminder
            case (true, true): .trialExpiredGrandfatherBlocker
            case (true, false): .trialExpiredGrandfatherReminder
            }
            DebugQA.apply(scenario, store: store)
            if let success = query("success") {
                UserDefaults.standard.set(success, forKey: HonestPaywallScreen.debugSuccessStateKey)
            }
            if query("subscriber") == "1" {
                SubscriptionManager.shared.setPlusForTesting(true)
            }
        case "/trial-end-extend":
            // QA shortcut (ENG-172): the hard Trial-End Paywall rises straight
            // into the one-time extend offer, as after `trigger=cancel` (Apple
            // sheet cancelled) or `trigger=restore` (restore found nothing).
            // `notifications=off` shows the last-day row; `clear=1` resets
            // the offer to unseen. `arm=default|v2` serves that price-test
            // arm's `extend` package; `arm=none` goes back to the Test Store
            // offering, which has none, so no card (ENG-325). The arm sticks
            // across launches until `arm=none`.
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            func query(_ name: String) -> String? {
                queryItems?.first(where: { $0.name == name })?.value
            }
            if query("clear") == "1" {
                KeychainTrialEndExtendOfferStore().clear()
            }
            if let arm = query("arm") {
                if TrialEndExtendDebugArm(rawValue: arm) != nil {
                    UserDefaults.standard.set(arm, forKey: HonestPaywallScreen.debugExtendArmKey)
                } else {
                    UserDefaults.standard.removeObject(forKey: HonestPaywallScreen.debugExtendArmKey)
                }
            }
            switch query("notifications") {
            case "on": NotificationPermission.shared.debugRemindersAllowedOverride = true
            case "off": NotificationPermission.shared.debugRemindersAllowedOverride = false
            default: NotificationPermission.shared.debugRemindersAllowedOverride = nil
            }
            // `trigger=none` raises nothing, so the real cancel or restore
            // path raises the card.
            if let trigger = query("trigger"), trigger == "cancel" || trigger == "restore" {
                UserDefaults.standard.set(trigger, forKey: HonestPaywallScreen.debugExtendTriggerKey)
            }
            DebugQA.apply(.trialExpiredNewUserReminder, store: store)
        case "/winback-open":
            // QA control (ENG-173): the simulator cannot tap a banner, so run
            // the win-back tap for `slot=1|2|4`. `variant` defaults to the
            // slot's reminder-only line. Pair with /trial-end-paywall.
            let queryItems = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems
            guard let slot = queryItems?.first(where: { $0.name == "slot" })?.value
                .flatMap(Int.init)
                .flatMap(WinbackSlot.init(rawValue:))
            else {
                os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                    .error("Pillie QA winback-open ignored: slot must be 1, 2 or 4")
                return
            }
            let fallback: WinbackVariant = switch slot {
            case .expiryDay, .dayAfter: .reminder
            case .lastNote: .days
            }
            let variant = queryItems?.first(where: { $0.name == "variant" })?.value
                .flatMap(WinbackVariant.init(rawValue:)) ?? fallback
            WinbackRouter.shared.open(slot: slot, variant: variant)
        case "/restore-outcome":
            // QA fault injection (ENG-74): `restore()` returns this outcome
            // without calling RevenueCat. `restored` also grants Plus.
            let result = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "result" })?.value
            switch result {
            case "error":
                SubscriptionManager.shared.debugRestoreOutcome = .failed(
                    RestoreFailure(error: URLError(.notConnectedToInternet))
                )
            case "none":
                SubscriptionManager.shared.debugRestoreOutcome = .noActivePurchase
            case "restored":
                SubscriptionManager.shared.debugRestoreOutcome = .restored
            case "clear":
                SubscriptionManager.shared.debugRestoreOutcome = nil
            default:
                os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                    .error("Pillie QA restore-outcome ignored unreadable result=\(result ?? "nil", privacy: .public)")
            }
        case "/purchase-outcome":
            // QA fault injection (ENG-325): `purchase(_:)` ends this way
            // without RevenueCat and logs the product it was asked for.
            // `cancelled` is Apple's sheet closed, `trial` a free-trial purchase
            // that turns Plus on, `clear` goes back to RevenueCat.
            let result = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "result" })?.value
            switch result {
            case "cancelled":
                SubscriptionManager.shared.debugPurchaseOutcome = .cancelled
            case "trial":
                SubscriptionManager.shared.debugPurchaseOutcome = .trial
            default:
                SubscriptionManager.shared.debugPurchaseOutcome = nil
            }
        case "/paywall-lifetime":
            // QA (ENG-155): show a Lifetime tile at this price; `clear` removes it.
            let price = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "price" })?.value
            if let price, price != "clear" {
                UserDefaults.standard.set(price, forKey: HonestPaywallScreen.debugLifetimeDisplayKey)
            } else {
                UserDefaults.standard.removeObject(forKey: HonestPaywallScreen.debugLifetimeDisplayKey)
            }
        case "/paywall-prices":
            // QA: `store=us` shows Year and Month at the App Store's US prices
            // in place of the Test Store's; anything else goes back.
            let store = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "store" })?.value
            UserDefaults.standard.set(store == "us", forKey: HonestPaywallScreen.debugUSStorePricesKey)
        case "/pack-card":
            packCardGalleryCard = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "card" })?.value
            showsPackCardGallery = true
        case "/countdown-card":
            countdownCardGalleryCard = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?.first(where: { $0.name == "card" })?.value
            showsCountdownCardGallery = true
        case "/icons":
            iconGalleryRoute = PillieIconGalleryView.Route(url: url)
        case "/plants":
            plantGalleryRoute = GardenPlantGalleryView.Route(url: url)
        case "/routine-day":
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            guard
                let method = query.first(where: { $0.name == "method" })?.value.flatMap(RoutineDialMethod.init(rawValue:)),
                let day = query.first(where: { $0.name == "day" })?.value.flatMap(Int.init)
            else {
                os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                    .error("Pillie QA routine-day ignored unreadable query \(url.query ?? "nil", privacy: .public)")
                return
            }
            DebugQA.applyRoutineDay(method.contraceptiveMethod, cycleDay: day, store: store)
            reconcileScreenTimeState()
        case "/early-gift":
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? { query.first { $0.name == name }?.value }
            DebugQA.applyEarlyGift(
                day: value("day").flatMap(Int.init) ?? 0,
                hasCode: value("code") != "0",
                claims: value("claimed") == "1",
                keepsTrialGrant: value("grant") != "0",
                store: store
            )
            reconcileScreenTimeState()
        case "/pill-pack":
            // QA shortcut: an onboarded Plus pill user on any pack, at cycle day `day`.
            let query = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> Int? { query.first(where: { $0.name == name })?.value.flatMap(Int.init) }
            guard let active = value("active") else {
                os.Logger(subsystem: "com.idrisskone.pillie", category: "qa")
                    .error("Pillie QA pill-pack ignored unreadable query \(url.query ?? "nil", privacy: .public)")
                return
            }
            let breakKind: PackRegimen.BreakKind = query.first(where: { $0.name == "kind" })?.value == "none" ? .noPills : .sugarPills
            DebugQA.applyPillPack(
                PackRegimen(activeDays: active, breakDays: value("break") ?? 0, breakKind: breakKind),
                cycleDay: value("day") ?? 1,
                store: store
            )
            reconcileScreenTimeState()
        case "/history-state":
            let state = URLComponents(url: url, resolvingAgainstBaseURL: false)?
                .queryItems?
                .first(where: { $0.name == "state" })?
                .value ?? "board"
            SubscriptionManager.shared.setPlusForTesting(true)
            DebugQA.applyHistoryState(state, store: store)
        case "/history-fold":
            // QA control (ENG-269): `p` holds the History fold at a progress between 0
            // (the month open) and 1 (folded to the week), for motion frames. `rm=1`
            // makes the fold behave as it does with Reduce Motion, `rm=0` undoes it.
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            var info: [String: Any] = [:]
            if let progress = items.first(where: { $0.name == "p" })?.value.flatMap(Double.init) {
                info["progress"] = progress
            }
            if let reduced = items.first(where: { $0.name == "rm" })?.value {
                info["reduceMotion"] = reduced == "1"
            }
            NotificationCenter.default.post(name: .pillieHistoryFold, object: nil, userInfo: info)
        case "/whats-new":
            // QA control: `version=3.0|off` runs the app as that marketing
            // version (relaunch to take effect at launch), `seen=clear|<v>`
            // sets the last seen version, and `release=<name>` puts up that
            // panel now (WhatsNewDebugFixtures). `button=done` opens it the
            // way Settings does. Presenting from here never marks it seen.
            let items = URLComponents(url: url, resolvingAgainstBaseURL: false)?.queryItems ?? []
            func value(_ name: String) -> String? { items.first { $0.name == name }?.value }
            if let version = value("version") {
                if AppVersion(version) != nil {
                    UserDefaults.standard.set(version, forKey: WhatsNewSeenVersion.debugAppVersionKey)
                } else {
                    UserDefaults.standard.removeObject(forKey: WhatsNewSeenVersion.debugAppVersionKey)
                }
            }
            if let seen = value("seen") {
                if let version = AppVersion(seen) {
                    WhatsNewSeenVersion.markSeen(version)
                } else {
                    UserDefaults.standard.removeObject(forKey: WhatsNewSeenVersion.storageKey)
                }
            }
            if let name = value("release"), let release = WhatsNewDebugFixtures.release(named: name) {
                let presentation = WhatsNewPresentation(
                    release: release,
                    source: value("button") == "done" ? .settings : .preview
                )
                DispatchQueue.main.async {
                    NotificationCenter.default.post(name: .pillieDebugPresentWhatsNew, object: presentation)
                }
            }
        case "/review-ask":
            ReviewAskDebug.apply(url, store: store)
            reconcileScreenTimeState()
        default:
            return
        }
    }

    private func applyDebugLanguage(from url: URL) {
        guard let lang = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "lang" })?
            .value,
              let language = AppLanguage(rawValue: lang)
        else { return }
        languagePreference.selection = language
    }

    /// `picks=4,2` stands in for 4 picked apps and 2 categories, which the simulator cannot pick.
    private func applyDebugBlockingPicks(from url: URL) {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "picks" })?.value else { return }
        let counts = value.split(separator: ",").compactMap { Int($0) }
        AppBlockingManager.shared.debugSelectionCountOverride = counts.first
        AppBlockingManager.shared.debugCategoryCountOverride = counts.count > 1 ? counts[1] : 0
        AppBlockingManager.shared.debugSampleIconSide = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?.first(where: { $0.name == "icon" })?.value
            .flatMap(Double.init).map { CGFloat($0) }
    }

    /// `trialDays=active|calendar` picks which ENG-242 trial rule the install follows.
    private func applyDebugTrialDayRule(from url: URL) {
        let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "trialDays" })?
            .value
        let rule: TrialDayRule? = switch value {
        case "active": .activeDays
        case "calendar": .calendarDays
        default: nil
        }
        guard let rule else { return }
        SubscriptionManager.shared.debugSetTrialDayRule(rule)
    }

    /// `paywallConcept=<arm>` pins the paywall_concept_v1 flag value
    /// for every paywall opened from here on. `paywallConcept=none` drops the
    /// pin so the flag decides.
    private func applyDebugPaywallConcept(from url: URL) {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "paywallConcept" })?
            .value
        else { return }
        UserDefaults.standard.set(
            PaywallConcept(rawValue: value)?.rawValue,
            forKey: PaywallConceptExperiment.flag.debugPinKey
        )
    }

    /// `trialLength=seven_days|control` pins the trial_length_v1 flag value:
    /// the onboarding grant takes it, and a running trial's stored length
    /// follows. An active-day install stays at 14 days, as in production.
    /// `trialLength=none` drops the pin so the flag decides the next grant.
    private func applyDebugTrialLength(from url: URL) {
        guard let value = URLComponents(url: url, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first(where: { $0.name == "trialLength" })?
            .value
        else { return }
        guard let length = TrialLength(rawValue: value) else {
            UserDefaults.standard.removeObject(forKey: TrialLengthExperiment.flag.debugPinKey)
            return
        }
        UserDefaults.standard.set(length.rawValue, forKey: TrialLengthExperiment.flag.debugPinKey)
        SubscriptionManager.shared.debugSetTrialLength(TrialLengthEnrollment.current().length)
        reconcileScreenTimeState()
    }
    #endif
}

enum SubscriptionLaunchPolicy {
    static func shouldConfigureRevenueCat(isRunningTests: Bool) -> Bool {
        !isRunningTests
    }

    /// Hosted tests never read the simulator Keychain: a Reverse Trial granted
    /// during manual QA would otherwise leak Plus Access into free-user tests.
    static func trialGrantStore(isRunningTests: Bool) -> TrialGrantStoring {
        isRunningTests ? InMemoryTrialGrantStore() : KeychainTrialGrantStore()
    }
}

enum TrialAccessLifecycle {
    enum Event {
        case calendarDayChanged
        case significantTimeChanged
    }

    static func handle(
        _ event: Event,
        refreshAccess: () -> Void,
        reconcileProtection: () -> Void
    ) {
        switch event {
        case .calendarDayChanged, .significantTimeChanged:
            refreshAccess()
            reconcileProtection()
        }
    }

    @discardableResult
    static func handleForeground(
        isOnboardingActive: Bool,
        refreshAccess: () -> Void,
        reconcileProtection: () -> Void
    ) -> Bool {
        refreshAccess()
        reconcileProtection()
        return !isOnboardingActive
    }
}

class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    static var store: PillStore?
    #if DEBUG
    private var memoryWarningObserver: NSObjectProtocol?
    #endif

    private static let bgTaskID = "com.idrisskone.pillie.screentime-reconcile"
    private static var didReportBackgroundTaskScheduleFailure = false
    private static var isRunningTests: Bool {
        ProcessRuntime.isRunningTests
    }

    func application(_ application: UIApplication, didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil) -> Bool {
        UNUserNotificationCenter.current().delegate = self

        // Register BGAppRefreshTask as fallback for Screen Time reconciliation
        if !Self.isRunningTests {
            // The handler reads the store, which lives on the main thread.
            BGTaskScheduler.shared.register(forTaskWithIdentifier: Self.bgTaskID, using: .main) { task in
                guard let refreshTask = task as? BGAppRefreshTask else { return }
                self.handleScreenTimeReconcileTask(refreshTask)
            }
        }

        #if DEBUG
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main
        ) { _ in
            let uptime = String(format: "%.1f", ProcessInfo.processInfo.systemUptime)
            print("Pillie DEBUG memory warning received at uptime \(uptime)s")
        }
        #endif

        // Configure AppsFlyer attribution. Keys/delegate are set here so they are in
        // place before the first didBecomeActive; configure() registers the observer
        // that sends the launch. Skipped during XCTest (no network in tests; avoids
        // the @MainActor deinit instability on the Xcode 27 beta).
        if !Self.isRunningTests {
            AppsFlyerManager.shared.configure()
        }

        // Reminder sound files a killed launch left behind. Only day-old
        // items go, so a file being opened right now is safe.
        if !Self.isRunningTests {
            Task(priority: .utility) { await SoundFileSweep.run(now: .now) }
        }

        return true
    }

    deinit {
        #if DEBUG
        if let memoryWarningObserver {
            NotificationCenter.default.removeObserver(memoryWarningObserver)
        }
        #endif
    }

    // Show notifications even when the app is in the foreground
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        recordTrialWarningDeliveryIfNeeded(userInfo: notification.request.content.userInfo)
        recordSmartReminderFireIfNeeded(request: notification.request)
        // Foreground fallback: shield when a reminder fires while the app is open
        Self.store?.reconcileBlocking()
        completionHandler([.banner, .sound])
    }

    /// Records `trial_expiry_warning_sent` with `day: 10 | 13 | 15` (15 is the
    /// expiry-day notice) when a trial notice is delivered (foreground) or
    /// handled (tapped), at most once per day value, so a banner later tapped
    /// never double-counts (#168).
    private func recordTrialWarningDeliveryIfNeeded(userInfo: [AnyHashable: Any]) {
        let defaults = UserDefaults.standard
        let sentDays = defaults.array(forKey: TrialExpiryWarningDelivery.sentDaysStorageKey) as? [Int] ?? []
        guard let day = TrialExpiryWarningDelivery.day(fromUserInfo: userInfo, alreadySentDays: sentDays) else {
            return
        }
        defaults.set(sentDays + [day], forKey: TrialExpiryWarningDelivery.sentDaysStorageKey)
        ProductAnalyticsTelemetry.live.trialExpiryWarningSent(day: day)
    }

    private func recordSmartReminderFireIfNeeded(request: UNNotificationRequest) {
        let defaults = UserDefaults.standard
        let recordedIdentifiers = defaults.stringArray(
            forKey: SmartReminderDelivery.firedRequestIdentifiersStorageKey
        ) ?? []
        let requestKind = request.content.userInfo[SmartReminderDelivery.requestKindKey] as? String
        guard SmartReminderDelivery.shouldRecordFire(
            requestIdentifier: request.identifier,
            requestKind: requestKind,
            alreadyRecordedRequestIdentifiers: recordedIdentifiers
        ) else { return }

        // Request ids contain only Pillie's own kind/day/timestamp tokens. Keep a
        // small rolling dedupe window locally; the identifier is never captured.
        defaults.set(
            Array((recordedIdentifiers + [request.identifier]).suffix(64)),
            forKey: SmartReminderDelivery.firedRequestIdentifiersStorageKey
        )
        ProductAnalyticsTelemetry.live.smartReminderRetryFired()
    }

    private func recordSmartReminderOutcomeIfNeeded(response: UNNotificationResponse) {
        let requestKind = response.notification.request.content.userInfo[
            SmartReminderDelivery.requestKindKey
        ] as? String
        guard let outcome = SmartReminderDelivery.outcome(
            requestKind: requestKind,
            actionIdentifier: response.actionIdentifier,
            markTakenActionIdentifier: NotificationManager.shared.markTakenAction,
            defaultActionIdentifier: UNNotificationDefaultActionIdentifier
        ) else { return }
        ProductAnalyticsTelemetry.live.smartReminderOutcome(outcome)
    }

    // Handle notification action buttons
    func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        recordTrialWarningDeliveryIfNeeded(userInfo: response.notification.request.content.userInfo)
        recordSmartReminderFireIfNeeded(request: response.notification.request)
        recordSmartReminderOutcomeIfNeeded(response: response)
        if response.actionIdentifier == UNNotificationDefaultActionIdentifier {
            let userInfo = response.notification.request.content.userInfo
            if let winback = WinbackPayload.push(from: userInfo) {
                WinbackRouter.shared.open(slot: winback.slot, variant: winback.variant)
            }
            if let planEnd = PlanEndNoticeTap.kind(from: userInfo) {
                PlanEndNoticeTap.open(planEnd)
            }
        }

        guard let store = Self.store else {
            completionHandler()
            return
        }

        switch response.actionIdentifier {
        case NotificationManager.shared.markTakenAction:
            NotificationManager.shared.handleMarkTakenAction(store: store, response: response)
        case UNNotificationDefaultActionIdentifier:
            // User tapped the notification banner — shield now if the dose is due
            store.reconcileBlocking()
        default:
            break
        }
        completionHandler()
    }

    // MARK: - BGAppRefreshTask

    private func handleScreenTimeReconcileTask(_ task: BGAppRefreshTask) {
        guard let store = Self.store else {
            task.setTaskCompleted(success: false)
            return
        }

        // The app may have slept through a day change or a time zone move.
        store.refreshDayContextIfNeeded()
        store.reconcileBlocking()
        NotificationManager.shared.rescheduleFromStore(store)

        task.setTaskCompleted(success: true)

        // Re-schedule for next opportunity
        Self.scheduleScreenTimeReconcileTask()
    }

    static func scheduleScreenTimeReconcileTask() {
        guard !isRunningTests else { return }
        let request = BGAppRefreshTaskRequest(identifier: bgTaskID)
        request.earliestBeginDate = Date(timeIntervalSinceNow: 15 * 60) // 15 min
        do {
            try BGTaskScheduler.shared.submit(request)
        } catch {
            os_log(.error, "Pillie BGTask schedule error: %{public}@", error.localizedDescription)
            guard !didReportBackgroundTaskScheduleFailure else { return }
            didReportBackgroundTaskScheduleFailure = true
            ProductAnalyticsTelemetry.live.backgroundTaskScheduleFailed(error)
        }
    }
}
