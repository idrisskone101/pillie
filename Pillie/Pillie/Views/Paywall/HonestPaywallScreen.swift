//
//  HonestPaywallScreen.swift
//  Pillie
//

import SwiftUI
import RevenueCat

struct HonestPaywallScreen: View {
    @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
    @Environment(\.locale) private var locale
    @Environment(PillStore.self) private var store

    let board: HonestPaywallBoard
    let surface: AnalyticsPaywallSurface
    let onDismiss: () -> Void
    var trialStats: TrialEndOwnStats? = nil
    var extendOfferStore: TrialEndExtendOfferStoring = KeychainTrialEndExtendOfferStore()
    /// App Review's link only: the free week card sells this plan, whatever the offering holds.
    var reviewExtendPackage: Package? = nil

    @State private var selection: PaywallPurchaseIntent = .subscribe(.year)
    @State private var offerings: Offerings?
    @State private var activeAlert: PaywallAlert?
    @State private var isPurchasing = false
    @State private var isRestoring = false
    @State private var success: PaywallSuccessContent?
    @State private var extendCandidate: TrialEndExtendCandidate?
    @State private var extendOffer: TrialEndExtendOffer?
    @State private var showsExtendOffer = false
    @State private var extendTelemetryMode: HonestPaywallTelemetryMode?
    /// Set once offerings and the extend candidate are in, so a win-back open
    /// that lands mid-load waits for the end of `.task` instead.
    @State private var isReadyForWinbackOpen = false

    private let subscriptionManager = SubscriptionManager.shared
    private let telemetry = ProductAnalyticsTelemetry.live
    private let plusFeedback = PlusPaywallInteractionFeedback(performanceTier: PerformanceTier.current)
    private let notificationPermission = NotificationPermission.shared
    private let winbackRouter = WinbackRouter.shared

    private var offeringsSnapshot: PaywallOfferingsSnapshot? {
        var snapshot = PaywallOfferingsSnapshot.parse(offerings?.current, sellsLifetime: board.concept == .lifetime)
        #if DEBUG
        if UserDefaults.standard.bool(forKey: Self.debugUSStorePricesKey) {
            snapshot = .fixture(
                annualDisplay: "$29.99",
                monthlyDisplay: "$4.99",
                lifetimeDisplay: snapshot?.lifetimeDisplay,
                annual: Decimal(string: "29.99")!,
                monthly: Decimal(string: "4.99")!,
                lifetime: snapshot?.lifetimePrice
            )
        }
        if let display = UserDefaults.standard.string(forKey: Self.debugLifetimeDisplayKey) {
            return snapshot?.withLifetimeDisplay(display)
        }
        #endif
        return snapshot
    }

    private var exposure: PaywallConceptAssignment? {
        board.exposure(with: offeringsSnapshot)
    }

    private var letsOutOnPlus: Bool {
        // App Review may already hold Plus from an earlier test purchase, and leaves by its own bar.
        surface != .appReview && board.chrome.letsOutOnPlus(
            hasEntitlement: subscriptionManager.hasEntitlement,
            isBusy: isPurchasing || isRestoring,
            showsSuccess: success != nil
        )
    }

    var body: some View {
        ZStack {
            // Behind every layer, so the pink holds still while one fades into the next.
            PaywallPinkTop()
            screenContent
        }
        .interactiveDismissDisabled(!board.chrome.allowsInteractiveDismiss)
        .onAppear {
            // First, so paywall_viewed already carries the arm.
            PaywallConceptEnrollment.expose(exposure)
            trackViewed()
        }
        .onChange(of: exposure) { _, exposure in
            PaywallConceptEnrollment.expose(exposure)
        }
        .task {
            subscriptionManager.configure()
            async let offeringsLoaded: Void = loadOfferings()
            async let permissionLoaded: Void = notificationPermission.refresh()
            await subscriptionManager.refreshStatus()
            await offeringsLoaded
            await prefetchExtendCandidate()
            await permissionLoaded
            isReadyForWinbackOpen = true
            consumeWinbackOpen()
            #if DEBUG
            presentDebugExtendOfferIfRequested()
            await presentDebugSuccessIfRequested()
            #endif
        }
        .onChange(of: winbackRouter.pendingOpen) { _, open in
            // The tap brought the app back with the wall already up.
            guard open != nil, isReadyForWinbackOpen else { return }
            consumeWinbackOpen()
        }
        .onChange(of: letsOutOnPlus) { _, letsOut in
            if letsOut { presentSuccess(.restored) }
        }
        .paywallAlert($activeAlert, surface: surface, onRetryRestore: restorePurchases)
        .task(id: success) {
            // Fires as the success screen starts to arrive, not on StoreKit's return.
            guard success != nil else { return }
            try? await Task.sleep(
                for: accessibilityReduceMotion ? PaywallSuccessMotion.reducedHapticDelay : PaywallSuccessMotion.hapticDelay
            )
            guard !Task.isCancelled else { return }
            plusFeedback.successfulPaidOutcome(accessibilityReduceMotion: accessibilityReduceMotion)
        }
    }

    private var screenContent: some View {
        ZStack {
            paywallLayout

            if let extendOffer {
                TrialEndExtendOfferScreen(
                    card: TrialEndExtendOfferCard.make(
                        offer: extendOffer,
                        remindersAllowed: notificationPermission.remindersAllowed,
                        calendar: .current,
                        locale: locale
                    ),
                    isPresented: showsExtendOffer,
                    isPurchasing: isPurchasing,
                    onStart: startExtendTrial,
                    onNotNow: declineExtendOffer
                )
            }

            if let success {
                PaywallSuccessScreen(content: success, onDone: onDismiss)
                    .transition(.opacity)
            }
        }
    }

    private var paywallLayout: some View {
        ClassicPaywallView(
            moment: board.moment,
            story: board.story,
            checkout: ClassicPaywallCheckoutBuilder.build(
                verb: board.ctaVerb,
                offerings: offeringsSnapshot,
                selection: selection,
                concept: board.concept,
                locale: locale
            ),
            isPurchasing: isPurchasing && !showsExtendOffer,
            onSelect: selectPlan,
            onPurchase: purchase,
            onRestore: restorePurchases,
            onDismiss: onDismiss,
            onContinueFree: board.chrome.showsContinueFree ? { continueFree() } : nil,
            isAway: showsExtendOffer || success != nil
        )
    }

    private func selectPlan(_ intent: PaywallPurchaseIntent) {
        withAnimation(.easeInOut(duration: 0.2)) {
            selection = intent
        }
        let plan = intent.pilliePlusPlan.analyticsPlan
        switch telemetryMode {
        case .trialEnd(let content):
            telemetry.trialEndPlanSelected(
                plan: plan,
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        case .surface:
            telemetry.paywallPlanSelected(
                plan: plan,
                isFromOnboarding: false,
                surface: surface
            )
        }
    }

    private func purchase(_ intent: PaywallPurchaseIntent) {
        guard let package = PaywallPurchaseBridge.package(for: intent, offerings: offerings) else {
            activeAlert = .purchaseError(CommercePresentation.offeringsUnavailableMessage(locale: locale))
            return
        }
        let plan = intent.pilliePlusPlan
        let response = plusFeedback.openPaywallOrStartPurchase(
            accessibilityReduceMotion: accessibilityReduceMotion
        )
        withAnimation(response.motionProfile.animation) { isPurchasing = true }
        // Captured before purchasing, as restore does: an active entitlement
        // ends the trial-end content and would drop the cohort.
        let mode = telemetryMode
        trackPurchaseStarted(plan: plan, mode: mode)

        Task {
            do {
                let outcome = try await subscriptionManager.purchase(package)
                trackPurchaseCompleted(plan: plan, mode: mode, outcome: outcome)
                presentSuccess(.purchased(plan: plan, product: package.storeProduct, outcome: outcome))
            } catch {
                plusFeedback.unsuccessfulPaidOutcome(accessibilityReduceMotion: accessibilityReduceMotion)
                if error.honestPaywallIsCancelledPurchase {
                    trackPurchaseCancelled(plan: plan, mode: mode)
                    presentExtendOffer(.sheetCancel, mode: mode)
                    await subscriptionManager.refreshStatus()
                } else {
                    trackPurchaseFailed(plan: plan, mode: mode, error: error)
                    activeAlert = .purchaseError(CommercePresentation.purchaseErrorMessage(error, locale: locale))
                }
            }
            withAnimation(response.motionProfile.animation) { isPurchasing = false }
        }
    }

    private func restorePurchases() {
        guard !isRestoring else { return }
        let response = plusFeedback.startRestore(accessibilityReduceMotion: accessibilityReduceMotion)
        withAnimation(response.motionProfile.animation) { isRestoring = true }
        // Captured before restoring: a restored entitlement ends the trial-end
        // content, and the finished event must keep the cohort it started with.
        let mode = telemetryMode
        trackRestoreStarted(mode)

        Task {
            let outcome = await subscriptionManager.restore()
            trackRestoreFinished(outcome, mode: mode)
            switch outcome {
            case .restored:
                presentSuccess(.restored)
            case .noActivePurchase:
                if !presentExtendOffer(.restoreEmpty, mode: mode) {
                    withAnimation(response.motionProfile.animation) {
                        activeAlert = .noSubscription
                    }
                }
            case .failed:
                activeAlert = .restoreError
            }
            withAnimation(response.motionProfile.animation) { isRestoring = false }
        }
    }

    private func continueFree() {
        if surface == .trialEnd {
            trackContinueFree()
        }
        onDismiss()
    }

    private func loadOfferings() async {
        do {
            offerings = try await subscriptionManager.fetchOfferings()
        } catch {
            telemetry.trackError(.offerings, error: error)
        }
    }

    // MARK: - Extend offer (ENG-172)

    /// Read ahead of any cancel, so the offer can show the moment StoreKit
    /// returns instead of waiting on an eligibility round trip. Only the
    /// offering this person was assigned is read (ENG-325).
    private func prefetchExtendCandidate() async {
        guard board.isTrialEnd,
              extendOfferStore.loadPhase().offers,
              let package = reviewExtendPackage ?? PaywallPurchaseBridge.extendPackage(current: extendOffering),
              let product = TrialEndExtendProduct(package: package),
              product.freeDays == TrialEndExtendOfferCard.supportedFreeDays
        else { return }
        let eligibility = await extendEligibility(for: package)
        extendCandidate = TrialEndExtendCandidate(package: package, product: product, eligibility: eligibility)
    }

    private var extendOffering: Offering? {
        #if DEBUG
        if let raw = UserDefaults.standard.string(forKey: Self.debugExtendArmKey),
           let arm = TrialEndExtendDebugArm(rawValue: raw) {
            return arm.offering
        }
        #endif
        return offerings?.current
    }

    private func extendEligibility(for package: Package) async -> TrialEndExtendEligibility {
        // A sandbox account that already bought Plus would hide the card from App Review.
        if reviewExtendPackage != nil { return .eligible }
        #if DEBUG
        // The arm fixture is not a store product, so RevenueCat cannot check it.
        if UserDefaults.standard.string(forKey: Self.debugExtendArmKey) != nil { return .eligible }
        #endif
        return await subscriptionManager.extendOfferEligibility(for: package.storeProduct)
    }

    /// Shows the one-time card in place of the plans. Returns false when any
    /// gate withholds it, so the caller keeps its usual outcome.
    @discardableResult
    private func presentExtendOffer(_ trigger: TrialEndExtendTrigger, mode: HonestPaywallTelemetryMode) -> Bool {
        guard let extendCandidate,
              let offer = TrialEndExtendOfferDecision.offer(
                  trigger: trigger,
                  isTrialEndBoard: board.isTrialEnd,
                  phase: extendOfferStore.loadPhase(),
                  eligibility: extendCandidate.eligibility,
                  product: extendCandidate.product,
                  now: Date(),
                  calendar: .current
              )
        else { return false }
        extendOfferStore.record(.present)
        extendTelemetryMode = mode
        extendOffer = offer
        showsExtendOffer = true
        if case .trialEnd(let content) = mode {
            telemetry.trialEndExtendOfferShown(
                trigger: trigger,
                offering: offer.product.offeringID,
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        }
        return true
    }

    private func startExtendTrial() {
        guard let offer = extendOffer, let package = extendCandidate?.package else {
            activeAlert = .purchaseError(CommercePresentation.offeringsUnavailableMessage(locale: locale))
            return
        }
        let response = plusFeedback.openPaywallOrStartPurchase(
            accessibilityReduceMotion: accessibilityReduceMotion
        )
        withAnimation(response.motionProfile.animation) { isPurchasing = true }

        Task {
            do {
                let outcome = try await subscriptionManager.purchase(package)
                extendOfferStore.record(.accept)
                trackExtend(offer, telemetry.trialEndExtendOfferAccepted)
                // The wall's convert funnel counts trial starts, so the free
                // week has to land there too.
                if let extendTelemetryMode {
                    trackPurchaseCompleted(plan: .annual, mode: extendTelemetryMode, outcome: outcome)
                }
                scheduleExtendReminder(for: offer)
                presentSuccess(.purchased(plan: .annual, product: package.storeProduct, outcome: outcome))
            } catch {
                plusFeedback.unsuccessfulPaidOutcome(accessibilityReduceMotion: accessibilityReduceMotion)
                if error.honestPaywallIsCancelledPurchase {
                    // Backing out of Apple's sheet for the free week counts as
                    // a no, and a no is final.
                    declineExtendOffer()
                } else {
                    telemetry.trackError(.purchase, error: error)
                    activeAlert = .purchaseError(CommercePresentation.purchaseErrorMessage(error, locale: locale))
                }
            }
            withAnimation(response.motionProfile.animation) { isPurchasing = false }
        }
    }

    private func declineExtendOffer() {
        guard let offer = extendOffer, showsExtendOffer else { return }
        extendOfferStore.record(.decline)
        trackExtend(offer, telemetry.trialEndExtendOfferDismissed)
        showsExtendOffer = false
        // Drop the offer once it has faded out, so VoiceOver cannot reach it
        // over the plans.
        Task {
            try? await Task.sleep(for: .milliseconds(400))
            extendOffer = nil
        }
    }

    /// The timeline is rebuilt from the purchase moment: Apple starts the free
    /// week when she confirms, which can be a day after the offer came up.
    private func scheduleExtendReminder(for offer: TrialEndExtendOffer) {
        guard let timeline = TrialEndExtendTimeline(
            start: Date(),
            freeDays: offer.product.freeDays,
            calendar: .current
        ) else { return }
        NotificationManager.shared.scheduleTrialEndExtendReminder(
            for: TrialEndExtendOffer(trigger: offer.trigger, product: offer.product, timeline: timeline)
        )
    }

    private func trackExtend(
        _ offer: TrialEndExtendOffer,
        _ event: (TrialEndExtendTrigger, String, TrialEndPaywallCohort, TrialEndAccessTerms, TrialTermsCohort?) -> Void
    ) {
        guard case .trialEnd(let content) = extendTelemetryMode else { return }
        event(offer.trigger, offer.product.offeringID, content.cohort, content.terms, content.termsCohort)
    }

    #if DEBUG
    /// `pillie://debug/trial-end-extend?trigger=cancel|restore`: open straight
    /// into the offer, through the same gates as a real cancel or empty restore.
    private func presentDebugExtendOfferIfRequested() {
        let defaults = UserDefaults.standard
        guard let raw = defaults.string(forKey: Self.debugExtendTriggerKey) else { return }
        defaults.removeObject(forKey: Self.debugExtendTriggerKey)
        presentExtendOffer(raw == "restore" ? .restoreEmpty : .sheetCancel, mode: telemetryMode)
    }
    #endif

    // MARK: - Win-back open (ENG-173)

    /// A tapped win-back push lands here once the wall is loaded, so the view
    /// is reported as one the push opened.
    private func consumeWinbackOpen() {
        guard surface != .appReview, board.isTrialEnd, let open = winbackRouter.takePendingOpen() else { return }
        if case .trialEnd(let content) = telemetryMode {
            telemetry.trialEndPaywallViewed(
                fromWinback: open,
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        }
    }

    // MARK: - Success

    /// Every purchase and restore lands here.
    private func presentSuccess(_ receipt: PaywallSuccessReceipt) {
        let now = Date()
        showsExtendOffer = false
        let content = PaywallSuccessContent.make(
            receipt: receipt,
            isReturning: board.isTrialEnd || receipt == .restored,
            opensFromSettings: surface == .settingsSubscription,
            reminder: .live(store: store, now: now, calendar: .current),
            now: now,
            calendar: .current,
            locale: locale
        )
        withAnimation(PaywallSuccessMotion.entrance(reduceMotion: accessibilityReduceMotion)) {
            success = content
        }
    }

    #if DEBUG
    /// `success=annual|monthly|lifetime|restored|trial` on the paywall QA links:
    /// play the success screen once the paywall's entrance has settled.
    private func presentDebugSuccessIfRequested() async {
        let defaults = UserDefaults.standard
        guard let raw = defaults.string(forKey: Self.debugSuccessStateKey) else { return }
        defaults.removeObject(forKey: Self.debugSuccessStateKey)
        try? await Task.sleep(for: .seconds(1.2))
        presentSuccess(.debugSample(raw))
    }
    #endif

    private var telemetryMode: HonestPaywallTelemetryMode {
        HonestPaywallTelemetry.mode(
            board: board,
            // App Review's link is never part of the trial-end funnel.
            trialEndContent: surface == .appReview ? nil : trialEndTelemetryContent
        )
    }

    private var trialEndTelemetryContent: TrialEndPaywallContent? {
        TrialEndPaywallContent.make(
            state: subscriptionManager.plusAccessState,
            blockerConfigSaved: AppBlockingManager.shared.hasAppsSelected,
            stats: trialStats ?? .none,
            calendar: .current,
            now: Date(),
            locale: locale,
            hardPaywallEnabled: subscriptionManager.hardPaywallEnabled,
            termsCohort: subscriptionManager.trialTermsCohort,
            earlyGift: subscriptionManager.earlyGiftPhase()
        )
    }

    // MARK: - Telemetry

    private func trackViewed() {
        switch telemetryMode {
        case .trialEnd(let content):
            // A win-back tap reports this view itself, with its slot.
            guard winbackRouter.freshPendingOpen() == nil else { return }
            telemetry.trialEndPaywallViewed(
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        case .surface:
            telemetry.paywallViewed(surface: surface)
        }
    }

    private func trackPurchaseStarted(plan: PilliePlusPlan, mode: HonestPaywallTelemetryMode) {
        switch mode {
        case .trialEnd(let content):
            telemetry.trialEndPurchaseStarted(
                plan: plan.analyticsPlan,
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        case .surface:
            telemetry.purchaseStarted(
                plan: plan.analyticsPlan,
                isFromOnboarding: false,
                surface: surface
            )
        }
    }

    private func trackPurchaseCompleted(plan: PilliePlusPlan, mode: HonestPaywallTelemetryMode, outcome: PurchaseOutcome) {
        switch mode {
        case .trialEnd(let content):
            switch outcome.conversionEvent {
            case .trialStarted:
                telemetry.trialEndTrialStarted(
                    plan: plan.analyticsPlan,
                    cohort: content.cohort,
                    terms: content.terms,
                    termsCohort: content.termsCohort
                )
            case .purchaseCompleted:
                telemetry.trialEndPurchaseCompleted(
                    plan: plan.analyticsPlan,
                    cohort: content.cohort,
                    terms: content.terms,
                    termsCohort: content.termsCohort
                )
            case nil:
                break
            }
        case .surface:
            if outcome.conversionEvent == .purchaseCompleted {
                telemetry.purchaseCompleted(
                    plan: plan.analyticsPlan,
                    isFromOnboarding: false,
                    surface: surface
                )
            } else if outcome.conversionEvent == .trialStarted {
                telemetry.trialStarted(
                    plan: plan.analyticsPlan,
                    isFromOnboarding: false,
                    surface: surface
                )
            }
        }
    }

    private func trackPurchaseCancelled(plan: PilliePlusPlan, mode: HonestPaywallTelemetryMode) {
        switch mode {
        case .trialEnd(let content):
            telemetry.trialEndPurchaseCancelled(
                plan: plan.analyticsPlan,
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        case .surface:
            telemetry.purchaseCancelled(
                plan: plan.analyticsPlan,
                isFromOnboarding: false,
                surface: surface
            )
        }
    }

    private func trackPurchaseFailed(plan: PilliePlusPlan, mode: HonestPaywallTelemetryMode, error: Error) {
        switch mode {
        case .trialEnd(let content):
            telemetry.trialEndPurchaseFailed(
                plan: plan.analyticsPlan,
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        case .surface:
            telemetry.purchaseFailed(
                plan: plan.analyticsPlan,
                isFromOnboarding: false,
                surface: surface
            )
        }
        telemetry.trackError(.purchase, error: error)
    }

    private func trackRestoreStarted(_ mode: HonestPaywallTelemetryMode) {
        switch mode {
        case .trialEnd(let content):
            telemetry.trialEndRestoreStarted(
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        case .surface:
            telemetry.restoreStarted(surface: surface)
        }
    }

    private func trackRestoreFinished(_ outcome: RestoreOutcome, mode: HonestPaywallTelemetryMode) {
        switch mode {
        case .trialEnd(let content):
            telemetry.trialEndRestoreFinished(
                outcome,
                cohort: content.cohort,
                terms: content.terms,
                termsCohort: content.termsCohort
            )
        case .surface:
            telemetry.restoreFinished(outcome, surface: surface)
        }
    }

    private func trackContinueFree() {
        guard case .trialEnd(let content) = telemetryMode else { return }
        telemetry.trialEndContinueFreeSelected(
            cohort: content.cohort,
            terms: content.terms,
            termsCohort: content.termsCohort
        )
    }
}

/// The extend plan the assigned offering serves, read before any cancel.
private struct TrialEndExtendCandidate {
    let package: Package
    let product: TrialEndExtendProduct
    let eligibility: TrialEndExtendEligibility
}

private extension Error {
    var honestPaywallIsCancelledPurchase: Bool {
        if let purchaseError = self as? SubscriptionPurchaseError,
           purchaseError == .userCancelled {
            return true
        }
        let nsError = self as NSError
        return nsError.domain == "RevenueCat.ErrorCode" && nsError.code == 1
    }
}
