//
//  ProductAnalyticsTelemetry.swift
//  Pillie
//

import Foundation

struct ProductAnalyticsTelemetry {
  static let live = ProductAnalyticsTelemetry()

  enum MainTab {
    case today
    case garden
    case history
    case settings

    var analyticsScreen: AnalyticsScreen {
      switch self {
      case .today: return .home
      case .garden: return .garden
      case .history: return .calendar
      case .settings: return .settings
      }
    }
  }

  private let analytics: AnalyticsTracking
  private let isPlus: () -> Bool
  private let acquisitionSource: () -> AcquisitionSource?
  private let trialTermsCohort: () -> TrialTermsCohort?
  private let recentWinbackOpen: () -> WinbackOpen?

  init(
    analytics: AnalyticsTracking = AnalyticsManager.shared,
    isPlus: @escaping () -> Bool = { SubscriptionManager.shared.hasPlusAccess },
    acquisitionSource: @escaping () -> AcquisitionSource? = {
      AcquisitionSource(
        rawValue: UserDefaults.standard.string(forKey: PillStore.acquisitionSourceKey) ?? "")
    },
    trialTermsCohort: @escaping () -> TrialTermsCohort? = {
      SubscriptionManager.shared.trialTermsCohort
    },
    // The test host shares the simulator's defaults, where a QA tap would
    // otherwise leak into exact-payload assertions.
    recentWinbackOpen: @escaping () -> WinbackOpen? = {
      ProcessRuntime.isRunningTests ? nil : WinbackOpen.recent()
    }
  ) {
    self.analytics = analytics
    self.isPlus = isPlus
    self.acquisitionSource = acquisitionSource
    self.trialTermsCohort = trialTermsCohort
    self.recentWinbackOpen = recentWinbackOpen
  }

  // The activation funnel can only be split by channel if `acquisition_source` rides
  // a guaranteed-fire event, not just the deep "how'd you hear" step that most installs
  // never reach. Attaching the persisted answer here `$set`s it on the person for every
  // user who has answered — including those who drop before completing onboarding (#140).
  /// `garden` is the garden's person properties, nil with the garden switch off.
  func appLaunched(source: AnalyticsSource? = nil, garden: GardenPersonState? = nil) {
    analytics.track(
      .appLaunched,
      source: source,
      acquisitionSource: acquisitionSource(),
      garden: nil,
      gardenPerson: garden,
      isPlus: isPlus()
    )
  }

  func appBecameActive() {
    track(.appBecameActive, acquisitionSource: acquisitionSource())
  }

  func onboardingStarted(step: AnalyticsStep) {
    track(.onboardingStarted, source: .onboarding, step: step)
  }

  func onboardingStepViewed(_ step: AnalyticsStep, stepIndex: Int? = nil) {
    track(.onboardingStepViewed, source: .onboarding, step: step, stepIndex: stepIndex)
  }

  func onboardingStepCompleted(_ step: AnalyticsStep, stepIndex: Int? = nil) {
    track(.onboardingStepCompleted, source: .onboarding, step: step, stepIndex: stepIndex)
  }

  func onboardingBackTapped(_ step: AnalyticsStep, stepIndex: Int? = nil) {
    track(.onboardingBackTapped, source: .onboarding, step: step, stepIndex: stepIndex)
  }

  func onboardingCompleted() {
    track(.onboardingCompleted, source: .onboarding, step: .reminderPlan)
    // af_complete_registration — onboarding is Pillie's "registration" milestone.
    AppsFlyerManager.shared.logCompleteRegistration()
  }

  /// Reports the stable core-onboarding boundary before trial or blocker setup.
  /// `onboarding_completed` remains alongside it as a compatibility event for
  /// existing PostHog dashboards and lifecycle automation.
  func coreOnboardingCompleted() {
    track(.coreOnboardingCompleted, source: .onboarding, step: .reminderPlan)
    onboardingCompleted()
  }

  /// Reports the terminal completion classification. Fires exactly one event —
  /// `protection_plan_activated` only when app blocking is genuinely activated, and
  /// `reminder_only_completion` otherwise. Reminder-only completion never emits an
  /// activation event. Both carry only coarse, consent-safe context (`source`,
  /// stable `step`, `is_plus`); no personalization answers, app names, or counts.
  func onboardingOutcomeClassified(_ outcome: ProtectionPlanCompletion.Outcome) {
    track(
      outcome.analyticsEvent,
      source: .onboarding,
      step: outcome == .protectionPlanActivated ? .protectionPlanReady : .appBlocking
    )
  }

  func onboardingAcquisitionSourceCompleted(_ source: AcquisitionSource) {
    track(
      .onboardingStepCompleted,
      source: .onboarding,
      step: .acquisitionSource,
      acquisitionSource: source
    )
  }

  /// Distraction Choices answered. The selected choices are sensitive and
  /// high-cardinality, so only the funnel step is sent — never the choices.
  func onboardingDistractionChoicesCompleted() {
    track(.onboardingStepCompleted, source: .onboarding, step: .distractionChoices)
  }

  /// Delay Consequence answered. The emotional answer is sensitive, so only the
  /// funnel step is sent — never the answer value.
  func onboardingDelayConsequenceCompleted() {
    track(.onboardingStepCompleted, source: .onboarding, step: .delayConsequence)
  }

  func blockingRehearsal(_ event: AnalyticsEvent, step: AnalyticsStep, shakeCount: Int? = nil) {
    track(event, source: .onboarding, step: step, shakeCount: shakeCount)
  }

  func notificationPermissionRequested() {
    track(.notificationPermissionRequested, source: .onboarding, step: .reminderTime)
  }

  /// The system notification prompt resolved (#175). Same step as the request
  /// so the pair lines up in the funnel, with the coarse granted/denied result
  /// — mirroring `screenTimePermissionCompleted`.
  func notificationPermissionCompleted(granted: Bool) {
    track(
      .notificationPermissionCompleted,
      source: .onboarding,
      step: .reminderTime,
      result: granted ? .granted : .denied
    )
  }

  func screenTimePermissionRequested() {
    track(.screenTimePermissionRequested, source: .onboarding, step: .appBlocking)
  }

  func screenTimePermissionCompleted(isAuthorized: Bool) {
    track(
      .screenTimePermissionCompleted,
      source: .onboarding,
      step: .appBlocking,
      result: isAuthorized ? .granted : .denied
    )
  }

  /// A valid app selection saved its blocker configuration during onboarding.
  /// Fires the dedicated `blocker_config_saved` event with only the coarse
  /// selection bit — never app names, tokens, or a count (the payload schema has
  /// no slot for them). The dedicated event is why no `setting` is attached.
  func onboardingBlockerConfigSaved(hasSelection: Bool) {
    track(
      .blockerConfigSaved,
      source: .onboarding,
      step: .appBlocking,
      hasBlockingSelection: hasSelection
    )
  }

  // The blocked-apps editor, which Settings, Today's blocking card, the Plus
  // setup sheet, and the update-trial announcement all open. Its events keep
  // `source: settings` (#163: "after onboarding", so the day-1 activation
  // funnel still splits from onboarding) and add `surface` for the entry point.

  /// The editor explained Screen Time before asking, because iOS had never
  /// been asked on this install.
  func editorScreenTimeLeadInViewed(surface: AnalyticsBlockerSetupSurface) {
    trackBlockerEditor(.screenTimeLeadInViewed, surface: surface)
  }

  /// The editor asked iOS for Screen Time. Same event name as onboarding's.
  func editorScreenTimePermissionRequested(surface: AnalyticsBlockerSetupSurface) {
    trackBlockerEditor(.screenTimePermissionRequested, surface: surface)
  }

  /// The editor's request resolved, with the same coarse granted/denied
  /// result as onboarding.
  func editorScreenTimePermissionCompleted(
    isAuthorized: Bool,
    surface: AnalyticsBlockerSetupSurface
  ) {
    trackBlockerEditor(
      .screenTimePermissionCompleted,
      surface: surface,
      result: isAuthorized ? .granted : .denied
    )
  }

  /// The editor saved a real selection. The same dedicated
  /// `blocker_config_saved` event as onboarding, with the same PII boundary:
  /// only the coarse selection bit, never app names, tokens, or a count.
  func editorBlockerConfigSaved(hasSelection: Bool, surface: AnalyticsBlockerSetupSurface) {
    trackBlockerEditor(.blockerConfigSaved, surface: surface, hasBlockingSelection: hasSelection)
  }

  private func trackBlockerEditor(
    _ event: AnalyticsEvent,
    surface: AnalyticsBlockerSetupSurface,
    result: AnalyticsResult? = nil,
    hasBlockingSelection: Bool? = nil
  ) {
    analytics.track(
      event,
      blockerSetupSurface: surface,
      result: result,
      hasBlockingSelection: hasBlockingSelection,
      isPlus: isPlus()
    )
  }

  /// Shield intercepts accumulated in the App Group flushed on app open
  /// (#161 / ADR 0007). The shield extension cannot send events itself, so one
  /// aggregated event carries the count — never one event per intercept, and
  /// never app names or routine details (coarse counts only).
  func blockerInterventionFired(count: Int) {
    track(.blockerInterventionFired, interventionCount: count)
  }

  /// A Reverse Trial grant was written when app-blocking setup appeared (#204 /
  /// ADR 0007). Fired only when the grant is actually written — revisiting setup
  /// never re-emits it. Never fires `trial_started`, which keeps its
  /// StoreKit-intro-offer meaning.
  func trialGranted() {
    track(.trialGranted, source: .onboarding, step: .appBlocking)
  }

  func trialOfferViewed() {
    track(.trialOfferViewed, source: .onboarding, step: .trialGranted)
  }

  /// Reports successful Reverse Trial activation and keeps the pre-existing
  /// `trial_granted` event for ADR 0007 dashboards. `trial_granted` is emitted
  /// first so ordered funnels preserve the grant → activation lifecycle (#265).
  func trialActivated() {
    trialGranted()
    track(.trialActivated, source: .onboarding, step: .appBlocking)
  }

  func blockerSetupStarted() {
    track(.blockerSetupStarted, source: .onboarding, step: .appBlocking)
  }

  func blockerSetupSkipped(authorizationState: AnalyticsAuthorizationState) {
    analytics.track(
      .blockerSetupSkipped,
      source: .onboarding,
      step: .appBlocking,
      authorizationState: authorizationState,
      isPlus: isPlus()
    )
  }

  func blockerSetupCompleted() {
    track(.blockerSetupCompleted, source: .onboarding, step: .appBlocking)
    // af_start_trial — the Reverse Trial commitment (ADR 0007).
    AppsFlyerManager.shared.logStartTrial()
  }

  /// A Reverse Trial grant was written for an existing onboarded free user on
  /// first launch after the introducing update (#165 / ADR 0007). Same event as
  /// the onboarding grant with `source: update`, so the two grant cohorts split
  /// cleanly. Fired only when the grant is actually written.
  func updateTrialGranted() {
    track(.trialGranted, source: .update)
  }

  /// A Reverse Trial's Plus Access ended without conversion (#167 / ADR 0007).
  /// Fired exactly once, on the first app open at-or-after expiry — the
  /// decision and one-shot flag live in `TrialExpiredEvent`.
  func trialExpired() {
    analytics.track(
      .trialExpired,
      source: nil,
      surface: nil,
      plan: nil,
      result: nil,
      trialTermsCohort: trialTermsCohort(),
      isPlus: isPlus()
    )
  }

  func trialBadgeTapped() {
    track(.trialBadgeTapped, source: .home)
  }

  func trialStatusSheetViewed() {
    track(.trialStatusSheetViewed, source: .home)
  }

  static let plusSetupStripViewedDayKey = "pillie_analytics_plus_setup_strip_viewed_day"
  static let homeBlockingCardViewedDayKey = "pillie_analytics_home_blocking_card_viewed_day"
  static let firstReminderStateShownKey = "pillie_analytics_first_reminder_state_shown"

  /// At most once per day the strip is on Today, so tap-through reads per day.
  func plusSetupStripViewed(
    completedCount: Int,
    now: Date = PillieClock.now,
    defaults: UserDefaults = .standard
  ) {
    let day = Int(Calendar.current.startOfDay(for: now).timeIntervalSince1970)
    guard defaults.object(forKey: Self.plusSetupStripViewedDayKey) as? Int != day else { return }
    defaults.set(day, forKey: Self.plusSetupStripViewedDayKey)
    analytics.track(
      .plusSetupStripViewed,
      plusSetupStep: nil,
      plusSetupAction: nil,
      completedCount: completedCount,
      isPlus: isPlus()
    )
  }

  func plusSetupStripTapped(completedCount: Int) {
    analytics.track(
      .plusSetupStripTapped,
      plusSetupStep: nil,
      plusSetupAction: nil,
      completedCount: completedCount,
      isPlus: isPlus()
    )
  }

  // Today's "set up app blocking" card. `is_plus` splits the entitled card
  // (opens the editor) from the locked one (opens the paywall).

  /// At most once per day the card is on Today, like the strip's view.
  func homeBlockingCardViewed(
    now: Date = PillieClock.now,
    defaults: UserDefaults = .standard
  ) {
    let day = Int(Calendar.current.startOfDay(for: now).timeIntervalSince1970)
    guard defaults.object(forKey: Self.homeBlockingCardViewedDayKey) as? Int != day else { return }
    defaults.set(day, forKey: Self.homeBlockingCardViewedDayKey)
    trackHomeBlockingCard(.homeBlockingCardViewed)
  }

  func homeBlockingCardTapped() {
    trackHomeBlockingCard(.homeBlockingCardTapped)
  }

  func homeBlockingCardDismissed() {
    trackHomeBlockingCard(.homeBlockingCardDismissed)
  }

  private func trackHomeBlockingCard(_ event: AnalyticsEvent) {
    analytics.track(
      event,
      source: .home,
      surface: .homeBlockingCard,
      plan: nil,
      result: nil,
      isPlus: isPlus()
    )
  }

  func plusSetupStep(_ step: PlusSetupStep, action: AnalyticsPlusSetupAction) {
    analytics.track(
      .plusSetupStep,
      plusSetupStep: step,
      plusSetupAction: action,
      completedCount: nil,
      isPlus: isPlus()
    )
  }

  func smartReminderRetryScheduled(count: Int) {
    guard count > 0 else { return }
    analytics.track(
      .smartReminderRetryScheduled,
      retryCount: count,
      isPlus: isPlus()
    )
  }

  func smartReminderRetryFired() {
    track(.smartReminderRetryFired)
  }

  func backgroundTaskScheduleFailed(_ error: Error) {
    track(.bgTaskScheduleFailed)
    trackError(
      .notifications,
      error: error,
      context: ["operation": "bg_task_schedule"],
      severity: .warning
    )
  }

  func smartReminderOutcome(_ outcome: AnalyticsSmartReminderOutcome) {
    analytics.track(
      .smartReminderOutcome,
      smartReminderOutcome: outcome,
      isPlus: isPlus()
    )
  }

  /// A trial notice was delivered or handled (#168 / ADR 0007). `day` is the
  /// trial day the notice belongs to (10, 13, or 15 for the expiry-day notice);
  /// the once-per-day dedupe lives in `TrialExpiryWarningDelivery`.
  func trialExpiryWarningSent(day: Int) {
    track(.trialExpiryWarningSent, trialWarningDay: day)
  }

  // MARK: - Trial-End Paywall (#169)
  //
  // The post-expiry purchase ask carries `source: trial_end` on every funnel
  // event so it splits cleanly from onboarding and Settings paywall traffic.
  // `paywall_viewed` additionally carries the coarse `cohort` property
  // (blocker_configured | reminder_only); the user's own stats shown on the
  // sheet (blocks, doses, streak) are never attached.

  func trialEndPaywallViewed(
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    analytics.track(
      .paywallViewed,
      source: .trialEnd,
      surface: .trialEnd,
      trialTermsCohort: termsCohort ?? TrialTermsCohort(terms: terms),
      trialEndCohort: cohort,
      isPlus: isPlus()
    )
  }

  /// The wall a win-back push opened (ENG-173): `source: winback` in place
  /// of the plain trial-end view, plus the push's `slot` and `variant`.
  func trialEndPaywallViewed(
    fromWinback open: WinbackOpen,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    analytics.track(
      .paywallViewed,
      source: .winback,
      surface: .trialEnd,
      plan: nil,
      result: nil,
      trialTermsCohort: termsCohort ?? TrialTermsCohort(terms: terms),
      trialEndCohort: cohort,
      winback: .push(slot: open.slot, variant: open.variant),
      isPlus: isPlus()
    )
  }

  func trialEndPlanSelected(
    plan: AnalyticsPlan,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndPaywall(
      .paywallPlanSelected,
      plan: plan,
      cohort: cohort,
      terms: terms,
      termsCohort: termsCohort
    )
  }

  func trialEndPurchaseStarted(
    plan: AnalyticsPlan,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndPaywall(
      .purchaseStarted, plan: plan, cohort: cohort, terms: terms, termsCohort: termsCohort)
  }

  /// StoreKit classified the conversion as a trial start (sandbox aside, the
  /// trial-end offer has no intro trial after #162 — kept for completeness).
  func trialEndTrialStarted(
    plan: AnalyticsPlan,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndPaywall(
      .trialStarted,
      plan: plan,
      cohort: cohort,
      terms: terms,
      termsCohort: termsCohort,
      winback: winbackAttribution()
    )
  }

  func trialEndPurchaseCompleted(
    plan: AnalyticsPlan,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndPaywall(
      .purchaseCompleted,
      plan: plan,
      result: .completed,
      cohort: cohort,
      terms: terms,
      termsCohort: termsCohort,
      winback: winbackAttribution()
    )
  }

  func trialEndPurchaseFailed(
    plan: AnalyticsPlan,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndPaywall(
      .purchaseFailed,
      plan: plan,
      result: .failed,
      cohort: cohort,
      terms: terms,
      termsCohort: termsCohort
    )
  }

  func trialEndPurchaseCancelled(
    plan: AnalyticsPlan,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndPaywall(
      .purchaseCancelled,
      plan: plan,
      result: .cancelled,
      cohort: cohort,
      terms: terms,
      termsCohort: termsCohort
    )
  }

  func trialEndRestoreStarted(
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    analytics.track(
      .restoreStarted,
      source: .trialEnd,
      surface: .trialEnd,
      restoreOutcome: nil,
      trialTermsCohort: termsCohort ?? TrialTermsCohort(terms: terms),
      trialEndCohort: cohort,
      isPlus: isPlus()
    )
  }

  func trialEndRestoreFinished(
    _ outcome: RestoreOutcome,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    analytics.track(
      outcome.analyticsEvent,
      source: .trialEnd,
      surface: .trialEnd,
      restoreOutcome: outcome,
      trialTermsCohort: termsCohort ?? TrialTermsCohort(terms: terms),
      trialEndCohort: cohort,
      isPlus: isPlus()
    )
    trackRestoreError(outcome)
  }

  /// The explicit non-purchase action on the Trial-End Paywall.
  func trialEndContinueFreeSelected(
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndPaywall(
      .continueFreeSelected, cohort: cohort, terms: terms, termsCohort: termsCohort)
  }

  // The one-time extend offer (ENG-172), split by what raised it.

  func trialEndExtendOfferShown(
    trigger: TrialEndExtendTrigger,
    offering: String,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndExtend(
      .trialEndExtendOfferShown, trigger: trigger, offering: offering, cohort: cohort, terms: terms,
      termsCohort: termsCohort)
  }

  func trialEndExtendOfferAccepted(
    trigger: TrialEndExtendTrigger,
    offering: String,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndExtend(
      .trialEndExtendOfferAccepted, trigger: trigger, offering: offering, cohort: cohort, terms: terms,
      termsCohort: termsCohort)
  }

  func trialEndExtendOfferDismissed(
    trigger: TrialEndExtendTrigger,
    offering: String,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil
  ) {
    trackTrialEndExtend(
      .trialEndExtendOfferDismissed, trigger: trigger, offering: offering, cohort: cohort, terms: terms,
      termsCohort: termsCohort)
  }

  private func trackTrialEndExtend(
    _ event: AnalyticsEvent,
    trigger: TrialEndExtendTrigger,
    offering: String,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort?
  ) {
    analytics.track(
      event,
      extendSource: trigger,
      extendOffering: offering,
      trialTermsCohort: termsCohort ?? TrialTermsCohort(terms: terms),
      trialEndCohort: cohort,
      isPlus: isPlus()
    )
  }

  private func trackTrialEndPaywall(
    _ event: AnalyticsEvent,
    plan: AnalyticsPlan? = nil,
    result: AnalyticsResult? = nil,
    cohort: TrialEndPaywallCohort,
    terms: TrialEndAccessTerms,
    termsCohort: TrialTermsCohort? = nil,
    winback: AnalyticsWinback? = nil
  ) {
    analytics.track(
      event,
      source: .trialEnd,
      surface: .trialEnd,
      plan: plan,
      result: result,
      trialTermsCohort: termsCohort ?? TrialTermsCohort(terms: terms),
      trialEndCohort: cohort,
      winback: winback,
      isPlus: isPlus()
    )
  }

  private func winbackAttribution() -> AnalyticsWinback? {
    recentWinbackOpen().map(AnalyticsWinback.attributed)
  }

  // MARK: - Win-back pushes (ENG-173)

  func winbackNotificationScheduled(slot: WinbackSlot) {
    trackWinbackPush(.winbackNotificationScheduled, slot: slot, variant: nil)
  }

  func winbackNotificationOpened(slot: WinbackSlot, variant: WinbackVariant) {
    trackWinbackPush(.winbackNotificationOpened, slot: slot, variant: variant)
  }

  private func trackWinbackPush(_ event: AnalyticsEvent, slot: WinbackSlot, variant: WinbackVariant?) {
    analytics.track(
      event,
      source: nil,
      surface: nil,
      plan: nil,
      result: nil,
      trialTermsCohort: nil,
      trialEndCohort: nil,
      winback: .push(slot: slot, variant: variant),
      isPlus: isPlus()
    )
  }

  func paywallViewed(isFromOnboarding: Bool) {
    track(
      .paywallViewed,
      source: paywallSource(isFromOnboarding: isFromOnboarding),
      step: isFromOnboarding ? .paywall : nil
    )
  }

  func paywallViewed(surface: AnalyticsPaywallSurface) {
    analytics.track(
      .paywallViewed,
      source: source(for: surface),
      surface: surface,
      plan: nil,
      result: nil,
      trialTermsCohort: trialTermsCohort(),
      isPlus: isPlus()
    )
  }

  func paywallPlanSelected(
    plan: AnalyticsPlan,
    isFromOnboarding: Bool,
    surface: AnalyticsPaywallSurface? = nil
  ) {
    trackPaywall(
      .paywallPlanSelected,
      isFromOnboarding: isFromOnboarding,
      surface: surface,
      plan: plan
    )
  }

  func purchaseStarted(
    plan: AnalyticsPlan,
    isFromOnboarding: Bool,
    surface: AnalyticsPaywallSurface? = nil
  ) {
    trackPaywall(
      .purchaseStarted,
      isFromOnboarding: isFromOnboarding,
      surface: surface,
      plan: plan
    )
  }

  /// A free trial began. Distinct from `purchaseCompleted` (a real paid conversion) so
  /// the funnel can see trial starts as their own step — the dominant drop‑off given
  /// how few installs reach a paid charge. Fired only for non‑sandbox transactions.
  func trialStarted(
    plan: AnalyticsPlan,
    isFromOnboarding: Bool,
    surface: AnalyticsPaywallSurface? = nil
  ) {
    trackPaywall(
      .trialStarted,
      isFromOnboarding: isFromOnboarding,
      surface: surface,
      plan: plan
    )
  }

  func purchaseCompleted(
    plan: AnalyticsPlan,
    isFromOnboarding: Bool,
    surface: AnalyticsPaywallSurface? = nil
  ) {
    trackPaywall(
      .purchaseCompleted,
      isFromOnboarding: isFromOnboarding,
      surface: surface,
      plan: plan,
      result: .completed
    )
  }

  func purchaseFailed(
    plan: AnalyticsPlan,
    isFromOnboarding: Bool,
    surface: AnalyticsPaywallSurface? = nil
  ) {
    trackPaywall(
      .purchaseFailed,
      isFromOnboarding: isFromOnboarding,
      surface: surface,
      plan: plan,
      result: .failed
    )
  }

  func purchaseCancelled(
    plan: AnalyticsPlan,
    isFromOnboarding: Bool,
    surface: AnalyticsPaywallSurface? = nil
  ) {
    trackPaywall(
      .purchaseCancelled,
      isFromOnboarding: isFromOnboarding,
      surface: surface,
      plan: plan,
      result: .cancelled
    )
  }

  func restoreStarted(surface: AnalyticsPaywallSurface) {
    trackRestore(.restoreStarted, surface: surface, outcome: nil)
  }

  func restoreFinished(_ outcome: RestoreOutcome, surface: AnalyticsPaywallSurface) {
    trackRestore(outcome.analyticsEvent, surface: surface, outcome: outcome)
    trackRestoreError(outcome)
  }

  private func trackRestore(
    _ event: AnalyticsEvent,
    surface: AnalyticsPaywallSurface,
    outcome: RestoreOutcome?
  ) {
    analytics.track(
      event,
      source: source(for: surface),
      surface: surface,
      restoreOutcome: outcome,
      trialTermsCohort: trialTermsCohort(),
      trialEndCohort: nil,
      isPlus: isPlus()
    )
  }

  private func trackRestoreError(_ outcome: RestoreOutcome) {
    guard case .failed(let failure) = outcome else { return }
    trackError(.restore, error: failure.error)
  }

  func continueFreeSelected(
    isFromOnboarding: Bool,
    surface: AnalyticsPaywallSurface? = nil
  ) {
    trackPaywall(
      .continueFreeSelected,
      isFromOnboarding: isFromOnboarding,
      surface: surface,
      step: isFromOnboarding ? .paywall : nil
    )
  }

  private func trackPaywall(
    _ event: AnalyticsEvent,
    isFromOnboarding: Bool,
    surface: AnalyticsPaywallSurface?,
    step: AnalyticsStep? = nil,
    plan: AnalyticsPlan? = nil,
    result: AnalyticsResult? = nil
  ) {
    guard let surface else {
      track(
        event,
        source: paywallSource(isFromOnboarding: isFromOnboarding),
        step: step,
        plan: plan,
        result: result
      )
      return
    }
    analytics.track(
      event,
      source: source(for: surface),
      surface: surface,
      plan: plan,
      result: result,
      trialTermsCohort: trialTermsCohort(),
      isPlus: isPlus()
    )
  }

  private func source(for surface: AnalyticsPaywallSurface) -> AnalyticsSource {
    switch surface {
    case .trialStatus, .protectionOffCard, .homeBlockingCard:
      return .home
    case .settingsSubscription:
      return .settings
    case .trialEnd:
      return .trialEnd
    case .plusUpsell, .garden:
      return .upsell
    case .onboardingVerification:
      return .onboarding
    }
  }

  func plusUpsellViewed(surface: AnalyticsPaywallSurface = .plusUpsell) {
    trackPlusUpsell(.plusUpsellViewed, surface: surface)
  }

  func plusUpsellDismissed(surface: AnalyticsPaywallSurface = .plusUpsell) {
    trackPlusUpsell(.plusUpsellDismissed, surface: surface)
  }

  func plusUpsellUpgradeTapped(surface: AnalyticsPaywallSurface = .plusUpsell) {
    trackPlusUpsell(.plusUpsellUpgradeTapped, surface: surface)
  }

  private func trackPlusUpsell(_ event: AnalyticsEvent, surface: AnalyticsPaywallSurface) {
    analytics.track(
      event,
      source: source(for: surface),
      surface: surface,
      plan: nil,
      result: nil,
      isPlus: isPlus()
    )
  }

  func mainTabSelected(_ tab: MainTab) {
    track(.tabSelected, screen: tab.analyticsScreen)
  }

  func protocolSettingsOpened() {
    settingsSheetOpened(.protocol)
  }

  func reminderTimeSettingsOpened() {
    settingsSheetOpened(.reminderTime)
  }

  func autoReminderIntervalSettingsOpened() {
    settingsSheetOpened(.autoReminderInterval)
  }

  func autoReminderRetryLimitSettingsOpened() {
    settingsSheetOpened(.autoReminderRetryLimit)
  }

  func supplyReminderSettingsOpened() {
    settingsSheetOpened(.supplyReminder)
  }

  func cycleDaySettingsOpened() {
    settingsSheetOpened(.cycleDay)
  }

  func blockedAppsSettingsOpened(hasSelection: Bool) {
    settingsSheetOpened(.blockedApps, hasBlockingSelection: hasSelection)
  }

  func customRemindersSettingsOpened() {
    settingsSheetOpened(.customReminders)
  }

  func subscriptionSettingsOpened() {
    settingsSheetOpened(.subscription)
  }

  func protocolChangeSaved() {
    settingsChangeSaved(.protocol)
  }

  func protocolChangeCancelled() {
    track(.settingsChangeCancelled, source: .settings, setting: .protocol)
  }

  func reminderTimeSaved() {
    settingsChangeSaved(.reminderTime)
  }

  func autoReminderIntervalSaved() {
    settingsChangeSaved(.autoReminderInterval)
  }

  func autoReminderRetryLimitSaved() {
    settingsChangeSaved(.autoReminderRetryLimit)
  }

  func supplyReminderSaved() {
    settingsChangeSaved(.supplyReminder)
  }

  func cycleDaySaved() {
    settingsChangeSaved(.cycleDay)
  }

  func blockedAppsSaved(hasSelection: Bool) {
    settingsChangeSaved(.blockedApps, hasBlockingSelection: hasSelection)
  }

  /// The Custom Reminder Messages editor saved. Carries only coarse booleans, the
  /// low-cardinality preset id, and whether that preset was edited — never message text.
  func customRemindersSaved(
    titleCustomized: Bool,
    bodyCustomized: Bool,
    retryTitleCustomized: Bool,
    retryBodyCustomized: Bool,
    preset: CustomReminderPreset?,
    editedAfterPreset: Bool
  ) {
    analytics.trackCustomReminderSave(
      isPlus: isPlus(),
      titleCustomized: titleCustomized,
      bodyCustomized: bodyCustomized,
      retryTitleCustomized: retryTitleCustomized,
      retryBodyCustomized: retryBodyCustomized,
      preset: preset,
      editedAfterPreset: editedAfterPreset
    )
  }

  func todayActionStarted() {
    track(.todayActionStarted, source: .home)
  }

  func todayActionCompleted(source: AnalyticsSource = .home) {
    track(.todayActionCompleted, source: source)
  }

  func onboardingTodayAnswer(_ answer: TodayPillPick.Answer, reminderPassed: Bool) {
    analytics.track(
      .onboardingTodayAnswer,
      todayAnswer: answer,
      reminderPassed: reminderPassed,
      isPlus: isPlus()
    )
  }

  func firstReminderStateShown(defaults: UserDefaults = .standard) {
    guard !defaults.bool(forKey: Self.firstReminderStateShownKey) else { return }
    defaults.set(true, forKey: Self.firstReminderStateShownKey)
    track(.firstReminderStateShown, source: .home)
  }

  func streakChanged(_ change: StreakChangeReport.Change) {
    analytics.track(.streakChanged, streakChange: change, isPlus: isPlus())
  }

  /// Sent only by `GardenStore`, which works out each event once (ENG-301). `person` rides it
  /// as `$set`.
  func garden(_ event: GardenEvent, person: GardenPersonState?) {
    analytics.track(
      event.analyticsEvent,
      source: event.analyticsSource,
      acquisitionSource: nil,
      garden: event,
      gardenPerson: person,
      isPlus: isPlus()
    )
  }

  func todayActionUndone() {
    track(.todayActionUndone, source: .home)
  }

  func newPackOrCyclePrompted() {
    track(.newPackOrCyclePrompted, source: .home)
  }

  func newPackOrCycleStarted() {
    track(.newPackOrCycleStarted, source: .home)
  }

  // MARK: - Home Review Prompt (#132 / #133)
  //
  // The Sentiment Gate captures only its lifecycle — shown / positive / negative /
  // dismissed. All four are flat and property-free: the contraception method, the
  // Streak value, the appearance ordinal, and the feedback email text are never
  // attached (PRD #132 / ADR 0001/0004). There is no payload field for any of them, so
  // none can leak; the Native Review Request firing and Feedback Escape Hatch text are
  // never reported beyond this coarse funnel signal.

  static let earlyGiftRowViewedDayKey = "pillie_analytics_early_gift_row_viewed_day"

  func earlyGiftViewed(_ mode: EarlyGiftContent.Mode) {
    switch mode {
    case .offer: track(.earlyGiftViewed, source: .earlyGift)
    case .required: track(.earlyGiftWallViewed, source: .earlyGift)
    }
  }

  func earlyGiftClaimTapped() {
    track(.earlyGiftClaimTapped, source: .earlyGift)
  }

  func earlyGiftLaterTapped() {
    track(.earlyGiftLaterTapped, source: .earlyGift)
  }

  func earlyGiftClaimed() {
    track(.earlyGiftClaimed, source: .earlyGift)
  }

  /// At most once per day the row is on Home, like the Plus setup strip.
  func earlyGiftRowViewed(now: Date = PillieClock.now, defaults: UserDefaults = .standard) {
    let day = Int(Calendar.current.startOfDay(for: now).timeIntervalSince1970)
    guard defaults.object(forKey: Self.earlyGiftRowViewedDayKey) as? Int != day else { return }
    defaults.set(day, forKey: Self.earlyGiftRowViewedDayKey)
    track(.earlyGiftRowViewed, source: .home)
  }

  func earlyGiftRowTapped() {
    track(.earlyGiftRowTapped, source: .home)
  }

  func reviewPromptShown() {
    track(.reviewPromptShown, source: .home)
  }

  func reviewPromptPositiveTapped() {
    track(.reviewPromptPositiveTapped, source: .home)
  }

  func reviewPromptNegativeTapped() {
    track(.reviewPromptNegativeTapped, source: .home)
  }

  func reviewPromptDismissed() {
    track(.reviewPromptDismissed, source: .home)
  }

  // MARK: - Open Line (#152 / #153)
  //
  // One coarse event per Open Line row tap — the standard envelope and nothing
  // else. iOS never reports whether an email was actually sent, so the tap is by
  // design the only funnel signal; what the user types stays between them and the
  // developer and is never attached here.

  func openLineSuggestionTapped() {
    track(.openLineSuggestionTapped, source: .settings)
  }

  func openLineIssueReportTapped() {
    track(.openLineIssueReportTapped, source: .settings)
  }

  /// Contact support from a restore alert (ENG-74): the same issue-report tap,
  /// attributed to the paywall surface that raised it.
  func openLineRestoreIssueTapped(surface: AnalyticsPaywallSurface) {
    analytics.track(
      .openLineIssueReportTapped,
      source: source(for: surface),
      surface: surface,
      plan: nil,
      result: nil,
      isPlus: isPlus()
    )
  }

  // MARK: - Error tracking (#179)

  /// Report a handled failure so it counts toward the founder dashboard's error
  /// rate. Captures `app_error` (flat `domain`/`message`/`code`/`severity`) and
  /// mirrors the raw error into PostHog Error Tracking as `$exception`.
  /// PII boundary: `domain` is a closed enum and `context` values must be
  /// low-cardinality labels (e.g. `operation: schedule`) — never user content,
  /// tokens, or free-form input. Expected user cancellations (StoreKit
  /// `.userCancelled`) keep their product events and must not be routed here.
  func trackError(
    _ domain: AppErrorDomain,
    error: Error,
    context: [String: String] = [:],
    severity: AppErrorSeverity = .error
  ) {
    analytics.trackError(domain, error: error, context: context, severity: severity)
  }

  private func paywallSource(isFromOnboarding: Bool) -> AnalyticsSource {
    isFromOnboarding ? .onboarding : .settings
  }

  private func settingsSheetOpened(_ setting: AnalyticsSetting, hasBlockingSelection: Bool? = nil) {
    track(
      .settingsSheetOpened,
      source: .settings,
      setting: setting,
      hasBlockingSelection: hasBlockingSelection
    )
  }

  private func settingsChangeSaved(_ setting: AnalyticsSetting, hasBlockingSelection: Bool? = nil) {
    track(
      .settingsChangeSaved,
      source: .settings,
      setting: setting,
      hasBlockingSelection: hasBlockingSelection
    )
  }

  private func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource? = nil,
    step: AnalyticsStep? = nil,
    stepIndex: Int? = nil,
    screen: AnalyticsScreen? = nil,
    plan: AnalyticsPlan? = nil,
    result: AnalyticsResult? = nil,
    setting: AnalyticsSetting? = nil,
    acquisitionSource: AcquisitionSource? = nil,
    hasBlockingSelection: Bool? = nil,
    interventionCount: Int? = nil,
    shakeCount: Int? = nil,
    trialWarningDay: Int? = nil,
    trialEndCohort: TrialEndPaywallCohort? = nil,
    titleCustomized: Bool? = nil,
    bodyCustomized: Bool? = nil,
    retryTitleCustomized: Bool? = nil,
    retryBodyCustomized: Bool? = nil,
  ) {
    analytics.track(
      event,
      source: source,
      step: step,
      stepIndex: stepIndex,
      screen: screen,
      plan: plan,
      result: result,
      setting: setting,
      acquisitionSource: acquisitionSource,
      isPlus: isPlus(),
      hasBlockingSelection: hasBlockingSelection,
      interventionCount: interventionCount,
      shakeCount: shakeCount,
      trialWarningDay: trialWarningDay,
      trialEndCohort: trialEndCohort,
      titleCustomized: titleCustomized,
      bodyCustomized: bodyCustomized,
      retryTitleCustomized: retryTitleCustomized,
      retryBodyCustomized: retryBodyCustomized,
    )
  }
}
