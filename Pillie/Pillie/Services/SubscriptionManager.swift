//
//  SubscriptionManager.swift
//  Pillie
//

import Foundation
import OSLog
import RevenueCat

@Observable
final class SubscriptionManager: NSObject {
    static let shared = SubscriptionManager()

    // MARK: - Public State

    /// Plus Access (CONTEXT.md): the single predicate every Plus feature gates
    /// on — Plus entitlement OR active Reverse Trial. Recomputed through
    /// `refreshPlusAccess`, never written directly.
    private(set) var hasPlusAccess = false

    /// The raw RevenueCat `pillie_plus` entitlement. Only purchase/restore
    /// surfaces and paid-conversion analytics read this; feature gates must use
    /// `hasPlusAccess` so a Reverse Trial feels exactly like Plus (ADR 0007).
    private(set) var hasEntitlement = false

    /// The persisted Reverse Trial grant moment, if any (Keychain-backed).
    private(set) var trialGrantDate: Date?

    /// The time zone the trial was granted in. The trial counts from the grant's
    /// date there, so travel never moves its last day.
    private(set) var trialGrantZone: String?

    /// The pack rhythm and lived days of an active-day trial. A calendar-day
    /// trial has none and the clock counts every calendar day.
    private var trialDayLedger: TrialDayLedger?

    /// Which days this install's trial counts (ENG-242), recorded at launch.
    private(set) var trialDayRule: TrialDayRule = .calendarDays

    /// The trial_length_v1 length stored beside the grant. 14 days without one.
    private(set) var trialLength: TrialLength = .fourteenDays

    /// The immutable pre/post-cutover assignment persisted with the grant. It
    /// normally follows the grant instant, with a pre-cutover override for an
    /// existing installation that is explicitly grandfathered by issue #257.
    private(set) var trialTermsCohort: TrialTermsCohort?

    /// Whether the RevenueCat entitlement state has actually loaded this launch.
    /// `hasEntitlement` starts `false` before the first customer-info fetch, so
    /// the existing-user update grant (#165) must wait for this before deciding —
    /// otherwise a paying subscriber would be misread as free.
    private(set) var hasResolvedEntitlement = false

    /// The App Store storefront's country, ISO 3166-1 alpha-3 ("CAN"), as RevenueCat already
    /// reads it for purchases. Nil before RevenueCat is configured (hosted tests, no Apple account).
    var storefrontCountryCode: String? {
        Purchases.isConfigured ? Purchases.shared.storeFrontCountryCode : nil
    }

    /// Issue #257's remotely controlled cutover gate from the current RevenueCat
    /// offering metadata. The ratified hard-paywall default is enabled unless the
    /// dashboard explicitly sets `hard_paywall_enabled` to false. The flag can
    /// resolve after launch has planned reminders, so a value that flips this
    /// user's terms replans like an access change.
    private(set) var hardPaywallEnabled = true {
        didSet {
            if refreshTrialEndTerms() { onEntitlementChange?(hasPlusAccess) }
        }
    }

    /// The early gift, once a grandfathered install has been handed one
    /// (Keychain-backed, never restarted).
    private(set) var earlyGift: EarlyGift?

    /// The offer code from the current offering's metadata, nil when the key
    /// is missing or invalid: then there is no gift at all. Kept across
    /// launches so reminders planned before the offerings refresh agree with
    /// the last answer.
    private(set) var earlyGiftCode: EarlyGiftCode? = EarlyGiftCode(
        UserDefaults.standard.string(forKey: SubscriptionManager.earlyGiftCodeStorageKey)
    ) {
        didSet {
            guard oldValue != earlyGiftCode else { return }
            UserDefaults.standard.set(earlyGiftCode?.rawValue, forKey: Self.earlyGiftCodeStorageKey)
            guard earlyGift != nil else { return }
            refreshTrialEndTerms()
            onEntitlementChange?(hasPlusAccess)
        }
    }

    private static let earlyGiftCodeStorageKey = "earlyGiftCode"

    /// When her paid plan stops, from RevenueCat's last answer. Kept across
    /// launches so reminders planned before RevenueCat answers stop on the
    /// right day. Set through `apply(entitled:planEnd:)`, which replans.
    private(set) var planEnd: PlanEnd? = (
        UserDefaults.standard.object(forKey: SubscriptionManager.planEndStorageKey) as? Date
    ).map(PlanEnd.init(endsAt:)) {
        didSet {
            guard oldValue != planEnd else { return }
            UserDefaults.standard.set(planEnd?.endsAt, forKey: Self.planEndStorageKey)
        }
    }

    private static let planEndStorageKey = "planEndsAt"

    /// The terms this user's trial ends on. Only legacy (grandfathered) terms
    /// keep daily reminders free; an unknown cohort reads as hard paywall so no
    /// surface promises free reminders the app won't keep. Stored, not computed:
    /// a required early gift flips it at local midnight, and `refreshPlusAccess`
    /// (launch, foreground, day change) is where that flip is noticed.
    private(set) var trialEndTerms: TrialEndAccessTerms = .hardPaywall

    /// The install's cohort, with the stored install assignment for a user who
    /// was never granted a trial.
    var resolvedTermsCohort: TrialTermsCohort {
        trialTermsCohort ?? TrialInstallCohort.storedAssignment() ?? .postCutover
    }

    /// The gift when it governs this install: grandfathered, handed out, a
    /// code on offer, and the kill switch on. Nil rolls every surface back to
    /// legacy and hides the gift.
    var activeEarlyGift: EarlyGift? {
        earlyGiftGoverns ? earlyGift : nil
    }

    private var earlyGiftGoverns: Bool {
        hardPaywallEnabled && earlyGiftCode != nil && resolvedTermsCohort == .preCutover
    }

    /// A grandfathered install the gift governs but has not reached yet. The root hands
    /// it out once the splash clears, so the trial-end paywall waits for it.
    var earlyGiftIsDue: Bool {
        earlyGiftGoverns && earlyGift == nil
    }

    func earlyGiftPhase(now: Date = Date(), calendar: Calendar = .current) -> EarlyGift.Phase? {
        activeEarlyGift?.phase(now: now, calendar: calendar)
    }

    /// The gift screen is the wall: required, unclaimed. Reads the stored
    /// terms so the root re-renders when they flip at local midnight.
    var earlyGiftWallIsUp: Bool {
        !hasEntitlement && activeEarlyGift != nil && trialEndTerms == .hardPaywall
    }

    /// Returns whether the terms changed. Only a kill-switch flip replans
    /// from here: an access refresh reports its own change, and a gift's
    /// reminders are already planned to its required day.
    @discardableResult
    private func refreshTrialEndTerms(now: Date = Date()) -> Bool {
        let terms = HardPaywallPolicy.terms(
            for: resolvedTermsCohort,
            hardPaywallEnabled: hardPaywallEnabled,
            earlyGift: earlyGiftPhase(now: now)
        )
        guard terms != trialEndTerms else { return false }
        trialEndTerms = terms
        return true
    }

    /// Records the gift's start once. Later calls keep the first date.
    func startEarlyGift(now: Date = Date()) {
        guard earlyGift == nil else { return }
        trialGrantStore.saveEarlyGiftStart(now)
        earlyGift = EarlyGift(startedAt: now)
        onEntitlementChange?(hasPlusAccess)
    }

    /// Auto-presentation waits for this first launch refresh so a dashboard kill
    /// switch cannot briefly show the hard wall before RevenueCat responds.
    private(set) var hasResolvedHardPaywallConfiguration = false

    private(set) var isLoading = false

    /// Fired whenever Plus Access actually flips (purchase, churn, trial grant,
    /// trial expiry) or the trial-end terms flip (the dashboard kill switch),
    /// never on a no-op refresh. Wired at launch to re-plan Smart
    /// Reminders immediately so the change takes effect without waiting for the
    /// next natural reschedule (ADR 0004); blocking reconciles off the same hook.
    /// `@ObservationIgnored` because it is a side-effect hook, not observable UI state.
    @ObservationIgnored
    var onEntitlementChange: ((Bool) -> Void)?

    @ObservationIgnored
    private var trialGrantStore: TrialGrantStoring = SubscriptionLaunchPolicy.trialGrantStore(
        isRunningTests: ProcessRuntime.isRunningTests
    )

    /// The live RevenueCat attribution surface, set by `configure()` once
    /// `Purchases.configure(...)` has run and nil before it — which is what
    /// keeps every attribution write ordered after SDK configuration.
    /// Internal (not private) so tests can inject a recorder.
    @ObservationIgnored
    var attributionSink: RevenueCatAttributionSetting?

    // MARK: - Constants

    /// Debug builds (simulators, cloud QA Macs, Xcode device runs) talk to
    /// RevenueCat's Test Store app, so every fresh simulator no longer counts as
    /// a new customer in the App Store app's charts.
    #if DEBUG
    static let apiKey = "test_fBRbjQtUuDEIUjaRvtCapTZwOXh"
    #else
    static let apiKey = "appl_jAqXDkTjrIxXrqrDsPQInTuIsdp"
    #endif
    /// Every simulator signs in as the same RevenueCat customer. An anonymous
    /// ID would add a customer per fresh simulator, and cloud QA boots a new
    /// one per run. A Test Store purchase on any simulator therefore turns Plus
    /// on for all of them until it is refunded in the dashboard.
    #if targetEnvironment(simulator)
    static let appUserID: String? = "pillie-simulator"
    #else
    static let appUserID: String? = nil
    #endif
    nonisolated static let entitlementID = "pillie_plus"
    static let monthlyProductID = "com.idrisskone.pillie.plus.monthly"
    static let annualProductID = "com.idrisskone.pillie.plus.annual"
    static let lifetimeProductID = "com.idrisskone.pillie.plus.lifetime"
    /// The annual plans with a one-week free intro offer that the trial-end
    /// extend card sells (ENG-172, ENG-325): one per `price_test_v2` arm. The
    /// card buys whichever the current offering's `extend` package carries, and
    /// the renewal reminder stays only while one of these is the active free week.
    static let extendAnnualProductIDs: Set<String> = [
        "com.idrisskone.pillie.plus.annual.extend",
        "com.idrisskone.pillie.plus.annual.extend.v2",
    ]
    private var isConfigured = false

    /// False until `configure()` runs. Test hosts and pre-configure UI must not
    /// touch `Purchases.shared` — the SDK traps if it is read first.
    var isRevenueCatConfigured: Bool { isConfigured }

    #if DEBUG
    /// When set, customer-info refreshes keep the QA entitlement instead of
    /// letting a live RevenueCat fetch overwrite `setPlusForTesting`.
    private var debugEntitlementOverride: Bool?
    #endif

    private override init() {
        super.init()
        trialGrantDate = trialGrantStore.loadGrantDate()
        trialGrantZone = Self.grantZone(in: trialGrantStore, hasGrant: trialGrantDate != nil)
        trialDayLedger = trialGrantStore.loadDayLedger()
        trialDayRule = trialGrantStore.loadDayRule() ?? TrialDayRule.stored() ?? .calendarDays
        trialLength = trialGrantStore.loadTrialLength() ?? .fourteenDays
        if let storedCohort = trialGrantStore.loadTermsCohort() {
            trialTermsCohort = storedCohort
        } else if let trialGrantDate {
            trialTermsCohort = HardPaywallPolicy.cohort(forTrialGrantedAt: trialGrantDate)
        }
        earlyGift = trialGrantStore.loadEarlyGiftStart().map(EarlyGift.init(startedAt:))
        hasPlusAccess = plusAccessState.hasPlusAccess(calendar: .current, now: Date())
        refreshTrialEndTerms()
        if ProcessRuntime.isRunningTests {
            resolveStorefrontWithoutPurchases()
        }
    }

    var plusAccessState: PlusAccessState {
        let ledger = trialDayLedger?.moved(to: .current)
        return PlusAccessState(
            hasEntitlement: hasEntitlement,
            trialGrantDate: trialGrantDate,
            trialGrantZone: trialGrantZone,
            schedule: ledger?.schedule ?? .everyCalendarDay,
            trialLivedDays: ledger?.lived,
            trialLength: trialLength,
            planEnd: planEnd
        )
    }

    /// Adopts the current pack rhythm and rewrites Plus Access / `validUntil`.
    /// Call this before grant and on every pack or cycle edit. An active-day
    /// trial counts the new rhythm from today; earlier days stay counted under
    /// the rhythm they were lived with. A calendar-day install never builds a
    /// ledger, so its trial ignores the pack.
    func updateActiveDaySchedule(_ schedule: ActiveDaySchedule, now: Date = Date()) {
        let calendar = Calendar.current
        let previous = trialDayLedger
        if let trialGrantDate, let previous {
            trialDayLedger = previous.adopting(
                schedule,
                grantDay: StoredDay.day(of: trialGrantDate, writtenIn: trialGrantZone, calendar: calendar),
                calendar: calendar,
                now: now
            )
        } else if trialDayRule == .activeDays {
            trialDayLedger = TrialDayLedger(
                schedule: schedule,
                lived: nil,
                timeZoneIdentifier: calendar.timeZone.identifier
            )
        }
        if trialDayLedger != previous {
            saveTrialDayLedger()
        }
        refreshPlusAccess(now: now)
    }

    /// No pack is no rhythm: after a reinstall, before onboarding rebuilds the
    /// pack, a trial keeps counting with the rhythm saved beside its grant.
    func updateActiveDaySchedule(pack: PillPack?, now: Date = Date()) {
        let countsActiveDays = trialDayLedger != nil || trialDayRule == .activeDays
        guard countsActiveDays, pack != nil || trialGrantDate == nil else {
            refreshPlusAccess(now: now)
            return
        }
        updateActiveDaySchedule(ActiveDaySchedule(pack: pack), now: now)
    }

    /// Single funnel for every entitlement mutation; Plus Access is re-derived
    /// after every write so the predicate can never be bypassed.
    ///
    /// A raw-entitlement flip fires `onEntitlementChange` even when Plus Access
    /// itself does not move — a mid-trial purchase keeps `hasPlusAccess` true,
    /// but reminders must still replan so the pending day-10/13 trial expiry
    /// warnings cancel (#168).
    @discardableResult
    private func setEntitlement(_ newValue: Bool) -> Bool {
        let rawFlipped = hasEntitlement != newValue
        let accessBefore = hasPlusAccess
        hasEntitlement = newValue
        hasResolvedEntitlement = true
        refreshPlusAccess()
        if rawFlipped, hasPlusAccess == accessBefore {
            onEntitlementChange?(hasPlusAccess)
        }
        return rawFlipped
    }

    /// One RevenueCat answer: the entitlement and when the plan ends. Replans
    /// once, also when only the plan end moved while the entitlement stayed
    /// on: she turned renewal off, or back on.
    private func apply(entitled: Bool, planEnd newPlanEnd: PlanEnd?) {
        let planEndMoved = planEnd != newPlanEnd
        planEnd = newPlanEnd
        if !setEntitlement(entitled), planEndMoved {
            onEntitlementChange?(hasPlusAccess)
        }
    }

    /// Re-evaluates the Plus Access predicate and fires `onEntitlementChange`
    /// only when the value actually flips, so refreshes that re-confirm the same
    /// state never trigger a redundant reschedule. Called after every entitlement
    /// or trial mutation, and safe to call at any re-evaluation point (launch,
    /// foreground) to catch a trial that expired while the app was closed.
    func refreshPlusAccess(now: Date = Date()) {
        // Refresh the App Group mirror on every re-evaluation, not just flips:
        // the shield side must learn the new valid-until date the moment access
        // state changes (grant, purchase, entitlement resolution), so blocking
        // can self-disable at expiry even if the app never opens again (#167).
        let validUntil = PlusAccessMirror.validUntil(state: plusAccessState, calendar: .current)
        ScreenTimeSharedState.setPlusAccessValidUntil(validUntil)
        AppBlockingManager.shared.scheduleAccessExpiryWake(validUntil: validUntil)
        refreshTrialEndTerms(now: now)
        let newValue = plusAccessState.hasPlusAccess(calendar: .current, now: now)
        guard hasPlusAccess != newValue else { return }
        hasPlusAccess = newValue
        onEntitlementChange?(newValue)
    }

    // MARK: - Reverse Trial

    /// Grants the Reverse Trial (ADR 0007): persists the grant moment in the
    /// Keychain and unlocks Plus Access through the same hook a purchase fires.
    /// A no-op when a grant already exists — reinstalls and repeat calls must
    /// never restart the clock or change its length. Returns whether a new
    /// grant was written, so app-blocking setup can fire `trial_granted` exactly once.
    @discardableResult
    func grantReverseTrial(
        now: Date = Date(),
        termsCohort: TrialTermsCohort? = nil,
        length: TrialLength = .fourteenDays
    ) -> Bool {
        guard trialGrantDate == nil else { return false }
        let assignedCohort = termsCohort
            ?? HardPaywallPolicy.cohort(forTrialGrantedAt: now)
        trialGrantStore.saveTermsCohort(assignedCohort)
        trialGrantStore.saveTrialLength(length)
        trialGrantStore.saveGrantDate(now)
        trialGrantDate = now
        recordTrialGrantZone()
        trialTermsCohort = assignedCohort
        trialLength = length
        startTrialDayLedger()
        refreshPlusAccess(now: now)
        return true
    }

    /// Keeps the ledger beside the grant; without a grant it only lives in memory.
    private func saveTrialDayLedger() {
        guard trialGrantDate != nil, let trialDayLedger else { return }
        trialGrantStore.saveDayLedger(trialDayLedger)
    }

    /// The grant date is a calendar date in the zone it was made in.
    private func recordTrialGrantZone() {
        let zone = Calendar.current.timeZone.identifier
        trialGrantStore.saveGrantZone(zone)
        trialGrantZone = zone
    }

    /// The stored grant zone. A grant saved before the zone was recorded takes the
    /// zone the phone is in now, so its date holds from here on.
    private static func grantZone(in store: TrialGrantStoring, hasGrant: Bool) -> String? {
        guard hasGrant else { return nil }
        if let stored = store.loadGrantZone() { return stored }
        let zone = Calendar.current.timeZone.identifier
        store.saveGrantZone(zone)
        return zone
    }

    /// A new grant counts from its grant day. Only an active-day install keeps
    /// the rhythm `updateActiveDaySchedule` staged; a calendar-day grant has no ledger.
    private func startTrialDayLedger() {
        switch trialDayRule {
        case .activeDays:
            trialDayLedger?.lived = nil
            saveTrialDayLedger()
        case .calendarDays:
            trialDayLedger = nil
            trialGrantStore.clearDayLedger()
        }
    }

    // MARK: - Configure (call once at app launch)

    func configure() {
        guard !ProcessRuntime.isRunningTests else {
            resolveStorefrontWithoutPurchases()
            return
        }
        guard !isConfigured else { return }
        Purchases.logLevel = .warn
        Purchases.configure(withAPIKey: Self.apiKey, appUserID: Self.appUserID)
        isConfigured = true

        // Listen for subscription changes
        Purchases.shared.delegate = self

        // Resolve the last known paid state synchronously before launch telemetry.
        // RevenueCat refreshes this cache below, but returning subscribers should
        // not be reported as free during that network round trip.
        if let cachedCustomerInfo = Purchases.shared.cachedCustomerInfo {
            apply(cachedCustomerInfo)
        }

        let sink = PurchasesAttributionSink()
        attributionSink = sink
        applyAttribution(
            to: sink,
            distinctId: AnalyticsManager.shared.distinctId,
            appsFlyerId: AppsFlyerManager.shared.appsFlyerUID,
            acquisitionSource: UserDefaults.standard.string(forKey: PillStore.acquisitionSourceKey)
        )
        Task {
            async let entitlementRefresh: Void = refreshStatus()
            async let paywallConfigurationRefresh: Void = refreshHardPaywallConfiguration()
            await entitlementRefresh
            await paywallConfigurationRefresh
        }
    }

    /// Hosted tests skip `Purchases.configure`. Mark commerce resolved so the
    /// launch gate never calls `Purchases.shared` and crash the test process.
    private func resolveStorefrontWithoutPurchases() {
        hasResolvedEntitlement = true
        hasResolvedHardPaywallConfiguration = true
    }

    private func requireConfiguredPurchases() throws {
        guard Purchases.isConfigured else {
            resolveStorefrontWithoutPurchases()
            throw SubscriptionPurchaseError.storefrontUnavailable
        }
    }

    /// Ties RevenueCat to the in-app analytics person, tags the subscriber with the
    /// coarse acquisition source, and enables standard Apple Search Ads attribution
    /// (issue #197). Setting the PostHog distinct id (`$posthogUserId`) lets
    /// RevenueCat's PostHog integration land server-side subscription events
    /// (renewals, trial→paid conversions) on the same person as the in-app funnel;
    /// the AppsFlyer id joins the same user in AppsFlyer; the `acquisition_source`
    /// attribute lets paid conversions be segmented by source. AdServices token
    /// collection is the standard (no ATT prompt, no IDFA) attribution flavor and
    /// runs once per launch, right after `Purchases.configure(...)` — the SDK
    /// de-dupes token posts across launches. The acquisition source is the value
    /// PillStore persisted during onboarding, so it is applied whenever RevenueCat
    /// configures regardless of whether RevenueCat existed when the user answered.
    func applyAttribution(
        to attribution: RevenueCatAttributionSetting,
        distinctId: String?,
        appsFlyerId: String,
        acquisitionSource: String?
    ) {
        attribution.enableAdServicesAttributionTokenCollection()
        if let distinctId, !distinctId.isEmpty {
            attribution.setPostHogUserID(distinctId)
        }
        if !appsFlyerId.isEmpty {
            attribution.setAppsflyerID(appsFlyerId)
        }
        if let acquisitionSource, !acquisitionSource.isEmpty {
            attribution.setAttributes(["acquisition_source": acquisitionSource])
        }
    }

    /// Forwards the acquisition source to RevenueCat the moment the user commits
    /// it in onboarding (issue #197). Before `configure()` this is a no-op: the
    /// value is persisted by `PillStore` and picked up by the configure-time
    /// attribution pass, so the attribute is set exactly when it becomes known
    /// and never before the SDK exists.
    func recordAcquisitionSource(_ source: AcquisitionSource) {
        attributionSink?.setAttributes(["acquisition_source": source.rawValue])
    }

    /// Tags the subscriber with the trial_length_v1 arm. RevenueCat rejects
    /// attribute keys that start with `$`.
    func recordTrialLength(_ length: TrialLength) {
        attributionSink?.setAttributes(["experiment_trial_length": length.rawValue])
    }

    // MARK: - Purchase

    @discardableResult
    func purchase(_ package: Package) async throws -> PurchaseOutcome {
        #if DEBUG
        if let debugPurchaseOutcome {
            return try debugPurchase(package, outcome: debugPurchaseOutcome)
        }
        #endif
        try requireConfiguredPurchases()
        isLoading = true
        defer { isLoading = false }

        let result = try await Purchases.shared.purchase(package: package)
        let entitlement = result.customerInfo.entitlements[Self.entitlementID]
        try applyPurchaseResult(
            userCancelled: result.userCancelled,
            isPlusEntitlementActive: entitlement?.isActive == true,
            planEnd: PlanEnd(result.customerInfo)
        )

        let outcome = PurchaseOutcome(
            isTrial: entitlement?.periodType == .trial,
            isSandbox: entitlement?.isSandbox ?? false
        )
        reportConversionToAppsFlyer(outcome, transaction: result.transaction, product: package.storeProduct)
        return outcome
    }

    /// Persisted set of StoreKit transaction ids already reported to AppsFlyer, so a
    /// purchase is counted exactly once across launches.
    private static let loggedAppsFlyerTxKey = "appsflyer_logged_transaction_ids"

    /// Report a successful purchase/trial to AppsFlyer from the real RevenueCat
    /// completion so revenue is accurate and de-duped. Three guards keep the SKAN
    /// revenue model clean:
    ///   • Sandbox transactions emit nothing (`conversionEvent == nil`).
    ///   • Only a genuine StoreKit transaction counts — renewals arrive via the
    ///     `PurchasesDelegate` and restores via `restore()`, neither of which calls
    ///     this; a re-tap that yields no new transaction has `transaction == nil` and
    ///     is skipped.
    ///   • Each `transactionIdentifier` is logged at most once (persisted), so a
    ///     replayed/duplicate transaction never inflates revenue.
    /// Only a real paid charge reports from here. `af_start_trial` marks onboarding
    /// blocker setup, not a StoreKit trial (ADR 0007).
    private func reportConversionToAppsFlyer(
        _ outcome: PurchaseOutcome,
        transaction: StoreTransaction?,
        product: StoreProduct
    ) {
        guard outcome.conversionEvent == .purchaseCompleted else { return }
        guard let txID = transaction?.transactionIdentifier, !txID.isEmpty else { return }
        guard markTransactionLoggedIfNew(txID) else { return }

        AppsFlyerManager.shared.logPurchase(
            revenue: (product.price as NSDecimalNumber).doubleValue,
            currency: product.currencyCode ?? "USD",
            productId: product.productIdentifier
        )
    }

    /// Records `transactionID` and returns `true` the first time it is seen; returns
    /// `false` if it was already reported. Persisted so restores/replays never re-log.
    private func markTransactionLoggedIfNew(_ transactionID: String) -> Bool {
        var ids = Set(UserDefaults.standard.stringArray(forKey: Self.loggedAppsFlyerTxKey) ?? [])
        guard !ids.contains(transactionID) else { return false }
        ids.insert(transactionID)
        UserDefaults.standard.set(Array(ids), forKey: Self.loggedAppsFlyerTxKey)
        return true
    }

    // MARK: - Restore

    /// The restore boundary (ENG-74): catches and classifies every failure once,
    /// so a completed restore that finds no purchase never reads as a failure.
    func restore() async -> RestoreOutcome {
        #if DEBUG
        if let debugRestoreOutcome {
            // A real restore is a network round trip. An answer in the same
            // moment as the tap lands while the Try again alert is still
            // leaving, and that alert's dismissal then clears the new one.
            try? await Task.sleep(for: .milliseconds(600))
            if case .restored = debugRestoreOutcome {
                setPlusForTesting(true)
            }
            return debugRestoreOutcome
        }
        #endif
        isLoading = true
        defer { isLoading = false }
        do {
            try requireConfiguredPurchases()
            let customerInfo = try await Purchases.shared.restorePurchases()
            return applyRestoreResult(
                isPlusEntitlementActive: customerInfo.entitlements[Self.entitlementID]?.isActive == true,
                planEnd: PlanEnd(customerInfo)
            )
        } catch {
            return .failed(RestoreFailure(error: error))
        }
    }

    /// Shared restore result funnel. RevenueCat maps every Plus product to
    /// `pillie_plus`, the extend annuals included (`extendAnnualProductIDs`).
    /// The client restores that entitlement and does not branch on product id
    /// or duration.
    func applyRestoreResult(isPlusEntitlementActive: Bool, planEnd: PlanEnd? = nil) -> RestoreOutcome {
        apply(entitled: isPlusEntitlementActive, planEnd: planEnd)
        return isPlusEntitlementActive ? .restored : .noActivePurchase
    }

    // MARK: - Intro Eligibility

    /// `.unknown` before `configure()`: reading `Purchases.shared` first traps.
    func extendOfferEligibility(for product: StoreProduct) async -> TrialEndExtendEligibility {
        guard isConfigured else { return .unknown }
        let status = await Purchases.shared.checkTrialOrIntroDiscountEligibility(product: product)
        return TrialEndExtendEligibility(status)
    }

    /// An extend annual straight from the App Store, for App Review's paywall link: no offering
    /// has to carry it. Nil when the store does not return it.
    func reviewExtendPackage(productID: String) async -> Package? {
        #if DEBUG
        // Debug builds run on the RevenueCat Test Store, which has no extend annuals.
        return TrialEndExtendDebugArm(productID: productID)?.offering.availablePackages.first
        #else
        guard isConfigured, let product = await Purchases.shared.products([productID]).first else { return nil }
        return Package(
            identifier: PaywallPurchaseBridge.extendPackageIdentifier,
            packageType: .custom,
            storeProduct: product,
            offeringIdentifier: AnalyticsPaywallSurface.appReview.rawValue,
            webCheckoutUrl: nil
        )
        #endif
    }

    // MARK: - Fetch Offerings

    func fetchOfferings() async throws -> Offerings {
        try requireConfiguredPurchases()
        let offerings = try await Purchases.shared.offerings()
        let configuration = HardPaywallRemoteConfiguration(
            offeringMetadata: offerings.current?.metadata ?? [:]
        )
        #if DEBUG
        if let override = debugHardPaywallEnabledOverride {
            hardPaywallEnabled = override
        } else {
            hardPaywallEnabled = configuration.isEnabled
        }
        #else
        hardPaywallEnabled = configuration.isEnabled
        #endif
        hasResolvedHardPaywallConfiguration = true
        #if DEBUG
        // The Test Store shares the live offering's metadata. Debug builds take
        // the code only from `/early-gift`, so QA scenarios start without a gift.
        earlyGiftCode = EarlyGiftCode(UserDefaults.standard.string(forKey: Self.debugEarlyGiftCodeKey))
        #else
        earlyGiftCode = EarlyGiftCode(offeringMetadata: offerings.current?.metadata ?? [:])
        #endif
        return offerings
    }

    /// Refreshes the dashboard kill switch on launch. A failed fetch keeps the
    /// ratified default enabled; the next successful launch fetch can still roll
    /// post-cutover cohorts back without an app update.
    private func refreshHardPaywallConfiguration() async {
        guard isConfigured else { return }
        _ = try? await fetchOfferings()
        hasResolvedHardPaywallConfiguration = true
    }

    /// Warm RevenueCat + the offerings cache ahead of the paywall. Called a couple
    /// of screens before the paywall (the diagnosis reveal) so that, by the time the
    /// paywall appears, `fetchOfferings()` returns from cache instead of doing a cold
    /// network round-trip while the user waits on a spinner. Idempotent and safe to
    /// call repeatedly: `configure()` guards itself and RevenueCat caches offerings.
    func prefetchOfferings() {
        configure()
        Task { _ = try? await fetchOfferings() }
    }

    // MARK: - Refresh

    func refreshStatus() async {
        guard isConfigured else {
            resolveStorefrontWithoutPurchases()
            return
        }
        #if DEBUG
        if let debugEntitlementOverride {
            setEntitlement(debugEntitlementOverride)
            return
        }
        #endif
        guard let customerInfo = try? await Purchases.shared.customerInfo() else { return }
        apply(customerInfo)
    }

    /// A RevenueCat answer outside a purchase or restore.
    private func apply(_ customerInfo: CustomerInfo) {
        #if DEBUG
        // A QA scenario keeps its entitlement and plan end until relaunch.
        guard debugEntitlementOverride == nil else { return }
        #endif
        apply(
            entitled: customerInfo.entitlements[Self.entitlementID]?.isActive == true,
            planEnd: PlanEnd(customerInfo)
        )
    }

    /// Back from an offer code redemption in the App Store. RevenueCat asks for
    /// `syncPurchases` there: the purchase happened outside the app.
    func syncAfterOfferCodeRedemption() async {
        guard isConfigured else { return }
        #if DEBUG
        if let debugEntitlementOverride {
            setEntitlement(debugEntitlementOverride)
            return
        }
        #endif
        guard let customerInfo = try? await Purchases.shared.syncPurchases() else {
            await refreshStatus()
            return
        }
        apply(customerInfo)
    }

    /// Resolves both pieces of launch commerce state used by the hard-wall gate.
    /// Keeping them in one awaited operation prevents onboarding or the root gate
    /// from retrying customer info while silently leaving the kill switch pending.
    func refreshCommerceState() async {
        guard isConfigured else { return }
        async let entitlementRefresh: Void = refreshStatus()
        async let configurationRefresh: Void = refreshHardPaywallConfiguration()
        _ = await (entitlementRefresh, configurationRefresh)
    }

    #if DEBUG
    private(set) var debugTrialEndEvaluationDate: Date?
    private var debugHardPaywallEnabledOverride: Bool?
    /// Simulator QA (`/early-gift`): the only source of the code in a Debug
    /// build, kept across relaunches. Nil is no code.
    private static let debugEarlyGiftCodeKey = "debugEarlyGiftCode"

    /// Simulator QA (`/early-gift`): a grandfathered install whose gift was
    /// handed out at `start`, offered with `code` (nil: no code, so no gift).
    /// A nil start removes the gift; the next start check records a fresh one
    /// for an install that still qualifies.
    func debugSetEarlyGift(start: Date?, code: String?) {
        if let code {
            UserDefaults.standard.set(code, forKey: Self.debugEarlyGiftCodeKey)
        } else {
            UserDefaults.standard.removeObject(forKey: Self.debugEarlyGiftCodeKey)
        }
        earlyGiftCode = EarlyGiftCode(code)
        if let start {
            trialGrantStore.saveEarlyGiftStart(start)
            trialGrantStore.saveTermsCohort(.preCutover)
            trialTermsCohort = .preCutover
        } else {
            trialGrantStore.clearEarlyGiftStart()
        }
        earlyGift = start.map(EarlyGift.init(startedAt:))
        refreshPlusAccess()
    }

    /// Simulator QA fault injection: `restore()` returns this without calling
    /// RevenueCat, so every restore outcome is reachable from a deep link.
    @ObservationIgnored
    var debugRestoreOutcome: RestoreOutcome?

    /// Simulator QA fault injection (ENG-325): `purchase(_:)` ends this way
    /// without RevenueCat, and logs the product it was asked to buy, so a flow
    /// can prove which plan a button buys without a Test Store purchase.
    @ObservationIgnored
    var debugPurchaseOutcome: DebugPurchaseOutcome?

    enum DebugPurchaseOutcome {
        /// As if the person closed Apple's purchase sheet.
        case cancelled
        /// A free-trial purchase that turns Plus on.
        case trial
    }

    private func debugPurchase(_ package: Package, outcome: DebugPurchaseOutcome) throws -> PurchaseOutcome {
        let product = package.storeProduct.productIdentifier
        let offering = package.presentedOfferingContext.offeringIdentifier
        os.Logger(subsystem: "com.idrisskone.pillie", category: "qa").notice(
            "Pillie QA purchase product=\(product, privacy: .public) offering=\(offering, privacy: .public) result=\(String(describing: outcome), privacy: .public)"
        )
        switch outcome {
        case .cancelled:
            throw SubscriptionPurchaseError.userCancelled
        case .trial:
            setPlusForTesting(true)
            return PurchaseOutcome(isTrial: true, isSandbox: true)
        }
    }

    func setPlusForTesting(_ isPlus: Bool) {
        debugEntitlementOverride = isPlus
        setEntitlement(isPlus)
        hasResolvedHardPaywallConfiguration = true
    }

    /// Simulator QA (`/plan-end`). RevenueCat leaves it alone while a QA
    /// entitlement is set, so pair it with `setPlusForTesting`.
    func debugSetPlanEnd(_ planEnd: PlanEnd?) {
        apply(entitled: hasEntitlement, planEnd: planEnd)
    }

    /// Simulator QA: pin the dashboard kill switch so `fetchOfferings()` cannot
    /// overwrite a rollback or hard-wall scenario mid-session.
    func debugSetHardPaywallEnabled(_ enabled: Bool?) {
        debugHardPaywallEnabledOverride = enabled
        if let enabled {
            hardPaywallEnabled = enabled
        }
        hasResolvedHardPaywallConfiguration = true
    }

    /// Test seam: swap the Keychain store for an in-memory double and re-sync
    /// trial state from it.
    func setTrialGrantStoreForTesting(_ store: TrialGrantStoring) {
        trialGrantStore = store
        trialGrantDate = store.loadGrantDate()
        trialGrantZone = Self.grantZone(in: store, hasGrant: trialGrantDate != nil)
        trialDayLedger = store.loadDayLedger()
        trialDayRule = store.loadDayRule() ?? .calendarDays
        trialLength = store.loadTrialLength() ?? .fourteenDays
        if let storedCohort = store.loadTermsCohort() {
            trialTermsCohort = storedCohort
        } else if let trialGrantDate {
            trialTermsCohort = HardPaywallPolicy.cohort(forTrialGrantedAt: trialGrantDate)
        } else {
            trialTermsCohort = nil
        }
        earlyGift = store.loadEarlyGiftStart().map(EarlyGift.init(startedAt:))
        refreshPlusAccess()
    }

    /// Debug control (ENG-242): switch the install's trial day rule. Takes
    /// effect from the next grant; a running trial keeps its ledger or lack of one.
    func debugSetTrialDayRule(_ rule: TrialDayRule) {
        trialDayRule = rule
        trialGrantStore.saveDayRule(rule)
        UserDefaults.standard.set(rule.rawValue, forKey: TrialDayRule.storageKey)
    }

    /// Debug control (trial_length_v1): switch the stored trial length. A
    /// running trial's expiry moves with it.
    func debugSetTrialLength(_ length: TrialLength) {
        trialLength = length
        trialGrantStore.saveTrialLength(length)
        refreshPlusAccess()
    }

    /// Debug/demo control (issue #160): overwrite or clear the persisted grant
    /// so a trial can be granted, aged past expiry, or reset on the simulator.
    func debugOverrideTrialGrantDate(
        _ date: Date?,
        termsCohort: TrialTermsCohort? = nil
    ) {
        debugTrialEndEvaluationDate = nil
        if let date {
            let cohort = termsCohort
                ?? HardPaywallPolicy.cohort(forTrialGrantedAt: date)
            trialGrantStore.saveTermsCohort(cohort)
            trialGrantStore.saveGrantDate(date)
            recordTrialGrantZone()
            trialTermsCohort = cohort
        } else {
            trialGrantStore.clearGrantDate()
            trialGrantZone = nil
            trialTermsCohort = nil
            trialLength = .fourteenDays
        }
        trialGrantDate = date
        startTrialDayLedger()
        refreshPlusAccess()
    }

    func debugApplyTrialEndPaywallScenario(_ scenario: TrialEndPaywallDebugScenario) {
        debugOverrideTrialGrantDate(
            scenario.grantDate,
            termsCohort: scenario.termsCohort
        )
        debugTrialEndEvaluationDate = scenario.evaluationDate
    }
    #endif

    func applyPurchaseResult(userCancelled: Bool, isPlusEntitlementActive: Bool, planEnd: PlanEnd? = nil) throws {
        if userCancelled {
            throw SubscriptionPurchaseError.userCancelled
        }

        apply(entitled: isPlusEntitlementActive, planEnd: planEnd)
        guard isPlusEntitlementActive else {
            throw SubscriptionPurchaseError.missingPlusEntitlement
        }
    }
}

enum SubscriptionPurchaseError: Error, Equatable, LocalizedError {
    case userCancelled
    case missingPlusEntitlement
    case storefrontUnavailable

    var errorDescription: String? {
        switch self {
        case .userCancelled:
            return "Purchase cancelled."
        case .missingPlusEntitlement:
            return "The purchase finished, but Pillie Plus was not activated. Please try again or restore purchases."
        case .storefrontUnavailable:
            return "Purchases is not available."
        }
    }
}

/// The paid-conversion telemetry that a successful purchase should emit.
enum SubscriptionConversionEvent: Equatable {
    /// A free trial began — its own funnel step, distinct from a paid charge.
    case trialStarted
    /// A real, immediate paid charge.
    case purchaseCompleted
}

/// What a successful `purchase` actually was, so the paywall can record the right
/// (or no) analytics event. The classification is a pure value type so the
/// trial/paid/sandbox decision is unit-testable without RevenueCat.
struct PurchaseOutcome: Equatable {
    /// The active entitlement is in its trial period (`PeriodType.trial`).
    let isTrial: Bool
    /// The transaction came from the StoreKit/RevenueCat sandbox (dev, TestFlight,
    /// App Review). Never a real payer, so it must not inflate paid metrics.
    let isSandbox: Bool

    /// The conversion event to record, or `nil` to suppress it. Sandbox transactions
    /// emit nothing; otherwise a trial and a paid charge are distinct events.
    var conversionEvent: SubscriptionConversionEvent? {
        guard !isSandbox else { return nil }
        return isTrial ? .trialStarted : .purchaseCompleted
    }
}

/// The attribution writes Pillie sends to RevenueCat, as a seam over
/// `Purchases.shared.attribution` so the wiring is testable without configuring
/// the real SDK (issue #197). The live conformance can only exist after
/// `Purchases.configure(...)`, which is what makes AdServices enablement and
/// subscriber-attribute writes safely ordered.
protocol RevenueCatAttributionSetting: AnyObject {
    func setPostHogUserID(_ id: String)
    func setAppsflyerID(_ id: String)
    func setAttributes(_ attributes: [String: String])
    func enableAdServicesAttributionTokenCollection()
}

/// Live adapter over `Purchases.shared.attribution`. Must only be constructed
/// after `Purchases.configure(...)` — `SubscriptionManager.configure()` is the
/// sole construction site.
private final class PurchasesAttributionSink: RevenueCatAttributionSetting {
    func setPostHogUserID(_ id: String) {
        Purchases.shared.attribution.setPostHogUserID(id)
    }

    func setAppsflyerID(_ id: String) {
        Purchases.shared.attribution.setAppsflyerID(id)
    }

    func setAttributes(_ attributes: [String: String]) {
        Purchases.shared.attribution.setAttributes(attributes)
    }

    func enableAdServicesAttributionTokenCollection() {
        Purchases.shared.attribution.enableAdServicesAttributionTokenCollection()
    }
}

// MARK: - PurchasesDelegate

extension SubscriptionManager: PurchasesDelegate {
    nonisolated func purchases(_ purchases: Purchases, receivedUpdated customerInfo: CustomerInfo) {
        let entitlement = customerInfo.entitlements[Self.entitlementID]
        let active = entitlement?.isActive == true
        let productID = entitlement?.productIdentifier
        let willRenew = entitlement?.willRenew == true
        let isTrial = entitlement?.periodType == .trial
        Task { @MainActor in
            self.apply(customerInfo)
            NotificationManager.shared.reconcileTrialEndExtendReminder(
                isActive: active,
                productID: productID,
                willRenew: willRenew,
                isTrial: isTrial
            )
        }
    }
}

extension PlanEnd {
    /// The plan end in a RevenueCat answer: `entitlements` holds inactive
    /// entitlements too, so a plan that already ended keeps its date.
    init?(_ customerInfo: CustomerInfo) {
        guard let entitlement = customerInfo.entitlements[SubscriptionManager.entitlementID] else { return nil }
        self.init(
            isActive: entitlement.isActive,
            willRenew: entitlement.willRenew,
            expirationDate: entitlement.expirationDate
        )
    }
}
