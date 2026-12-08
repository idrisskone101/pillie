//
//  ContentView.swift
//  Pillie
//
//  Created by Idriss Kone on 2026-02-17.
//

import SwiftUI

struct ContentView: View {
  @AppStorage(OnboardingFlow.stepStorageKey) private var onboardingStep = OnboardingFlow.firstStep.rawValue
  @AppStorage(OnboardingFlow.selectedFreePlanStorageKey) private var onboardingSelectedFreePlan = false
  @Environment(\.accessibilityReduceMotion) private var accessibilityReduceMotion
  @Environment(PillStore.self) private var store
  @State private var isLoading = true
  @State private var iconScale: CGFloat = 0.9
  @State private var protectionPlanModel = ProtectionPlanOnboardingModel()
  @State private var showUpdateTrialAnnouncement = false
  @State private var updateTrialWantsBlockerSetup = false
  @State private var showUpdateTrialBlockerSetup = false
  @State private var whatsNew: WhatsNewPresentation?
  @State private var legacySunsetNotice: LegacySunsetNoticeContent?
  @State private var legacySunsetWantsPlans = false
  @State private var showLegacySunsetPlans = false
  @State private var legacySunsetRetryScheduled = false
  @State private var whatsNewCheckScheduled = false
  @Environment(\.scenePhase) private var scenePhase
  @State private var onboardingCommerceResolution = CommerceResolutionAttempt()
  @State private var isResolvingOnboardingAccess = false
  @State private var onboardingAccessResolutionFailed = false
  @State private var isResolvingRootCommerce = false
  @State private var rootCommerceResolutionFailed = false
  private let onboardingTelemetry = OnboardingTelemetry()
  private let onboardingFeedback = OnboardingInteractionFeedback()
  private let subscriptionManager = SubscriptionManager.shared

  private var currentTrialTermsCohort: TrialTermsCohort {
    subscriptionManager.trialTermsCohort
      ?? TrialInstallCohort.storedAssignment()
      ?? HardPaywallPolicy.cohort(forTrialGrantedAt: Date())
  }

  private var onboardingTrialEndTerms: TrialEndAccessTerms {
    HardPaywallPolicy.terms(
      for: currentTrialTermsCohort,
      hardPaywallEnabled: subscriptionManager.hardPaywallEnabled,
      legacySunset: subscriptionManager.legacySunsetPhase()
    )
  }

  private var rootTrialEndPaywallCohort: TrialEndPaywallCohort {
    AppBlockingManager.shared.hasAppsSelected ? .blockerConfigured : .reminderOnly
  }

  private var rootCommerceGate: RootCommerceGate {
    let now = Date()
    let termsCohort = subscriptionManager.trialTermsCohort
      ?? TrialInstallCohort.storedAssignment()
      ?? HardPaywallPolicy.cohort(
        forTrialGrantedAt: subscriptionManager.trialGrantDate ?? now
      )
    return RootCommerceGate.resolve(
      state: subscriptionManager.plusAccessState,
      termsCohort: termsCohort,
      hardPaywallEnabled: subscriptionManager.hardPaywallEnabled,
      entitlementResolved: subscriptionManager.hasResolvedEntitlement,
      configurationResolved: subscriptionManager.hasResolvedHardPaywallConfiguration,
      legacySunset: subscriptionManager.legacySunsetPhase(now: now),
      calendar: .current,
      now: now
    )
  }

  private var needsTodayPick: Bool {
    OnboardingTodayPick.load(method: store.contraceptiveMethod) == nil
  }

  private var onboardingTrialActivationRoute: OnboardingTrialActivationRoute {
    OnboardingTrialActivationRoute.resolve(
      hasEntitlement: subscriptionManager.hasEntitlement,
      entitlementResolved: subscriptionManager.hasResolvedEntitlement,
      configurationResolved: subscriptionManager.hasResolvedHardPaywallConfiguration
    )
  }

  var body: some View {
    ZStack {
      // Main content
      ZStack {
        if onboardingStep < OnboardingFlow.Step.productDemo.rawValue {
          ProtectionPlanOnboardingShell(
            model: protectionPlanModel,
            splashActive: isLoading,
            onIntroFinished: handoffFromProtectionPlanIntro
          )
          .transition(.opacity)
        } else {
	        switch OnboardingFlow.visibleStep(
            for: onboardingStep,
            isPlus: subscriptionManager.hasPlusAccess,
            selectedFreePlan: onboardingSelectedFreePlan,
            needsTodayPick: needsTodayPick
          ) {
	        case .welcome, .analyticsConsent, .productDemo, .plusBlockingDemo:
	          // Retired. The intro shell owns raw steps 0 and 1, and `visibleStep`
	          // resumes the two legacy demo steps on `.painPoints`, so these arms
	          // only keep the switch exhaustive.
	          Color.clear

	        case .reviewPrompt:
	          // Retired step: `visibleStep` migrates it forward to `.painPoints`, so
	          // this arm only exists to keep the switch exhaustive and is never shown.
	          Color.clear

	        case .missFrequency:
	          OnboardingQuestionView(
	            question: .missFrequency(),
	            progress: ProtectionPlanProgressIndex.progress(for: .missFrequency),
	            picked: store.missFrequency.map { [$0] } ?? [],
	            onBack: { goBack(from: .missFrequency) },
	            onAnswer: { picked in
	              store.missFrequency = picked.first
	              advanceAfterChoice(from: .missFrequency)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .painPoints:
	          OnboardingQuestionView(
	            question: .painPoints(),
	            progress: ProtectionPlanProgressIndex.progress(for: .painPoints),
	            picked: protectionPlanModel.distractionChoices,
	            onBack: { goBack(from: .painPoints) },
	            onAnswer: { picked in
	              protectionPlanModel.recordDistractionChoices(picked)
	              ProductAnalyticsTelemetry.live.onboardingDistractionChoicesCompleted()
	              continueSetupStep(from: .painPoints)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .missFeeling:
	          OnboardingQuestionView(
	            question: .missFeeling(),
	            progress: ProtectionPlanProgressIndex.progress(for: .missFeeling),
	            picked: protectionPlanModel.missFeeling.map { [$0] } ?? [],
	            onBack: { goBack(from: .missFeeling) },
	            onAnswer: { picked in
	              protectionPlanModel.recordMissFeeling(picked.first)
	              advanceAfterChoice(from: .missFeeling)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .goal:
	          OnboardingQuestionView(
	            question: .goal(),
	            progress: ProtectionPlanProgressIndex.progress(for: .goal),
	            picked: protectionPlanModel.delayConsequence.map { [$0] } ?? [],
	            onBack: { goBack(from: .goal) },
	            onAnswer: { picked in
	              protectionPlanModel.recordDelayConsequence(picked.first)
	              ProductAnalyticsTelemetry.live.onboardingDelayConsequenceCompleted()
	              advanceAfterChoice(from: .goal)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .method:
	          OnboardingQuestionView(
	            question: .method(),
	            progress: ProtectionPlanProgressIndex.progress(for: .method),
	            picked: store.hasChosenContraceptiveMethod ? [store.contraceptiveMethod] : [],
	            onBack: { goBack(from: .method) },
	            onAnswer: { picked in
	              if let method = picked.first {
	                store.contraceptiveMethod = method
	              }
	              advanceAfterChoice(from: .method)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .schedule where store.contraceptiveMethod == .pill:
	          TodayPillView(
	            store: store,
	            progress: ProtectionPlanProgressIndex.progress(for: .schedule),
	            onBack: { goBack(from: .schedule) },
            onContinue: { pick in
              pick.save()
              continueSetupStep(from: .schedule)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .schedule:
	          RoutineDialView(
	            method: RoutineDialMethod(store.contraceptiveMethod) ?? .patch,
	            store: store,
	            progress: ProtectionPlanProgressIndex.progress(for: .schedule),
	            onBack: { goBack(from: .schedule) },
            onContinue: { pick in
              pick.save()
              continueSetupStep(from: .schedule)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .reminderTime:
	          ProtectionPlanReminderTimeView(
	            progress: ProtectionPlanProgressIndex.progress(for: .reminderTime),
	            todayPick: OnboardingTodayPick.load(method: store.contraceptiveMethod),
	            onBack: { goBack(from: .reminderTime) },
	            onContinue: {
                // Arriving at the plan from the flow rebuilds it, so play the reveal
                // animation. (Returning from app blocking keeps the flag set and skips it.)
                protectionPlanModel.hasRevealedDiagnosisPlan = false
                continueSetupStep(from: .reminderTime)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .riskWindow:
	          OnboardingQuestionView(
	            question: .riskWindow(),
	            progress: ProtectionPlanProgressIndex.progress(for: .riskWindow),
	            picked: protectionPlanModel.riskWindow.map { [$0] } ?? [],
	            onBack: { goBack(from: .riskWindow) },
	            onAnswer: { picked in
	              protectionPlanModel.recordRiskWindow(picked.first)
	              advanceAfterChoice(from: .riskWindow)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .reminderPlan:
	          ProtectionPlanDiagnosisView(
	            model: protectionPlanModel,
	            onBack: { goBack(from: .reminderPlan) },
	            onContinue: {
                // Mark the reveal as played so returning here from app-blocking setup
                // shows the finished plan instead of replaying the loading animation.
                protectionPlanModel.hasRevealedDiagnosisPlan = true
                continueSetupStep(from: .reminderPlan)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

        case .draftBlockedApps:
          // Retired step: `visibleStep` resumes it on `.method`, so this arm only
          // keeps the switch exhaustive and is never shown.
          Color.clear

        case .acquisitionSource:
	          OnboardingQuestionView(
	            question: .acquisitionSource(),
	            progress: ProtectionPlanProgressIndex.progress(for: .acquisitionSource),
	            picked: store.acquisitionSource.map { [$0] } ?? [],
	            onBack: { goBack(from: .acquisitionSource) },
	            onSkip: { lowRiskAdvance(from: .acquisitionSource) },
	            onAnswer: { picked in
	              guard let source = picked.first else { return }
	              store.acquisitionSource = source
	              ProductAnalyticsTelemetry.live.onboardingAcquisitionSourceCompleted(source)
	              // If RevenueCat already configured this session (e.g. offerings were
	              // prefetched), forward the source now so the subscriber attribute
	              // exists before any same-session purchase (#197); otherwise the
	              // configure-time attribution pass picks it up from PillStore.
	              SubscriptionManager.shared.recordAcquisitionSource(source)
	              advanceAfterChoice(from: .acquisitionSource)
	            }
	          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .mechanismProof:
	          ProtectionPlanMechanismProofView(
	            model: protectionPlanModel,
	            onBack: {
                lowRiskTransition(to: .reminderPlan)
	            },
	            onContinue: {
                continueSetupStep(to: .trialGranted)
	            }
          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .paywall, .freePlanConfirmation:
	          // Retired (issue #164 / ADR 0007): the onboarding paywall and the
	          // free-plan confirmation behind it were replaced by the Trial Granted
	          // Moment. `visibleStep` migrates both forward to `.trialGranted`, so
	          // these arms are unreachable and only keep the switch exhaustive.
	          Color.clear

	        case .onboardingPaywall:
	          // Retired with the ENG-204 test; `visibleStep` resumes it at app blocking.
	          Color.clear

	        case .trialGranted:
	          TrialGrantedMomentView(
	            onBack: {
                lowRiskTransition(to: .reminderPlan)
	            },
	            onContinue: {
                continueSetupStep(to: .appBlocking)
	            }
	          )
	          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .appBlocking:
	          appBlockingStep
	          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .move(edge: .trailing)
            ))

	        case .protectionPlanReady:
	          ProtectionPlanReadyView(
	            onContinue: {
                // Hands off into the app. Core onboarding was already counted at the
                // reminder plan; this terminal boundary classifies genuine protection.
                continueSetupStep(from: .protectionPlanReady)
	            }
          )
          .transition(
            .asymmetric(
              insertion: .move(edge: .trailing),
              removal: .opacity
            ))

	        case .complete, nil:
	          if rootCommerceGate == .verifyingAccess {
	            CommerceAccessVerificationView(
	              isWorking: isResolvingRootCommerce,
	              didFail: rootCommerceResolutionFailed,
	              onRetry: refreshRootCommerceAccess,
	              onRestore: restoreRootCommerceAccess
	            )
	            .transition(.opacity)
	            .task {
	              await resolveRootCommerceAccess()
	            }
	          } else {
	            MainTabView()
	            .transition(.opacity)
	            .onAppear {
	              evaluateExistingUserTrialGrant()
	              evaluateLegacySunset()
	              scheduleWhatsNewCheck()
	            }
	            .onChange(of: subscriptionManager.hasResolvedEntitlement) { _, _ in
	              // Entitlement usually resolves after the first render — re-run
	              // the check once RevenueCat state is actually known.
	              evaluateExistingUserTrialGrant()
	              evaluateLegacySunset()
	              scheduleWhatsNewCheck()
	            }
	            .onChange(of: subscriptionManager.hasResolvedHardPaywallConfiguration) { _, _ in
	              evaluateLegacySunset()
	              scheduleWhatsNewCheck()
	            }
	            .onChange(of: subscriptionManager.hasPlusAccess) { _, _ in
	              // A lapsed subscription or an expired trial starts the sunset then.
	              evaluateLegacySunset()
	            }
	            .onChange(of: scenePhase) { _, phase in
	              guard phase == .active else { return }
	              evaluateLegacySunset()
	              scheduleWhatsNewCheck()
	            }
	            .sheet(
	              isPresented: $showUpdateTrialAnnouncement,
	              onDismiss: {
	                // Chain into the Settings blocker editor only after the
	                // announcement has fully dismissed — presenting a second sheet
	                // while the first is still up is dropped by SwiftUI.
	                if updateTrialWantsBlockerSetup {
	                  updateTrialWantsBlockerSetup = false
	                  showUpdateTrialBlockerSetup = true
	                } else {
	                  scheduleWhatsNewCheck()
	                }
	              }
	            ) {
	              UpdateTrialAnnouncementView(
	                onSetUpBlocking: {
	                  updateTrialWantsBlockerSetup = true
	                  showUpdateTrialAnnouncement = false
	                },
	                onDismiss: {
	                  showUpdateTrialAnnouncement = false
	                }
	              )
	              .presentationDetents([.height(UpdateTrialAnnouncementView.presentationHeight)])
	              .presentationDragIndicator(.hidden)
	              .presentationBackground(PillieTheme.bg)
	            }
	            .sheet(isPresented: $showUpdateTrialBlockerSetup, onDismiss: scheduleWhatsNewCheck) {
	              // The existing Settings blocker editor: completing setup here
	              // runs under the freshly granted trial's Plus Access, so a valid
	              // save activates blocking exactly like any Plus user's.
	              BlockedAppsEditor(surface: .updateTrial)
	            }
	            .fullScreenCover(
	              item: $legacySunsetNotice,
	              onDismiss: {
	                // The plans open only once the notice has fully gone.
	                if legacySunsetWantsPlans {
	                  legacySunsetWantsPlans = false
	                  showLegacySunsetPlans = true
	                } else {
	                  scheduleWhatsNewCheck()
	                }
	              }
	            ) { content in
	              LegacySunsetNoticeView(
	                content: content,
	                onSeeOptions: {
	                  ProductAnalyticsTelemetry.live.legacySunsetNoticeOptionsTapped()
	                  legacySunsetWantsPlans = true
	                  legacySunsetNotice = nil
	                },
	                onNotNow: {
	                  ProductAnalyticsTelemetry.live.legacySunsetNoticeDismissed()
	                  legacySunsetNotice = nil
	                }
	              )
	              .onAppear { ProductAnalyticsTelemetry.live.legacySunsetNoticeViewed() }
	            }
	            .fullScreenCover(isPresented: $showLegacySunsetPlans) {
	              HonestPaywallHost(
	                entry: .legacySunset,
	                surface: .legacySunset,
	                onDismiss: { showLegacySunsetPlans = false }
	              )
	            }
	            .whatsNewPanel($whatsNew)
	            .onChange(of: showLegacySunsetPlans) { _, showing in
	              if !showing { scheduleWhatsNewCheck() }
	            }
	          }
	        }
        }
      }
      .font(.pillieBody())

      // Splash screen overlay
      if isLoading {
        ZStack {
          PillieTheme.coral
            .ignoresSafeArea()

          Image("SplashIcon")
            .resizable()
            .scaledToFit()
            .frame(width: 120, height: 120)
            .clipShape(Circle())
            .overlay(
              Circle()
                .stroke(Color.white.opacity(0.6), lineWidth: 3)
            )
            .shadow(color: Color.black.opacity(0.15), radius: 20, y: 8)
            .scaleEffect(iconScale)
        }
        .transition(.opacity)
        .zIndex(1)
        .allowsHitTesting(false)
      }
    }
    #if DEBUG
    .overlay(alignment: .bottomTrailing) {
      if !isLoading, OnboardingFlow.isOnboardingActive(rawStep: onboardingStep) {
        DeveloperMenuEntryButton()
          .padding(.trailing, 16)
          .padding(.bottom, 28)
      }
    }
    .onReceive(NotificationCenter.default.publisher(for: .pillieDebugQADidApply)) { _ in
      evaluateExistingUserTrialGrant()
      evaluateLegacySunset()
    }
    .onReceive(NotificationCenter.default.publisher(for: .pillieDebugPresentWhatsNew)) { note in
      whatsNew = note.object as? WhatsNewPresentation
    }
    #endif
    .task {
      withAnimation(.easeOut(duration: 0.5)) {
        iconScale = 1.0
      }
      if !ProcessRuntime.isRunningTests {
        try? await Task.sleep(for: .seconds(1.5))
      }
      withAnimation(.easeInOut(duration: 0.4)) {
        isLoading = false
      }
      // Entitlement may have resolved while the splash was still covering the
      // app; the announcement check waits for the splash, so re-run it now.
      evaluateExistingUserTrialGrant()
      scheduleWhatsNewCheck()
    }
    .onAppear {
      resumeMovedOnboardingStep()
      normalizeVisibleOnboardingStep()
      trackOnboardingStepViewed(onboardingStep)
    }
    .onChange(of: onboardingStep) { _, newStep in
      trackOnboardingStepViewed(newStep)
    }
    .onChange(of: subscriptionManager.hasPlusAccess) { _, _ in
      normalizeVisibleOnboardingStep()
    }
  }

  /// Issue #165 (ADR 0007): grant the Reverse Trial to the existing base on
  /// first launch after the introducing update. Runs whenever the onboarded
  /// main UI is (re)entered, when entitlement state resolves, and when the
  /// splash clears; `ExistingUserTrialGrant` decides, this method executes —
  /// grant, `trial_granted` (source: update), the one-shot persisted window,
  /// and the announcement sheet.
  private func evaluateExistingUserTrialGrant() {
    // Never present the announcement while the splash still covers the app —
    // undecided states leave the window open, so the check re-runs after it.
    guard !isLoading else { return }

    let defaults = UserDefaults.standard
    let termsCohort = currentTrialTermsCohort
    let retiredArm = RetiredOnboardingPaywallArm()
    let wasHardTrialArm = retiredArm.isHardTrial
    let decision = ExistingUserTrialGrant.evaluate(
      for: ExistingUserTrialGrant.State(
        isOnboardingComplete: !OnboardingFlow.isOnboardingActive(rawStep: onboardingStep),
        isEntitlementResolved: subscriptionManager.hasResolvedEntitlement,
        hasEntitlement: subscriptionManager.hasEntitlement,
        hasTrialGrant: subscriptionManager.trialGrantDate != nil,
        termsCohort: termsCohort,
        alreadyHandled: defaults.bool(forKey: ExistingUserTrialGrant.handledStorageKey),
        wasHardTrialArm: wasHardTrialArm
      )
    )

    if ExistingUserTrialGrant.closesWindow(decision) {
      defaults.set(true, forKey: ExistingUserTrialGrant.handledStorageKey)
    }
    if !wasHardTrialArm || ExistingUserTrialGrant.closesWindow(decision) {
      retiredArm.clear()
    }
    guard decision == .grantAndAnnounce else { return }

    // Same once-only contract as the Trial Granted Moment: the event fires iff
    // the grant was actually written.
    subscriptionManager.updateActiveDaySchedule(pack: store.activePack)
    if subscriptionManager.grantReverseTrial(termsCohort: termsCohort) {
      ProductAnalyticsTelemetry.live.updateTrialGranted()
    }
    showUpdateTrialAnnouncement = true
  }

  /// The "What's New" panel for this version, once, after the app has loaded
  /// and before anything else pops up. The short wait lets a presentation
  /// decided on the same pass start first (Home presents the trial-end paywall
  /// a tick late), so the classifier sees it and defers.
  private func scheduleWhatsNewCheck() {
    guard !whatsNewCheckScheduled, whatsNew == nil, !isLoading else { return }
    whatsNewCheckScheduled = true
    Task { @MainActor in
      try? await Task.sleep(for: .milliseconds(600))
      whatsNewCheckScheduled = false
      presentWhatsNewIfEligible()
    }
  }

  private func presentWhatsNewIfEligible() {
    guard whatsNew == nil else { return }
    let decision = WhatsNewEligibility.evaluate(
      WhatsNewEligibility.State(
        currentVersion: WhatsNewSeenVersion.current(),
        lastSeenVersion: WhatsNewSeenVersion.lastSeen(),
        isOnboardingComplete: !OnboardingFlow.isOnboardingActive(rawStep: onboardingStep),
        isSplashShowing: isLoading,
        isOtherPresentationActive: isOtherRootPresentationActive
      )
    )
    guard case .show(let release) = decision else { return }
    whatsNew = WhatsNewPresentation(release: release, source: .launch)
  }

  /// Anything that owns the screen now or is about to: the update-trial
  /// announcement and its blocker setup, the access check, the trial-end
  /// paywall Home is about to present, or any sheet already up.
  private var isOtherRootPresentationActive: Bool {
    showUpdateTrialAnnouncement
      || showUpdateTrialBlockerSetup
      || legacySunsetNotice != nil
      || showLegacySunsetPlans
      || legacySunsetNoticeIsDue
      || rootCommerceGate == .verifyingAccess
      || trialEndPaywallIsDue
      || Self.rootIsPresenting
  }

  /// Mirrors Home's auto-present decision. Unresolved commerce state counts
  /// as due, because Home has not decided yet.
  private var trialEndPaywallIsDue: Bool {
    let manager = subscriptionManager
    guard manager.hasResolvedEntitlement, manager.hasResolvedHardPaywallConfiguration else { return true }
    let cohort = manager.trialTermsCohort
      ?? manager.trialGrantDate.map(HardPaywallPolicy.cohort(forTrialGrantedAt:))
      ?? .preCutover
    #if DEBUG
    let now = manager.debugTrialEndEvaluationDate ?? Date()
    #else
    let now = Date()
    #endif
    let legacySunset = manager.legacySunsetPhase(now: now)
    return TrialEndPaywallAutoPresentation.shouldPresent(
      state: manager.plusAccessState,
      terms: HardPaywallPolicy.terms(
        for: cohort,
        hardPaywallEnabled: manager.hardPaywallEnabled,
        legacySunset: legacySunset
      ),
      termsCohort: cohort,
      entitlementResolved: true,
      configurationResolved: true,
      alreadyShown: UserDefaults.standard.bool(forKey: TrialEndPaywallAutoPresentation.shownStorageKey),
      rollbackAlreadyShown: UserDefaults.standard.bool(
        forKey: TrialEndPaywallAutoPresentation.rollbackShownStorageKey
      ),
      legacySunset: legacySunset,
      calendar: .current,
      now: now
    )
  }

  private var legacySunsetNoticeIsDue: Bool {
    LegacySunsetNoticeContent.isDue(
      offer: subscriptionManager.legacySunsetOffer,
      hasPlusAccess: subscriptionManager.hasPlusAccess,
      alreadyShown: UserDefaults.standard.bool(forKey: LegacySunsetNoticeContent.shownStorageKey),
      calendar: .current,
      now: Date()
    )
  }

  /// ADR 0008: a grandfathered install that does not pay starts its 7 free
  /// days on the first launch of this version where commerce state is known,
  /// then sees the thank-you notice once. `LegacySunsetStart` decides; the
  /// manager writes the start date once.
  private func evaluateLegacySunset() {
    guard !isLoading else { return }
    let manager = subscriptionManager
    let decision = LegacySunsetStart.evaluate(
      LegacySunsetStart.State(
        termsCohort: manager.resolvedTermsCohort,
        alreadyStarted: manager.legacySunset != nil,
        isOnboardingComplete: !OnboardingFlow.isOnboardingActive(rawStep: onboardingStep),
        isEntitlementResolved: manager.hasResolvedEntitlement,
        isConfigurationResolved: manager.hasResolvedHardPaywallConfiguration,
        hardPaywallEnabled: manager.hardPaywallEnabled,
        hasPlusAccess: manager.hasPlusAccess
      )
    )
    if decision == .start {
      manager.startLegacySunset()
    }
    guard legacySunsetNoticeIsDue, legacySunsetNotice == nil else { return }
    guard whatsNew == nil, !showUpdateTrialAnnouncement, !Self.rootIsPresenting else {
      retryLegacySunsetNoticeSoon()
      return
    }
    guard let offer = manager.legacySunsetOffer,
          let content = LegacySunsetNoticeContent.make(offer: offer, calendar: .current, now: Date())
    else { return }
    UserDefaults.standard.set(true, forKey: LegacySunsetNoticeContent.shownStorageKey)
    // Same one-tick deferral as Home's covers: a write from inside an
    // update pass can be rolled back.
    DispatchQueue.main.async { legacySunsetNotice = content }
  }

  /// The notice is due but something else owns the screen. Looks again each
  /// second until that closes, so a sunset that starts under a sheet or the
  /// What's New panel still gives its notice in the same session.
  private func retryLegacySunsetNoticeSoon() {
    guard !legacySunsetRetryScheduled else { return }
    legacySunsetRetryScheduled = true
    Task { @MainActor in
      try? await Task.sleep(for: .seconds(1))
      legacySunsetRetryScheduled = false
      evaluateLegacySunset()
    }
  }

  /// Home presents its sheets and covers from inside the tab panes, and they
  /// all land on the window's root controller: the one place to ask.
  private static var rootIsPresenting: Bool {
    UIApplication.shared.connectedScenes
      .compactMap { ($0 as? UIWindowScene)?.keyWindow?.rootViewController }
      .contains { $0.presentedViewController != nil }
  }

  private func handoffFromProtectionPlanIntro() {
    guard onboardingStep < OnboardingFlow.Step.productDemo.rawValue else { return }
    withAnimation(.easeInOut(duration: 0.3)) {
      setOnboardingStep(OnboardingFlow.firstQuestion)
    }
  }

  private func setOnboardingStep(_ step: OnboardingFlow.Step) {
    let previousStep = onboardingStep
    let nextStep = step.rawValue
    onboardingTelemetry.stepCompleted(from: previousStep, to: nextStep)

    if OnboardingFlow.completedOnboarding(from: previousStep, to: nextStep) {
      // Classify the optional blocker outcome at the terminal handoff. Core
      // onboarding was already counted at reminderPlan -> trialGranted.
      // Reminder-only completion reports
      // `reminder_only_completion`; only genuine activation (saved blocker config +
      // Screen Time authorization) reports `protection_plan_activated`.
      ProductAnalyticsTelemetry.live.onboardingOutcomeClassified(
        ProtectionPlanCompletion.outcome(for: currentCompletionState)
      )
      TodayPillCommit.clear()
    }

    onboardingStep = nextStep
    UserDefaults.standard.set(nextStep, forKey: OnboardingFlow.stepStorageKey)
    #if DEBUG || PILLIE_FRAME_PROBE
    TabSwitchFrameProbe.shared.monitor("\(step)-\(store.contraceptiveMethod.rawValue)")
    #endif
  }

  /// The blocker/entitlement state captured at the moment onboarding completes.
  private var currentCompletionState: ProtectionPlanCompletion.State {
    let blocking = AppBlockingManager.shared
    return ProtectionPlanCompletion.State(
      isEntitled: subscriptionManager.hasPlusAccess,
      screenTimeAuthorized: blocking.authorizationStatus == .approved,
      // A non-empty saved selection — independent of the blocking-enabled pause toggle.
      blockerConfigSaved: blocking.hasAppsSelected
    )
  }

  private var blockerAuthorizationAnalyticsState: AnalyticsAuthorizationState {
    switch AppBlockingManager.shared.authorizationStatus {
    case .notDetermined: return .notRequested
    case .denied: return .denied
    case .approved: return .authorized
    }
  }

  private func trackOnboardingStepViewed(_ step: Int) {
    onboardingTelemetry.stepViewed(step)
  }

  private func resumeMovedOnboardingStep() {
    guard let resumed = OnboardingFlow.resumeStep(for: onboardingStep, needsTodayPick: needsTodayPick),
          resumed.rawValue != onboardingStep else { return }
    onboardingStep = resumed.rawValue
    UserDefaults.standard.set(resumed.rawValue, forKey: OnboardingFlow.stepStorageKey)
  }

  private func normalizeVisibleOnboardingStep() {
    guard let visibleStep = OnboardingFlow.visibleStep(
      for: onboardingStep,
      isPlus: subscriptionManager.hasPlusAccess,
      selectedFreePlan: onboardingSelectedFreePlan,
      needsTodayPick: needsTodayPick
    ),
    visibleStep.rawValue != onboardingStep else { return }

    onboardingStep = visibleStep.rawValue
    UserDefaults.standard.set(visibleStep.rawValue, forKey: OnboardingFlow.stepStorageKey)
  }

  private var blockingSetupAccess: BlockingSetupAccess {
    BlockingSetupAccess.resolve(
      activation: onboardingTrialActivationRoute,
      hasPlusAccess: subscriptionManager.hasPlusAccess,
      trialGranted: subscriptionManager.trialGrantDate != nil,
      selectedFreePlan: onboardingSelectedFreePlan
    )
  }

  @ViewBuilder
  private var appBlockingStep: some View {
    if blockingSetupAccess == .verifying {
      CommerceAccessVerificationView(
        isWorking: isResolvingOnboardingAccess,
        didFail: onboardingAccessResolutionFailed,
        onRetry: refreshOnboardingAccess,
        onRestore: restoreOnboardingAccess
      )
      .task {
        await resolveOnboardingAccess()
      }
    } else {
      Group {
        if blockingSetupAccess == .locked {
          BlockingSetupLockedView(
            trialEndTerms: onboardingTrialEndTerms,
            onBack: backFromAppBlocking,
            onContinue: continueFromAppBlocking
          )
        } else {
          BlockingRehearsalView(
            distractionChoices: protectionPlanModel.distractionChoices,
            isCovered: isLoading,
            onBack: backFromAppBlocking,
            onContinue: continueFromAppBlocking,
            onRemindersOnly: leaveAppBlockingWithRemindersOnly
          )
        }
      }
      .onAppear {
        grantOnboardingTrialIfNeeded(for: onboardingTrialActivationRoute)
        onboardingTelemetry.blockerSetupStarted()
      }
      .onChange(of: onboardingTrialActivationRoute) { previous, current in
        guard OnboardingTrialActivationRoute.shouldGrantTrial(
          after: previous,
          current: current
        ) else { return }
        grantOnboardingTrialIfNeeded(for: current)
      }
    }
  }

  private func backFromAppBlocking() {
    goBack(from: .appBlocking)
  }

  private func continueFromAppBlocking() {
    guard !onboardingCommerceResolution.isResolving else { return }
    if blockerActivated {
      onboardingTelemetry.blockerSetupCompleted()
    } else {
      onboardingTelemetry.blockerSetupSkipped(
        authorizationState: blockerAuthorizationAnalyticsState
      )
    }
    continueSetupStep(from: .appBlocking)
  }

  private func leaveAppBlockingWithRemindersOnly() {
    guard !onboardingCommerceResolution.isResolving else { return }
    onboardingTelemetry.blockerSetupSkipped(
      authorizationState: blockerAuthorizationAnalyticsState
    )
    lowRiskAdvance(from: .appBlocking)
  }

  private var blockerActivated: Bool {
    ProtectionPlanCompletion.landsOnProtectionPlanReady(for: currentCompletionState)
  }

  private func grantOnboardingTrialIfNeeded(for route: OnboardingTrialActivationRoute) {
    guard route == .grantTrial,
          OnboardingFlow.grantsReverseTrial(on: .appBlocking) else { return }
    let grantDate = Date()
    let termsCohort = TrialInstallCohort.storedAssignment()
      ?? HardPaywallPolicy.cohort(forTrialGrantedAt: grantDate)
    // trial_length_v1 picks the length once, here; a repeat call keeps the grant.
    let trialLength = TrialLengthEnrollment.current()
    subscriptionManager.updateActiveDaySchedule(pack: store.activePack, now: grantDate)
    if subscriptionManager.grantReverseTrial(
      now: grantDate,
      termsCohort: termsCohort,
      length: trialLength.length
    ) {
      TrialLengthEnrollment.expose(trialLength)
      onboardingTelemetry.trialActivated()
    }
  }

  private func refreshOnboardingAccess() {
    Task { await resolveOnboardingAccess() }
  }

  private func resolveOnboardingAccess() async {
    guard !isResolvingOnboardingAccess else { return }
    isResolvingOnboardingAccess = true
    onboardingAccessResolutionFailed = false
    await subscriptionManager.refreshCommerceState()
    onboardingAccessResolutionFailed = onboardingTrialActivationRoute == .verifyingAccess
    isResolvingOnboardingAccess = false
  }

  private func restoreOnboardingAccess() {
    guard !isResolvingOnboardingAccess else { return }
    isResolvingOnboardingAccess = true
    onboardingAccessResolutionFailed = false
    ProductAnalyticsTelemetry.live.restoreStarted(surface: .onboardingVerification)
    Task {
      let outcome = await subscriptionManager.restore()
      ProductAnalyticsTelemetry.live.restoreFinished(outcome, surface: .onboardingVerification)
      if case .failed = outcome {
        onboardingAccessResolutionFailed = true
      }
      isResolvingOnboardingAccess = false
    }
  }

  private func onboardingCompletionRoute(now: Date = Date()) -> OnboardingCompletionRoute {
    let termsCohort = subscriptionManager.trialTermsCohort
      ?? TrialInstallCohort.storedAssignment()
      ?? HardPaywallPolicy.cohort(
        forTrialGrantedAt: subscriptionManager.trialGrantDate ?? now
      )
    return OnboardingCompletionRoute.resolve(
      state: subscriptionManager.plusAccessState,
      termsCohort: termsCohort,
      hardPaywallEnabled: subscriptionManager.hardPaywallEnabled,
      entitlementResolved: subscriptionManager.hasResolvedEntitlement,
      configurationResolved: subscriptionManager.hasResolvedHardPaywallConfiguration,
      legacySunset: subscriptionManager.legacySunsetPhase(now: now),
      calendar: .current,
      now: now
    )
  }

  private func routeOnboardingCompletion(
    response: OnboardingInteractionFeedback.Response
  ) {
    switch onboardingCompletionRoute() {
    case .complete, .hardPaywall:
      // Home owns the canonical trial-end purchase surface. For a resolved
      // hard cohort, entering Home immediately satisfies its auto-presentation
      // contract; there is no continue-free state between these transitions.
      transition(to: .complete, response: response)
    case .awaitingCommerceResolution:
      guard onboardingCommerceResolution.begin() else { return }
      // Persist onboarding completion, but do not fail open into usable Home.
      // The completed-root branch resolves to CommerceAccessVerificationView,
      // which owns progress, retry, and restore until customer info is known.
      // Moving synchronously also avoids a late refresh forcing completion after
      // the user navigates Back from this screen.
      transition(to: .complete, response: response)
    }
  }

  private func refreshRootCommerceAccess() {
    Task { await resolveRootCommerceAccess() }
  }

  private func resolveRootCommerceAccess() async {
    guard !isResolvingRootCommerce else { return }
    isResolvingRootCommerce = true
    rootCommerceResolutionFailed = false
    await subscriptionManager.refreshCommerceState()
    rootCommerceResolutionFailed = rootCommerceGate == .verifyingAccess
    isResolvingRootCommerce = false
  }

  private func restoreRootCommerceAccess() {
    guard !isResolvingRootCommerce else { return }
    isResolvingRootCommerce = true
    rootCommerceResolutionFailed = false
    let cohort = rootTrialEndPaywallCohort
    let terms = onboardingTrialEndTerms
    let termsCohort = currentTrialTermsCohort
    ProductAnalyticsTelemetry.live.trialEndRestoreStarted(
      cohort: cohort,
      terms: terms,
      termsCohort: termsCohort
    )
    Task {
      let outcome = await subscriptionManager.restore()
      ProductAnalyticsTelemetry.live.trialEndRestoreFinished(
        outcome,
        cohort: cohort,
        terms: terms,
        termsCohort: termsCohort
      )
      switch outcome {
      case .restored:
        break
      case .noActivePurchase, .failed:
        rootCommerceResolutionFailed = true
      }
      isResolvingRootCommerce = false
    }
  }

  /// Back from the first question reverses the intro handoff: the shell's model
  /// steps back to Welcome and the step drops below `productDemo`, so the shell
  /// shows Welcome instead of re-firing the handoff.
  private func backFromQuestionsToWelcome() {
    protectionPlanModel.goBack()
    withAnimation(.easeInOut(duration: 0.3)) {
      setOnboardingStep(.welcome)
    }
  }

  private func goBack(from step: OnboardingFlow.Step) {
    guard step != OnboardingFlow.firstQuestion else {
      backFromQuestionsToWelcome()
      return
    }
    if let previous = OnboardingFlow.previousStep(before: step) {
      lowRiskTransition(to: previous)
    }
  }

  private func continueSetupStep(from step: OnboardingFlow.Step) {
    advance(
      from: step,
      response: onboardingFeedback.continueSetupStep(accessibilityReduceMotion: accessibilityReduceMotion)
    )
  }

  private func advanceAfterChoice(from step: OnboardingFlow.Step) {
    advance(
      from: step,
      response: onboardingFeedback.advanceAfterChoice(accessibilityReduceMotion: accessibilityReduceMotion)
    )
  }

  private func lowRiskAdvance(from step: OnboardingFlow.Step) {
    advance(
      from: step,
      response: onboardingFeedback.continueFreePath(accessibilityReduceMotion: accessibilityReduceMotion)
    )
  }

  /// Moves to the step after `step` in `OnboardingFlow.displayOrder`. The ready
  /// screen only follows a saved blocker; without one, and at the end of the
  /// flow, onboarding hands off through the completion route.
  private func advance(
    from step: OnboardingFlow.Step,
    response: OnboardingInteractionFeedback.Response
  ) {
    guard !onboardingCommerceResolution.isResolving,
          let next = OnboardingFlow.nextStep(after: step) else { return }
    if next == OnboardingFlow.completedStep || (next == .protectionPlanReady && !blockerActivated) {
      routeOnboardingCompletion(response: response)
    } else {
      transition(to: next, response: response)
    }
  }

  private func continueSetupStep(to step: OnboardingFlow.Step) {
    transition(
      to: step,
      response: onboardingFeedback.continueSetupStep(
        accessibilityReduceMotion: accessibilityReduceMotion))
  }

  private func lowRiskTransition(to step: OnboardingFlow.Step) {
    transition(
      to: step,
      response: onboardingFeedback.continueFreePath(
        accessibilityReduceMotion: accessibilityReduceMotion))
  }

  private func transition(
    to step: OnboardingFlow.Step,
    response: OnboardingInteractionFeedback.Response
  ) {
    withAnimation(response.motionProfile.animation) {
      setOnboardingStep(step)
    }
  }
}

#Preview {
  ContentView()
    .environment(PillStore.previewStore())
    .environment(AppLanguagePreference())
}

private struct CommerceAccessVerificationView: View {
  let isWorking: Bool
  let didFail: Bool
  let onRetry: () -> Void
  let onRestore: () -> Void
  @Environment(\.locale) private var locale

  var body: some View {
    VStack(spacing: 20) {
      Spacer()

      PillieIcon(.shieldCheck, tone: .coral, size: 28)

      Text(PillieLocalization.string(
        "commerce.access_verification.title",
        table: "Commerce",
        locale: locale
      ))
      .font(.pillieExtraBold(26))
      .foregroundStyle(PillieTheme.textPrimary)
      .multilineTextAlignment(.center)

      Text(PillieLocalization.string(
        didFail
          ? "commerce.access_verification.error"
          : "commerce.access_verification.body",
        table: "Commerce",
        locale: locale
      ))
      .font(.pillieBody())
      .foregroundStyle(PillieTheme.textMuted)
      .multilineTextAlignment(.center)
      .fixedSize(horizontal: false, vertical: true)

      if isWorking {
        ProgressView()
          .tint(PillieTheme.coral)
          .padding(.top, 4)
      } else {
        Button(action: onRetry) {
          Text(PillieLocalization.string(
            "global.action.retry",
            locale: locale
          ))
          .font(.pillie(17, weight: .bold))
          .foregroundStyle(.white)
          .frame(maxWidth: .infinity)
          .frame(height: PillieTheme.ctaHeight)
          .background(PillieTheme.dark)
          .clipShape(Capsule())
        }
        .accessibilityIdentifier("commerceAccessRetryButton")

        Button {
          onRestore()
        } label: {
          Text(PillieLocalization.string(
            "paywall.action.restore",
            table: "Commerce",
            locale: locale
          ))
          .font(.pillie(15, weight: .semibold))
          .foregroundStyle(PillieTheme.textMuted)
        }
        .accessibilityIdentifier("commerceAccessRestoreButton")
      }

      Spacer()
    }
    .padding(.horizontal, 32)
    .background(PillieTheme.bg.ignoresSafeArea())
    .accessibilityIdentifier("commerceAccessVerification")
  }
}
