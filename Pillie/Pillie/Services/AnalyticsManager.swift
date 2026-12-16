//
//  AnalyticsManager.swift
//  Pillie
//

import Foundation
import PostHog
import os

final class AnalyticsManager: AnalyticsTracking {
  static let shared = AnalyticsManager()

  private var isConfigured = false
  private let defaults: UserDefaults
  private let client: ProductAnalyticsClient
  private let infoDictionary: [String: Any]?
  private let sessionID: String

  /// `true` when `configure()` ran but found no usable `PostHogProjectToken`, so the
  /// SDK was never set up and every event is dropped. Surfaced (not silent) because a
  /// missing token is what reduced PostHog install coverage to ~25% (#140). Observable
  /// for tests and asserted loudly in DEBUG.
  private(set) var didFailConfiguration = false

  init(
    defaults: UserDefaults = .standard,
    client: ProductAnalyticsClient = PostHogAnalyticsClient(),
    infoDictionary: [String: Any]? = nil,
    sessionID: String = UUID().uuidString
  ) {
    self.defaults = defaults
    self.client = client
    self.infoDictionary = infoDictionary
    self.sessionID = sessionID
  }

  // Product analytics is collected for everyone — there is no consent gate or
  // opt-out. The telemetry payload is PII-free by construction (low-cardinality
  // labels only; see AnalyticsPayload), so capture is always enabled.
  var isAnalyticsEnabled: Bool { true }

  func configure() {
    guard !isConfigured else { return }
    guard let projectToken = infoDictionaryString("PostHogProjectToken"), !projectToken.isEmpty
    else {
      reportConfigurationFailure()
      return
    }

    let host = infoDictionaryString("PostHogHost") ?? "https://us.i.posthog.com"
    client.configure(
      ProductAnalyticsConfiguration(
        projectToken: projectToken,
        host: host,
        captureApplicationLifecycleEvents: false,
        captureScreenViews: false,
        captureElementInteractions: false,
        // PostHogReplayIntegration.requiresSwizzling — with swizzling off the SDK
        // silently skips installing session replay even when sessionReplay is true.
        // Auto-capture stays off regardless: lifecycle/screen-view/element/survey
        // flags below are what actually enable the other swizzling integrations.
        enableSwizzling: true,
        // Exposure is captured by hand, at the trial_length_v1 grant.
        sendFeatureFlagEvent: false,
        // The trial grant can land early in onboarding, so the trial-length flag
        // must already be cached.
        preloadFeatureFlags: true,
        setDefaultPersonProperties: false,
        sessionReplay: true,
        sessionReplayScreenshotMode: true,
        sessionReplayMaskAllTextInputs: true,
        sessionReplayMaskAllImages: true,
        sessionReplayMaskAllSandboxedViews: true,
        surveys: false,
        isOptedOut: !isAnalyticsEnabled,
        personProfilesAlways: true,
        captureExceptions: true
      ))
    isConfigured = true
    retirePaywallDesignArm()
  }

  /// paywall_design_v1 ended with one paywall for everyone. An install it
  /// enrolled stored its arm here and would otherwise keep tagging every event
  /// with it. Runs once per enrolled install.
  private func retirePaywallDesignArm() {
    let storedArmKey = "paywall_design_v1_arm"
    guard defaults.object(forKey: storedArmKey) != nil else { return }
    client.unregisterSuperProperty("exp_paywall_design")
    defaults.removeObject(forKey: storedArmKey)
  }

  /// The PostHog anonymous distinct id, exposed so RevenueCat can tag the subscriber
  /// with it and join server-side subscription events to the same person. `nil` until
  /// PostHog is configured.
  var distinctId: String? {
    guard isConfigured else { return nil }
    return client.distinctId()
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource? = nil,
    step: AnalyticsStep? = nil,
    stepIndex: Int? = nil,
    screen: AnalyticsScreen? = nil,
    plan: AnalyticsPlan? = nil,
    result: AnalyticsResult? = nil,
    setting: AnalyticsSetting? = nil,
    acquisitionSource: AcquisitionSource? = nil,
    isPlus: Bool? = nil,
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
    let payload = AnalyticsPayload(
      .source(source),
      .step(step),
      .stepIndex(stepIndex),
      .screen(screen),
      .plan(plan),
      .result(result),
      .setting(setting),
      .acquisitionSource(acquisitionSource),
      .isPlus(isPlus),
      .hasBlockingSelection(hasBlockingSelection),
      .interventionCount(interventionCount),
      .shakeCount(shakeCount),
      .trialWarningDay(trialWarningDay),
      .trialEndCohort(trialEndCohort),
      .titleCustomized(titleCustomized),
      .bodyCustomized(bodyCustomized),
      .retryTitleCustomized(retryTitleCustomized),
      .retryBodyCustomized(retryBodyCustomized),
    )

    capture(event, payload: payload, source: source, step: step)
  }

  func trackCustomReminderSave(
    isPlus: Bool,
    titleCustomized: Bool,
    bodyCustomized: Bool,
    retryTitleCustomized: Bool,
    retryBodyCustomized: Bool,
    preset: CustomReminderPreset?,
    editedAfterPreset: Bool
  ) {
    let payload = AnalyticsPayload(
      .source(.settings),
      .setting(.customReminders),
      .isPlus(isPlus),
      .titleCustomized(titleCustomized),
      .bodyCustomized(bodyCustomized),
      .retryTitleCustomized(retryTitleCustomized),
      .retryBodyCustomized(retryBodyCustomized),
      .reminderPreset(preset),
      .reminderPresetEdited(preset == nil ? nil : editedAfterPreset)
    )
    capture(.settingsChangeSaved, payload: payload, source: .settings)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(source),
      .plan(plan),
      .result(result),
      .isPlus(isPlus),
      .paywallSurface(surface)
    )

    capture(event, payload: payload, source: source)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort?,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(source),
      .plan(plan),
      .result(result),
      .isPlus(isPlus),
      .trialTermsCohort(trialTermsCohort),
      .paywallSurface(surface)
    )

    capture(event, payload: payload, source: source)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(source),
      .isPlus(isPlus),
      .trialEndCohort(trialEndCohort),
      .trialTermsCohort(trialTermsCohort),
      .paywallSurface(surface)
    )

    capture(event, payload: payload, source: source)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(source),
      .plan(plan),
      .result(result),
      .isPlus(isPlus),
      .trialEndCohort(trialEndCohort),
      .trialTermsCohort(trialTermsCohort),
      .paywallSurface(surface)
    )

    capture(event, payload: payload, source: source)
  }

  func track(
    _ event: AnalyticsEvent,
    extendSource: TrialEndExtendTrigger,
    extendOffering: String,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(.trialEnd),
      .isPlus(isPlus),
      .trialEndCohort(trialEndCohort),
      .trialTermsCohort(trialTermsCohort),
      .paywallSurface(.trialEnd),
      .extendSource(extendSource),
      .extendOffering(extendOffering)
    )

    capture(event, payload: payload, source: .trialEnd)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort?,
    trialEndCohort: TrialEndPaywallCohort?,
    winback: AnalyticsWinback?,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(source),
      .plan(plan),
      .result(result),
      .isPlus(isPlus),
      .trialEndCohort(trialEndCohort),
      .trialTermsCohort(trialTermsCohort),
      .paywallSurface(surface),
      .winback(winback)
    )

    capture(event, payload: payload, source: source)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    restoreOutcome: RestoreOutcome?,
    trialTermsCohort: TrialTermsCohort?,
    trialEndCohort: TrialEndPaywallCohort?,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(source),
      .isPlus(isPlus),
      .trialEndCohort(trialEndCohort),
      .trialTermsCohort(trialTermsCohort),
      .paywallSurface(surface),
      .restoreOutcome(restoreOutcome)
    )

    capture(event, payload: payload, source: source)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    step: AnalyticsStep?,
    authorizationState: AnalyticsAuthorizationState,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(source),
      .step(step),
      .isPlus(isPlus),
      .authorizationState(authorizationState)
    )

    capture(event, payload: payload, source: source, step: step)
  }

  func track(
    _ event: AnalyticsEvent,
    retryCount: Int,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .isPlus(isPlus),
      .retryCount(retryCount)
    )

    capture(event, payload: payload)
  }

  func track(
    _ event: AnalyticsEvent,
    plusSetupStep: PlusSetupStep?,
    plusSetupAction: AnalyticsPlusSetupAction?,
    completedCount: Int?,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(.home),
      .isPlus(isPlus),
      .plusSetupStep(plusSetupStep),
      .plusSetupAction(plusSetupAction),
      .completedCount(completedCount)
    )

    capture(event, payload: payload, source: .home)
  }

  func track(
    _ event: AnalyticsEvent,
    smartReminderOutcome: AnalyticsSmartReminderOutcome,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .isPlus(isPlus),
      .smartReminderOutcome(smartReminderOutcome)
    )

    capture(event, payload: payload)
  }

  func track(
    _ event: AnalyticsEvent,
    todayAnswer: TodayPillPick.Answer,
    reminderPassed: Bool,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(.onboarding),
      .isPlus(isPlus),
      .todayAnswer(todayAnswer),
      .reminderPassed(reminderPassed)
    )

    capture(event, payload: payload, source: .onboarding)
  }

  func track(
    _ event: AnalyticsEvent,
    streakChange: StreakChangeReport.Change,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .isPlus(isPlus),
      .streakChange(streakChange)
    )

    capture(event, payload: payload)
  }
  func track(
    _ event: AnalyticsEvent,
    onboardingAnswer: OnboardingAnswer,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(.onboarding),
      .isPlus(isPlus),
      .onboardingAnswer(onboardingAnswer)
    )

    capture(event, payload: payload, source: .onboarding)
  }


  func track(
    _ event: AnalyticsEvent,
    reviewMoment: ReviewAsk.Moment,
    isPlus: Bool?
  ) {
    capture(event, payload: AnalyticsPayload(.isPlus(isPlus), .reviewMoment(reviewMoment)))
  }

  func track(
    _ event: AnalyticsEvent,
    blockerSetupSurface: AnalyticsBlockerSetupSurface,
    result: AnalyticsResult?,
    hasBlockingSelection: Bool?,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(.settings),
      .result(result),
      .isPlus(isPlus),
      .hasBlockingSelection(hasBlockingSelection),
      .blockerSetupSurface(blockerSetupSurface)
    )

    capture(event, payload: payload, source: .settings)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    acquisitionSource: AcquisitionSource?,
    garden: GardenEvent?,
    gardenPerson: GardenPersonState?,
    isPlus: Bool?
  ) {
    let payload = AnalyticsPayload(
      .source(source),
      .acquisitionSource(acquisitionSource),
      .isPlus(isPlus),
      .garden(garden),
      .gardenPerson(gardenPerson)
    )

    capture(event, payload: payload, source: source)
  }

  private func capture(
    _ event: AnalyticsEvent,
    payload: AnalyticsPayload,
    source: AnalyticsSource? = nil,
    step: AnalyticsStep? = nil
  ) {
    var properties = payload.properties
    if source == .onboarding, step != nil, event.carriesSplitOnboardingContext {
      properties["app_version"] = .string(
        infoDictionaryString("CFBundleShortVersionString") ?? "unknown")
      properties["app_build"] = .string(infoDictionaryString("CFBundleVersion") ?? "unknown")
      properties["session_id"] = .string(sessionID)
    }

    #if DEBUG
      // Debug builds ship without a PostHog token, so the PII-free event mirror
      // is the simulator verification surface. Person properties read `$set.key=value`.
      let sent = properties.map { "\($0.key)=\($0.value.postHogValue)" }.sorted()
      let setProperties = payload.personProperties.map { "$set.\($0.key)=\($0.value.postHogValue)" }.sorted()
      let line = (sent + setProperties).joined(separator: " ")
      Logger(subsystem: "com.idrisskone.pillie", category: "analytics")
        .debug("Pillie analytics capture: \(event.rawValue, privacy: .public) \(line, privacy: .public)")
    #endif

    guard isConfigured, isAnalyticsEnabled else { return }
    client.capture(
      event: event.rawValue,
      properties: properties,
      personProperties: payload.personProperties
    )
  }

  /// Report a handled failure (#179). Emits two captures:
  ///   • `app_error` — flat, dashboard-friendly (`domain`, `message`, `code`,
  ///     `severity`, plus any `context` entries), the event the founder
  ///     dashboard's error-rate panel plots.
  ///   • `$exception` — the raw error through PostHog Error Tracking, so handled
  ///     failures group by fingerprint next to autocaptured crashes.
  /// PII boundary: `domain`/`severity` are closed enums, `code` is the NSError
  /// code, and `message` is the error's own description — never user content,
  /// tokens, or free-form input. `context` values must be low-cardinality labels
  /// chosen at the call site (e.g. `operation: schedule`).
  /// Expected user cancellations (StoreKit `.userCancelled`) must NOT be routed
  /// here — they keep their product events and stay out of the error rate.
  func trackError(
    _ domain: AppErrorDomain,
    error: Error,
    context: [String: String] = [:],
    severity: AppErrorSeverity = .error
  ) {
    // The `$exception` capture carries only the classification labels — PostHog
    // derives message/stack from the error itself; `app_error` adds the flat
    // `message` + `code` the dashboard plots.
    var exceptionProperties: [String: AnalyticsPropertyValue] = [
      "domain": .string(domain.rawValue),
      "severity": .string(severity.rawValue),
    ]
    for (key, value) in context {
      exceptionProperties[key] = .string(value)
    }
    var properties = exceptionProperties
    properties["message"] = .string(error.localizedDescription)
    properties["code"] = .int((error as NSError).code)

    #if DEBUG
      // Same OSLog mirror as track(): debug builds have no PostHog token, so this
      // is the only way simulator QA can see the error capture.
      Logger(subsystem: "com.idrisskone.pillie", category: "analytics")
        .debug(
          "Pillie analytics capture: \(AnalyticsEvent.appError.rawValue, privacy: .public) \(properties.map { "\($0.key)=\($0.value.postHogValue)" }.sorted().joined(separator: " "), privacy: .public)"
        )
    #endif

    guard isConfigured, isAnalyticsEnabled else { return }
    client.capture(
      event: AnalyticsEvent.appError.rawValue,
      properties: properties,
      personProperties: [:]
    )
    client.captureException(error, properties: exceptionProperties)
  }

  func flush() {
    guard isConfigured, isAnalyticsEnabled else { return }
    client.flush()
  }

  func featureFlag(_ key: String) -> Any? {
    guard isConfigured, isAnalyticsEnabled else { return nil }
    return client.featureFlag(key)
  }

  func registerSuperProperties(_ properties: [String: AnalyticsPropertyValue]) {
    debugLog("register", properties)
    guard isConfigured, isAnalyticsEnabled else { return }
    client.registerSuperProperties(properties)
  }

  /// PostHog's experiment exposure event, sent by hand so it fires only when the
  /// experiment's surface shows. `personProperties` ride it as `$set`; `traits`
  /// stay on the event.
  func captureFeatureFlagCalled(
    _ key: String,
    response: String,
    personProperties: [String: AnalyticsPropertyValue],
    traits: [String: AnalyticsPropertyValue] = [:]
  ) {
    var properties = traits
    properties["$feature_flag"] = .string(key)
    properties["$feature_flag_response"] = .string(response)
    debugLog("$feature_flag_called", properties.merging(personProperties) { $1 })
    guard isConfigured, isAnalyticsEnabled else { return }
    client.capture(
      event: "$feature_flag_called",
      properties: properties,
      personProperties: personProperties
    )
  }

  private func debugLog(_ operation: String, _ properties: [String: AnalyticsPropertyValue]) {
    #if DEBUG
      Logger(subsystem: "com.idrisskone.pillie", category: "analytics")
        .debug(
          "Pillie analytics \(operation, privacy: .public): \(properties.map { "\($0.key)=\($0.value.postHogValue)" }.sorted().joined(separator: " "), privacy: .public)"
        )
    #endif
  }

  /// A missing token used to fail silently — `configure()` returned, every `track`
  /// no-opped, and no one noticed until the funnel looked broken. Make it loud: flag
  /// it for observability (tests, in-app diagnostics) and fault-log it so a tokenless
  /// Release build is visible in Console instead of silently dropping every event.
  /// Debug builds intentionally ship without a token (no dev analytics, no prod
  /// pollution), so this stays a log + flag rather than a crash.
  private func reportConfigurationFailure() {
    didFailConfiguration = true
    os_log(
      .fault,
      "Pillie analytics: PostHogProjectToken missing or empty — analytics disabled and every event will be dropped. Set POSTHOG_PROJECT_TOKEN (Config/Release.xcconfig)."
    )
  }

  private func infoDictionaryString(_ key: String) -> String? {
    let rawValue = infoDictionary?[key] ?? Bundle.main.object(forInfoDictionaryKey: key)
    guard let raw = rawValue as? String else { return nil }
    let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
    guard !value.isEmpty, !value.hasPrefix("$(") else { return nil }
    return value
  }
}

enum AnalyticsPropertyValue: Equatable {
  case string(String)
  case bool(Bool)
  case int(Int)

  var postHogValue: Any {
    switch self {
    case .string(let value):
      return value
    case .bool(let value):
      return value
    case .int(let value):
      return value
    }
  }
}

struct ProductAnalyticsConfiguration: Equatable {
  let projectToken: String
  let host: String
  let captureApplicationLifecycleEvents: Bool
  let captureScreenViews: Bool
  let captureElementInteractions: Bool
  let enableSwizzling: Bool
  let sendFeatureFlagEvent: Bool
  let preloadFeatureFlags: Bool
  let setDefaultPersonProperties: Bool
  let sessionReplay: Bool
  /// PostHog captures SwiftUI replay via periodic screenshots; wireframe mode
  /// cannot see SwiftUI content, so replay requires screenshot mode here.
  let sessionReplayScreenshotMode: Bool
  // Masking controls (#175). This is a health app: pill names, schedules, and
  // health answers must never appear in a recording, so every masking control
  // ships engaged.
  let sessionReplayMaskAllTextInputs: Bool
  let sessionReplayMaskAllImages: Bool
  let sessionReplayMaskAllSandboxedViews: Bool
  let surveys: Bool
  let isOptedOut: Bool
  /// Process person profiles for every event (PostHog `personProfiles = .always`).
  /// Required so that person properties set via `$set` — notably `acquisition_source`
  /// — stick for anonymous users (we never call `identify`, per ADR 0001), letting the
  /// funnel be broken down by source. Default PostHog behavior (`.identifiedOnly`) drops
  /// `$set` for users who never identify.
  let personProfilesAlways: Bool
  /// Auto-capture uncaught NSExceptions / Swift errors as `$exception` events
  /// (PostHog `errorTrackingConfig.autoCapture`), giving the founder dashboard a
  /// crash-rate signal (#179).
  let captureExceptions: Bool
}

protocol ProductAnalyticsClient: AnyObject {
  func configure(_ configuration: ProductAnalyticsConfiguration)
  func capture(
    event: String,
    properties: [String: AnalyticsPropertyValue],
    personProperties: [String: AnalyticsPropertyValue]
  )
  /// Capture a handled error as a `$exception` event so it groups in PostHog
  /// Error Tracking with a stack-classified fingerprint (#179).
  func captureException(_ error: Error, properties: [String: AnalyticsPropertyValue])
  /// The current anonymous distinct id, used to join server-side RevenueCat events
  /// to the same PostHog person. `nil` before the SDK is configured.
  func distinctId() -> String?
  func flush()
  /// Super properties ride every later capture and persist across launches.
  func registerSuperProperties(_ properties: [String: AnalyticsPropertyValue])
  func unregisterSuperProperty(_ key: String)
  /// Reads the cached flag value. Sends no exposure event, since
  /// `sendFeatureFlagEvent` is off.
  func featureFlag(_ key: String) -> Any?
}

/// The failing subsystem carried as `domain` on `app_error`, kept a closed
/// low-cardinality enum (never a raw string) so the "Errors by domain" dashboard
/// panel stays plottable and no free-form text can leak PII (#179).
enum AppErrorDomain: String {
  /// StoreKit / RevenueCat purchase flow failures (excluding user cancels).
  case purchase
  /// RevenueCat restore-purchases failures.
  case restore
  /// RevenueCat offerings fetch failures (paywall spinner dead-ends).
  case offerings
  /// Screen Time / FamilyControls authorization and monitoring failures.
  case screenTime = "screen_time"
  /// Local notification authorization and scheduling failures.
  case notifications
  /// Deliberate QA errors fired from the DEBUG smoke deep link.
  case debug
  /// The garden failed to save or to read, or its plant parts failed to load (ENG-301).
  case garden
}

/// Coarse severity on `app_error` so the dashboard can split noise (`warning`)
/// from real failures (`error`) and crashes surfaced manually (`fatal`).
enum AppErrorSeverity: String {
  case warning
  case error
  case fatal
}

// Default no-ops keep the many test spies compiling as the client grows (#179,
// trial_length_v1). `PostHogAnalyticsClient` overrides them for real capture.
extension ProductAnalyticsClient {
  func captureException(_ error: Error, properties: [String: AnalyticsPropertyValue]) {}
  func registerSuperProperties(_ properties: [String: AnalyticsPropertyValue]) {}
  func unregisterSuperProperty(_ key: String) {}
  func featureFlag(_ key: String) -> Any? { nil }
}

final class PostHogAnalyticsClient: ProductAnalyticsClient {
  /// PostHog's capture pipeline does non-trivial synchronous work on the calling
  /// thread. Every call site is a UI action on the main thread, and that work was
  /// measured at ~15ms per event on iOS 27 — enough to drop the first frame of any
  /// animation started in the same interaction (e.g. the tab-switch slide). A serial
  /// queue keeps events ordered while keeping their cost off the render-critical path.
  private let captureQueue = DispatchQueue(
    label: "com.idrisskone.pillie.posthog-capture",
    qos: .utility
  )

  func configure(_ configuration: ProductAnalyticsConfiguration) {
    let config = PostHogConfig(projectToken: configuration.projectToken, host: configuration.host)
    config.captureApplicationLifecycleEvents = configuration.captureApplicationLifecycleEvents
    config.captureScreenViews = configuration.captureScreenViews
    config.enableSwizzling = configuration.enableSwizzling
    config.sendFeatureFlagEvent = configuration.sendFeatureFlagEvent
    config.preloadFeatureFlags = configuration.preloadFeatureFlags
    config.setDefaultPersonProperties = configuration.setDefaultPersonProperties
    config.optOut = configuration.isOptedOut
    config.personProfiles = configuration.personProfilesAlways ? .always : .identifiedOnly
    config.errorTrackingConfig.autoCapture = configuration.captureExceptions

    #if os(iOS)
      config.captureElementInteractions = configuration.captureElementInteractions
      config.sessionReplay = configuration.sessionReplay
      config.sessionReplayConfig.screenshotMode = configuration.sessionReplayScreenshotMode
      config.sessionReplayConfig.maskAllTextInputs = configuration.sessionReplayMaskAllTextInputs
      config.sessionReplayConfig.maskAllImages = configuration.sessionReplayMaskAllImages
      config.sessionReplayConfig.maskAllSandboxedViews =
        configuration.sessionReplayMaskAllSandboxedViews
      if #available(iOS 15.0, *) {
        config.surveys = configuration.surveys
      }
    #endif

    PostHogSDK.shared.setup(config)
  }

  func capture(
    event: String,
    properties: [String: AnalyticsPropertyValue],
    personProperties: [String: AnalyticsPropertyValue]
  ) {
    captureQueue.async {
      PostHogSDK.shared.capture(
        event,
        properties: properties.mapValues(\.postHogValue),
        userProperties: personProperties.isEmpty
          ? nil
          : personProperties.mapValues(\.postHogValue)
      )
    }
  }

  func captureException(_ error: Error, properties: [String: AnalyticsPropertyValue]) {
    captureQueue.async {
      PostHogSDK.shared.captureException(
        error,
        properties: properties.mapValues(\.postHogValue)
      )
    }
  }

  func distinctId() -> String? {
    PostHogSDK.shared.getDistinctId()
  }

  func registerSuperProperties(_ properties: [String: AnalyticsPropertyValue]) {
    captureQueue.async {
      PostHogSDK.shared.register(properties.mapValues(\.postHogValue))
    }
  }

  func unregisterSuperProperty(_ key: String) {
    captureQueue.async {
      PostHogSDK.shared.unregister(key)
    }
  }

  func featureFlag(_ key: String) -> Any? {
    PostHogSDK.shared.getFeatureFlag(key)
  }

  func flush() {
    captureQueue.async {
      PostHogSDK.shared.flush()
    }
  }
}

protocol AnalyticsTracking {
  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    step: AnalyticsStep?,
    stepIndex: Int?,
    screen: AnalyticsScreen?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    setting: AnalyticsSetting?,
    acquisitionSource: AcquisitionSource?,
    isPlus: Bool?,
    hasBlockingSelection: Bool?,
    interventionCount: Int?,
    shakeCount: Int?,
    trialWarningDay: Int?,
    trialEndCohort: TrialEndPaywallCohort?,
    titleCustomized: Bool?,
    bodyCustomized: Bool?,
    retryTitleCustomized: Bool?,
    retryBodyCustomized: Bool?,
  )

  func trackCustomReminderSave(
    isPlus: Bool,
    titleCustomized: Bool,
    bodyCustomized: Bool,
    retryTitleCustomized: Bool,
    retryBodyCustomized: Bool,
    preset: CustomReminderPreset?,
    editedAfterPreset: Bool
  )

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort?,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  )

  /// Every restore event (ENG-74). `restoreOutcome` is `nil` for `restore_started`.
  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    restoreOutcome: RestoreOutcome?,
    trialTermsCohort: TrialTermsCohort?,
    trialEndCohort: TrialEndPaywallCohort?,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    step: AnalyticsStep?,
    authorizationState: AnalyticsAuthorizationState,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    retryCount: Int,
    isPlus: Bool?
  )

  /// The Today Plus setup strip and sheet (ENG-135).
  func track(
    _ event: AnalyticsEvent,
    plusSetupStep: PlusSetupStep?,
    plusSetupAction: AnalyticsPlusSetupAction?,
    completedCount: Int?,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    smartReminderOutcome: AnalyticsSmartReminderOutcome,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    todayAnswer: TodayPillPick.Answer,
    reminderPassed: Bool,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    streakChange: StreakChangeReport.Change,
    isPlus: Bool?
  )

  func track(
    _ event: AnalyticsEvent,
    onboardingAnswer: OnboardingAnswer,
    isPlus: Bool?
  )

  /// Apple's review prompt asked at one of the review ask's moments (ADR 0010).
  func track(
    _ event: AnalyticsEvent,
    reviewMoment: ReviewAsk.Moment,
    isPlus: Bool?
  )

  /// The Trial-End extend offer card (ENG-172). Always `source: trial_end`;
  /// `extendOffering` is the RevenueCat offering that served the card (ENG-325).
  func track(
    _ event: AnalyticsEvent,
    extendSource: TrialEndExtendTrigger,
    extendOffering: String,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  )

  /// The win-back pushes (ENG-173), the wall they open, and the trial-end
  /// conversions they are attributed to.
  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort?,
    trialEndCohort: TrialEndPaywallCohort?,
    winback: AnalyticsWinback?,
    isPlus: Bool?
  )

  /// Blocker setup after onboarding: the blocked-apps editor's Screen Time
  /// ask and its save, with the surface that opened the editor. Always
  /// `source: settings`, the value these events have carried since #163.
  func track(
    _ event: AnalyticsEvent,
    blockerSetupSurface: AnalyticsBlockerSetupSurface,
    result: AnalyticsResult?,
    hasBlockingSelection: Bool?,
    isPlus: Bool?
  )

  /// The garden (ENG-301): its events, and its person properties, which also ride
  /// `app_launched`.
  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    acquisitionSource: AcquisitionSource?,
    garden: GardenEvent?,
    gardenPerson: GardenPersonState?,
    isPlus: Bool?
  )

  /// Report a handled failure as `app_error` + `$exception` (#179).
  func trackError(
    _ domain: AppErrorDomain,
    error: Error,
    context: [String: String],
    severity: AppErrorSeverity
  )
}

// Default no-op so the funnel-focused test recorders that only care about
// track() keep compiling; `AnalyticsManager` provides the real implementation.
extension AnalyticsTracking {
  func trackCustomReminderSave(
    isPlus: Bool,
    titleCustomized: Bool,
    bodyCustomized: Bool,
    retryTitleCustomized: Bool,
    retryBodyCustomized: Bool,
    preset: CustomReminderPreset?,
    editedAfterPreset: Bool
  ) {
    track(
      .settingsChangeSaved,
      source: .settings,
      step: nil,
      stepIndex: nil,
      screen: nil,
      plan: nil,
      result: nil,
      setting: .customReminders,
      acquisitionSource: nil,
      isPlus: isPlus,
      hasBlockingSelection: nil,
      interventionCount: nil,
      shakeCount: nil,
      trialWarningDay: nil,
      trialEndCohort: nil,
      titleCustomized: titleCustomized,
      bodyCustomized: bodyCustomized,
      retryTitleCustomized: retryTitleCustomized,
      retryBodyCustomized: retryBodyCustomized,
    )
  }

  func track(
    _ event: AnalyticsEvent,
    smartReminderOutcome: AnalyticsSmartReminderOutcome,
    isPlus: Bool?
  ) {
    trackLegacy(event, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    todayAnswer: TodayPillPick.Answer,
    reminderPassed: Bool,
    isPlus: Bool?
  ) {
    trackLegacy(event, source: .onboarding, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    streakChange: StreakChangeReport.Change,
    isPlus: Bool?
  ) {
    trackLegacy(event, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    onboardingAnswer: OnboardingAnswer,
    isPlus: Bool?
  ) {
    trackLegacy(event, source: .onboarding, step: onboardingAnswer.step, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    reviewMoment: ReviewAsk.Moment,
    isPlus: Bool?
  ) {
    trackLegacy(event, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    retryCount: Int,
    isPlus: Bool?
  ) {
    trackLegacy(event, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    plusSetupStep: PlusSetupStep?,
    plusSetupAction: AnalyticsPlusSetupAction?,
    completedCount: Int?,
    isPlus: Bool?
  ) {
    trackLegacy(event, source: .home, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    step: AnalyticsStep?,
    authorizationState: AnalyticsAuthorizationState,
    isPlus: Bool?
  ) {
    trackLegacy(event, source: source, step: step, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    restoreOutcome: RestoreOutcome?,
    trialTermsCohort: TrialTermsCohort?,
    trialEndCohort: TrialEndPaywallCohort?,
    isPlus: Bool?
  ) {
    track(
      event,
      source: source,
      surface: surface,
      plan: nil,
      result: restoreOutcome?.analyticsResult,
      trialTermsCohort: trialTermsCohort,
      isPlus: isPlus
    )
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    isPlus: Bool?
  ) {
    trackLegacy(event, source: source, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort?,
    isPlus: Bool?
  ) {
    track(
      event,
      source: source,
      surface: surface,
      plan: plan,
      result: result,
      isPlus: isPlus
    )
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  ) {
    trackLegacy(event, source: source, isPlus: isPlus)
  }

  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  ) {
    track(
      event,
      source: source,
      surface: surface,
      plan: plan,
      result: result,
      isPlus: isPlus
    )
  }

  func track(
    _ event: AnalyticsEvent,
    extendSource: TrialEndExtendTrigger,
    extendOffering: String,
    trialTermsCohort: TrialTermsCohort,
    trialEndCohort: TrialEndPaywallCohort,
    isPlus: Bool?
  ) {
    track(
      event,
      source: .trialEnd,
      surface: .trialEnd,
      trialTermsCohort: trialTermsCohort,
      trialEndCohort: trialEndCohort,
      isPlus: isPlus
    )
  }

  /// Recorders that predate ENG-173 still see the call they already handle,
  /// minus the win-back fields.
  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    surface: AnalyticsPaywallSurface?,
    plan: AnalyticsPlan?,
    result: AnalyticsResult?,
    trialTermsCohort: TrialTermsCohort?,
    trialEndCohort: TrialEndPaywallCohort?,
    winback: AnalyticsWinback?,
    isPlus: Bool?
  ) {
    guard let surface, let trialTermsCohort, let trialEndCohort else {
      track(
        event,
        source: source,
        surface: surface,
        plan: plan,
        result: result,
        trialTermsCohort: trialTermsCohort,
        isPlus: isPlus
      )
      return
    }
    track(
      event,
      source: source,
      surface: surface,
      plan: plan,
      result: result,
      trialTermsCohort: trialTermsCohort,
      trialEndCohort: trialEndCohort,
      isPlus: isPlus
    )
  }

  /// Recorders that predate the editor surface still see the `settings`
  /// event they already handle, minus the surface.
  func track(
    _ event: AnalyticsEvent,
    blockerSetupSurface: AnalyticsBlockerSetupSurface,
    result: AnalyticsResult?,
    hasBlockingSelection: Bool?,
    isPlus: Bool?
  ) {
    track(
      event,
      source: .settings,
      step: nil,
      stepIndex: nil,
      screen: nil,
      plan: nil,
      result: result,
      setting: nil,
      acquisitionSource: nil,
      isPlus: isPlus,
      hasBlockingSelection: hasBlockingSelection,
      interventionCount: nil,
      shakeCount: nil,
      trialWarningDay: nil,
      trialEndCohort: nil,
      titleCustomized: nil,
      bodyCustomized: nil,
      retryTitleCustomized: nil,
      retryBodyCustomized: nil,
    )
  }

  /// Recorders that predate the garden still see the event, minus the garden's fields.
  func track(
    _ event: AnalyticsEvent,
    source: AnalyticsSource?,
    acquisitionSource: AcquisitionSource?,
    garden: GardenEvent?,
    gardenPerson: GardenPersonState?,
    isPlus: Bool?
  ) {
    track(
      event,
      source: source,
      step: nil,
      stepIndex: nil,
      screen: nil,
      plan: nil,
      result: nil,
      setting: nil,
      acquisitionSource: acquisitionSource,
      isPlus: isPlus,
      hasBlockingSelection: nil,
      interventionCount: nil,
      shakeCount: nil,
      trialWarningDay: nil,
      trialEndCohort: nil,
      titleCustomized: nil,
      bodyCustomized: nil,
      retryTitleCustomized: nil,
      retryBodyCustomized: nil,
    )
  }

  private func trackLegacy(
    _ event: AnalyticsEvent,
    source: AnalyticsSource? = nil,
    step: AnalyticsStep? = nil,
    isPlus: Bool?
  ) {
    track(
      event,
      source: source,
      step: step,
      stepIndex: nil,
      screen: nil,
      plan: nil,
      result: nil,
      setting: nil,
      acquisitionSource: nil,
      isPlus: isPlus,
      hasBlockingSelection: nil,
      interventionCount: nil,
      shakeCount: nil,
      trialWarningDay: nil,
      trialEndCohort: nil,
      titleCustomized: nil,
      bodyCustomized: nil,
      retryTitleCustomized: nil,
      retryBodyCustomized: nil,
    )
  }

  func trackError(
    _ domain: AppErrorDomain,
    error: Error,
    context: [String: String],
    severity: AppErrorSeverity
  ) {}
}

enum AnalyticsEvent: String, CaseIterable {
  case appLaunched = "app_launched"
  case appBecameActive = "app_became_active"
  case onboardingStarted = "onboarding_started"
  case onboardingStepViewed = "onboarding_step_viewed"
  case onboardingStepCompleted = "onboarding_step_completed"
  case onboardingBackTapped = "onboarding_back_tapped"
  /// The user finished Pillie's core reminder setup: method, schedule, reminder
  /// time, notification decision, and generated reminder plan. This boundary is
  /// intentionally before the optional Reverse Trial and app-blocking branch.
  case coreOnboardingCompleted = "core_onboarding_completed"
  /// Compatibility alias for dashboards and lifecycle automation. New analysis
  /// should use `core_onboarding_completed`; this event has the same core boundary.
  case onboardingCompleted = "onboarding_completed"
  case reminderOnlyCompletion = "reminder_only_completion"
  case protectionPlanActivated = "protection_plan_activated"
  /// The Reverse Trial announcement became visible. This is exposure only; it
  /// does not imply that a trial grant was successfully written.
  case trialOfferViewed = "trial_offer_viewed"
  /// Pillie's Reverse Trial grant was successfully written during onboarding.
  /// `trial_granted` remains as the compatibility event used by ADR 0007.
  case trialActivated = "trial_activated"
  /// The optional Screen Time/app-selection branch became visible.
  case blockerSetupStarted = "blocker_setup_started"
  /// The user entered the app without finishing optional app blocking.
  case blockerSetupSkipped = "blocker_setup_skipped"
  /// A valid app selection was saved after Screen Time authorization. This
  /// setup milestone is distinct from the terminal protection activation.
  case blockerSetupCompleted = "blocker_setup_completed"
  case blockerConfigSaved = "blocker_config_saved"
  case blockerInterventionFired = "blocker_intervention_fired"
  case paywallViewed = "paywall_viewed"
  case paywallPlanSelected = "paywall_plan_selected"
  case purchaseStarted = "purchase_started"
  case trialStarted = "trial_started"
  /// A Reverse Trial grant was written (ADR 0007). Distinct from `trialStarted`,
  /// which keeps its StoreKit-intro-offer meaning.
  case trialGranted = "trial_granted"
  /// A Reverse Trial's Plus Access ended without conversion (#167 / ADR 0007).
  /// Recorded once, on the first app open at-or-after expiry.
  case trialExpired = "trial_expired"
  case trialBadgeTapped = "trial_badge_tapped"
  case trialStatusSheetViewed = "trial_status_sheet_viewed"
  /// The Plus setup strip was on Today; recorded at most once per day.
  case plusSetupStripViewed = "plus_setup_strip_viewed"
  /// The early gift screen as an offer (ADR 0008); `early_gift_wall_viewed` once it is the wall.
  case earlyGiftViewed = "early_gift_viewed"
  case earlyGiftWallViewed = "early_gift_wall_viewed"
  case earlyGiftClaimTapped = "early_gift_claim_tapped"
  case earlyGiftLaterTapped = "early_gift_later_tapped"
  /// `pillie_plus` turned active while the gift screen was up.
  case earlyGiftClaimed = "early_gift_claimed"
  case earlyGiftRowViewed = "early_gift_row_viewed"
  case earlyGiftRowTapped = "early_gift_row_tapped"
  case plusSetupStripTapped = "plus_setup_strip_tapped"
  case plusSetupStep = "plus_setup_step"
  /// Today's "set up app blocking" card was on screen; at most once per day.
  case homeBlockingCardViewed = "home_blocking_card_viewed"
  case homeBlockingCardTapped = "home_blocking_card_tapped"
  case homeBlockingCardDismissed = "home_blocking_card_dismissed"
  case smartReminderRetryScheduled = "smart_reminder_retry_scheduled"
  case smartReminderRetryFired = "smart_reminder_retry_fired"
  case smartReminderOutcome = "smart_reminder_outcome"
  /// A trial notice was delivered or handled (#168 / ADR 0007). Carries
  /// `day: 10 | 13 | 15` (15 is the expiry-day notice); recorded at most once
  /// per day value (`TrialExpiryWarningDelivery`).
  case trialExpiryWarningSent = "trial_expiry_warning_sent"
  case purchaseCompleted = "purchase_completed"
  case purchaseFailed = "purchase_failed"
  case purchaseCancelled = "purchase_cancelled"
  case restoreStarted = "restore_started"
  /// A restore that confirmed an active Plus entitlement (ENG-74).
  case restoreSucceeded = "restore_succeeded"
  /// A restore that finished normally; carries `reason` (today only
  /// `no_active_purchase`). Before ENG-74 this name meant success.
  case restoreCompleted = "restore_completed"
  /// A restore that could not finish; carries `error_category`.
  case restoreFailed = "restore_failed"
  case continueFreeSelected = "continue_free_selected"
  /// The one-time extend offer on the Trial-End Paywall (ENG-172). Each
  /// carries `extend_source: sheet_cancel | restore_empty` and the
  /// `offering_id` that served it (ENG-325).
  case trialEndExtendOfferShown = "trial_end_extend_offer_shown"
  case trialEndExtendOfferAccepted = "trial_end_extend_offer_accepted"
  case trialEndExtendOfferDismissed = "trial_end_extend_offer_dismissed"
  /// A win-back push (ENG-173) was handed to iOS. Carries `slot: 1 | 2 | 4`;
  /// recorded at most once per slot per install.
  case winbackNotificationScheduled = "winback_notification_scheduled"
  /// A win-back push was tapped. Carries `slot` and `variant`.
  case winbackNotificationOpened = "winback_notification_opened"
  case notificationPermissionRequested = "notification_permission_requested"
  /// The notification authorization prompt resolved (#175). Carries
  /// `result: granted | denied` — the symmetric partner of the requested
  /// event, mirroring the screen_time pair.
  case notificationPermissionCompleted = "notification_permission_completed"
  case screenTimePermissionRequested = "screen_time_permission_requested"
  case screenTimePermissionCompleted = "screen_time_permission_completed"
  /// The blocked-apps editor explained Screen Time before asking for it.
  /// `screen_time_permission_requested` follows only once the user continues.
  case screenTimeLeadInViewed = "screen_time_lead_in_viewed"
  case tabSelected = "tab_selected"
  case settingsSheetOpened = "settings_sheet_opened"
  case settingsChangeSaved = "settings_change_saved"
  case settingsChangeCancelled = "settings_change_cancelled"
  case todayActionStarted = "today_action_started"
  case todayActionCompleted = "today_action_completed"
  case todayActionUndone = "today_action_undone"
  /// Onboarding's "did you take today's?" answer. Carries `answer`
  /// (taken | not_yet) and `reminder_passed`.
  case onboardingTodayAnswer = "onboarding_today_answer"
  /// One answer to an onboarding question. Carries the question's `step` and
  /// `answer`, and `$set`s `onboarding_<step>` on the person.
  case onboardingQuestionAnswered = "onboarding_question_answered"
  /// Today first showed the "First reminder" state with its "Took it" chip.
  /// Recorded once per install.
  case firstReminderStateShown = "first_reminder_state_shown"
  /// The streak moved. Carries `from`, `to` and `reason`
  /// (logged | worn | missed | pack_change | undone).
  case streakChanged = "streak_changed"
  case newPackOrCyclePrompted = "new_pack_or_cycle_prompted"
  case newPackOrCycleStarted = "new_pack_or_cycle_started"
  case plusUpsellViewed = "plus_upsell_viewed"
  case plusUpsellDismissed = "plus_upsell_dismissed"
  case plusUpsellUpgradeTapped = "plus_upsell_upgrade_tapped"
  /// Pillie called Apple's review prompt on its own. `moment` carries which one
  /// (gift_claimed | early_streak | first_seed). Apple decides whether it shows.
  case reviewRequested = "review_requested"
  /// The Rate Pillie link, from `settings` or `whats_new`.
  case ratePillieTapped = "rate_pillie_tapped"
  case openLineSuggestionTapped = "open_line_suggestion_tapped"
  case openLineIssueReportTapped = "open_line_issue_report_tapped"
  /// The blocking rehearsal on the onboarding blocking step. `step` carries the
  /// stage. Who played a beat is in the event name, and a beat she played
  /// with a real shake carries `shake_count` 1.
  case blockingRehearsalStageViewed = "blocking_rehearsal_stage_viewed"
  case blockingRehearsalBeatPlayed = "blocking_rehearsal_beat_played"
  case blockingRehearsalAskAgain = "blocking_rehearsal_ask_again"
  case blockingRehearsalRemindersOnly = "blocking_rehearsal_reminders_only"
  /// A handled failure (#179). Carries `domain` + `message` + `code` + `severity`
  /// via `trackError`, never through the `AnalyticsPayload` envelope.
  case appError = "app_error"
  /// iOS refused the background refresh that tops up the reminder queue
  /// (ENG-176). Recorded at most once per launch; the paired `app_error`
  /// carries the `BGTaskScheduler` code.
  case bgTaskScheduleFailed = "bg_task_schedule_failed"
  // The garden (ENG-301), each sent once by `GardenReport`. Properties in
  // `GardenEvent+Analytics.swift`.
  case gardenOpened = "garden_opened"
  case homeGardenCardViewed = "home_garden_card_viewed"
  case homeGardenCardTapped = "home_garden_card_tapped"
  case gardenSeedsChanged = "garden_seeds_changed"
  case gardenWatered = "garden_watered"
  case gardenSeedMenuOpened = "garden_seed_menu_opened"
  case gardenPlantPlanted = "garden_plant_planted"
  case gardenPlantGrown = "garden_plant_grown"
  case gardenPlantCut = "garden_plant_cut"
  case gardenShelfZoomed = "garden_shelf_zoomed"
  case gardenShelfOfferViewed = "garden_shelf_offer_viewed"
  case gardenShelfUnlocked = "garden_shelf_unlocked"
  case gardenConditionChanged = "garden_condition_changed"
  case gardenWallDied = "garden_wall_died"
  case gardenCanOfferViewed = "garden_can_offer_viewed"
  case gardenCanBought = "garden_can_bought"
  case gardenLockedViewed = "garden_locked_viewed"
}

enum AnalyticsSource: String {
  case onboarding
  case settings
  case home
  case upsell
  /// The one-time Smart Reminders migration notice shown to pre-existing free users
  /// when Smart Reminders moves to Pillie+ (ADR 0004 / #104).
  case migration
  /// The existing-user Reverse Trial grant on first launch after the introducing
  /// update (#165 / ADR 0007), so it splits from `onboarding` grants in the funnel.
  case update
  /// The Trial-End Paywall shown after Reverse Trial expiry (#169 / ADR 0007),
  /// so its funnel splits from onboarding and Settings paywall traffic.
  case trialEnd = "trial_end"
  /// The reminder's Check in action, logged without opening the app.
  case notification
  /// Today's "Took it" chip, shown until the first reminder fires.
  case firstReminder = "first_reminder"
  /// The trial-end wall opened from a win-back push tap (ENG-173).
  case winback
  case earlyGift = "early_gift"
  case whatsNew = "whats_new"
  case appReview = "app_review"
}

/// How a win-back push (ENG-173) rides an event.
enum AnalyticsWinback: Equatable {
  /// The push's own events and the wall it opened: `slot`, and `variant`
  /// when known.
  case push(slot: WinbackSlot, variant: WinbackVariant?)
  /// A trial-end conversion within a day of a push open: `winback_slot` and
  /// `winback_variant`, so the funnel can credit the push.
  case attributed(WinbackOpen)
}

enum AnalyticsPaywallSurface: String, CaseIterable {
  case trialStatus = "trial_status"
  case settingsSubscription = "settings_subscription"
  case protectionOffCard = "protection_off_card"
  case homeBlockingCard = "home_blocking_card"
  case trialEnd = "trial_end"
  case plusUpsell = "plus_upsell"
  /// The onboarding access-verification screen's Restore button (ENG-74).
  case onboardingVerification = "onboarding_verification"
  /// The Garden tab with no Pillie Plus (ENG-304).
  case garden = "garden"
  /// The paywalls opened from App Review's link, never by a customer.
  case appReview = "app_review"
}

/// What opened the blocked-apps editor after onboarding. Sent as `surface`,
/// the key paywall events already use for their entry point.
enum AnalyticsBlockerSetupSurface: String, CaseIterable {
  case settings
  case homeBlockingCard = "home_blocking_card"
  case plusSetup = "plus_setup"
  case updateTrial = "update_trial"
  /// The line under Home's card while blocking is on (ENG-259).
  case homeBlockingLine = "home_blocking_line"
}

enum AnalyticsPlusSetupAction: String, CaseIterable {
  case viewed
  case completed
  case skipped
}

enum AnalyticsAuthorizationState: String, CaseIterable {
  case notRequested = "not_requested"
  case denied
  case authorized
}

enum AnalyticsSmartReminderOutcome: String, CaseIterable {
  case opened
  case completed
}

enum AnalyticsStep: String {
  case welcome
  case analyticsConsent = "analytics_consent"
  case productDemo = "product_demo"
  case plusBlockingDemo = "plus_blocking_demo"
  case reviewPrompt = "review_prompt"
  case painPoints = "pain_points"
  case distractionChoices = "distraction_choices"
  case goal
  case missFrequency = "miss_frequency"
  case missFeeling = "miss_feeling"
  case reason
  case reminderReaction = "reminder_reaction"
  case helpPick = "help_pick"
  case riskWindow = "risk_window"
  case draftBlockedApps = "draft_blocked_apps"
  case acquisitionSource = "acquisition_source"
  case rehearsalReminder = "rehearsal_reminder"
  case rehearsalPaused = "rehearsal_paused"
  case rehearsalShake = "rehearsal_shake"
  case rehearsalAsk = "rehearsal_ask"
  case rehearsalGarden = "rehearsal_garden"
  case rehearsalRefused = "rehearsal_refused"
  case rehearsalPicks = "rehearsal_picks"
  case paywall
  case method
  case schedule
  case reminderTime = "reminder_time"
  case reminderPlan = "reminder_plan"
  case mechanismProof = "mechanism_proof"
  case freePlanConfirmation = "free_plan_confirmation"
  case appBlocking = "app_blocking"
  case protectionPlanReady = "protection_plan_ready"
  // The step label is `trial_granted_moment` (the screen); the `trial_granted`
  // event name stays reserved for the grant itself.
  case trialGranted = "trial_granted_moment"

  init?(onboardingStep: Int) {
    guard let analyticsStep = OnboardingFlow.analyticsStep(for: onboardingStep) else { return nil }
    self = analyticsStep
  }
}

enum AnalyticsScreen: String {
  case home
  case garden
  case calendar
  case settings
}

enum AnalyticsPlan: String {
  case annual
  case monthly
  case lifetime
}

enum AnalyticsResult: String {
  case granted
  case denied
  case failed
  case cancelled
  case completed
}

enum AnalyticsSetting: String {
  case reminderTime = "reminder_time"
  case autoReminderInterval = "auto_reminder_interval"
  case autoReminderRetryLimit = "auto_reminder_retry_limit"
  case supplyReminder = "supply_reminder"
  case `protocol`
  case cycleDay = "cycle_day"
  case blockedApps = "blocked_apps"
  case customReminders = "custom_reminders"
  case subscription
  case gardenWatersItself = "garden_waters_itself"
  case gardenHidden = "garden_hidden"
}

/// What one event carries, as the fields its caller had. Some fields spell the same key
/// (`surface`, `step`, `result`, `reason`); one payload carries at most one of them.
struct AnalyticsPayload {
  private let fields: [AnalyticsField]

  init(_ fields: AnalyticsField...) {
    self.fields = fields
  }

  var properties: [String: AnalyticsPropertyValue] {
    fields.reduce(into: [:]) { properties, field in field.write(into: &properties) }
  }

  /// Person properties (`$set`) to attach to the event. `acquisition_source` is
  /// promoted from an event-only property to a person property so the funnel can be
  /// broken down by source. It rides the event that already carries it (the
  /// acquisition-source onboarding step) — no extra event, no `identify`.
  var personProperties: [String: AnalyticsPropertyValue] {
    fields.reduce(into: [:]) { properties, field in
      switch field {
      case .acquisitionSource:
        field.write(into: &properties)
      case .gardenPerson(let person?):
        properties.merge(person.personProperties) { $1 }
      case .onboardingAnswer(let answer?):
        properties[answer.personProperty] = .string(answer.value)
      default:
        break
      }
    }
  }
}

/// One labelled value on an event. The case owns the spelling of its keys, and `nil`
/// writes nothing, so a caller passes what it has.
enum AnalyticsField {
  case source(AnalyticsSource?)
  case step(AnalyticsStep?)
  case stepIndex(Int?)
  case screen(AnalyticsScreen?)
  case plan(AnalyticsPlan?)
  case result(AnalyticsResult?)
  case setting(AnalyticsSetting?)
  case acquisitionSource(AcquisitionSource?)
  case isPlus(Bool?)
  case hasBlockingSelection(Bool?)
  /// Aggregated shield-intercept count carried by `blocker_intervention_fired`
  /// — one event per flush, never one per intercept (#161).
  case interventionCount(Int?)
  /// Real shakes behind a rehearsal beat she played, carried as `shake_count`
  /// by `blocking_rehearsal_beat_played`.
  case shakeCount(Int?)
  /// The trial day (10 or 13) carried as `day` by `trial_expiry_warning_sent`
  /// (#168 / ADR 0007).
  case trialWarningDay(Int?)
  /// The Trial-End Paywall presentation variant carried as the compatibility
  /// `cohort` key and the explicit `paywall_variant` alias (#169 / ADR 0007).
  case trialEndCohort(TrialEndPaywallCohort?)
  /// The immutable pre/post-cutover trial cohort for issue #257.
  case trialTermsCohort(TrialTermsCohort?)
  case paywallSurface(AnalyticsPaywallSurface?)
  case blockerSetupSurface(AnalyticsBlockerSetupSurface?)
  case authorizationState(AnalyticsAuthorizationState?)
  case retryCount(Int?)
  case smartReminderOutcome(AnalyticsSmartReminderOutcome?)
  case titleCustomized(Bool?)
  case bodyCustomized(Bool?)
  case retryTitleCustomized(Bool?)
  case retryBodyCustomized(Bool?)
  case reminderPreset(CustomReminderPreset?)
  case reminderPresetEdited(Bool?)
  case restoreOutcome(RestoreOutcome?)
  case plusSetupStep(PlusSetupStep?)
  case plusSetupAction(AnalyticsPlusSetupAction?)
  case completedCount(Int?)
  case todayAnswer(TodayPillPick.Answer?)
  /// Writes `step` and `answer`; also `$set` on the person, see `AnalyticsPayload.personProperties`.
  case onboardingAnswer(OnboardingAnswer?)
  case reminderPassed(Bool?)
  case streakChange(StreakChangeReport.Change?)
  case reviewMoment(ReviewAsk.Moment?)
  case extendSource(TrialEndExtendTrigger?)
  case extendOffering(String?)
  case winback(AnalyticsWinback?)
  case garden(GardenEvent?)
  /// Rides the event as `$set` only; see `AnalyticsPayload.personProperties`.
  case gardenPerson(GardenPersonState?)

  fileprivate func write(into properties: inout [String: AnalyticsPropertyValue]) {
    func set(_ key: String, _ value: AnalyticsPropertyValue?) {
      guard let value else { return }
      assert(properties[key] == nil, "Two analytics fields wrote \(key)")
      properties[key] = value
    }
    func set(_ key: String, _ value: String?) { set(key, value.map(AnalyticsPropertyValue.string)) }
    func set(_ key: String, _ value: Bool?) { set(key, value.map(AnalyticsPropertyValue.bool)) }
    func set(_ key: String, _ value: Int?) { set(key, value.map(AnalyticsPropertyValue.int)) }

    switch self {
    case .source(let source): set("source", source?.rawValue)
    case .step(let step): set("step", step?.rawValue)
    case .stepIndex(let index): set("step_index", index)
    case .screen(let screen): set("screen", screen?.rawValue)
    case .plan(let plan): set("plan", plan?.rawValue)
    case .result(let result): set("result", result?.rawValue)
    case .setting(let setting): set("setting", setting?.rawValue)
    case .acquisitionSource(let source): set("acquisition_source", source?.rawValue)
    case .isPlus(let isPlus): set("is_plus", isPlus)
    case .hasBlockingSelection(let hasSelection): set("has_blocking_selection", hasSelection)
    case .interventionCount(let count): set("intervention_count", count)
    case .shakeCount(let count): set("shake_count", count)
    case .trialWarningDay(let day): set("day", day)
    case .trialEndCohort(let cohort):
      set("cohort", cohort?.rawValue)
      set("paywall_variant", cohort?.rawValue)
    case .trialTermsCohort(let cohort): set("trial_terms_cohort", cohort?.rawValue)
    case .paywallSurface(let surface): set("surface", surface?.rawValue)
    case .blockerSetupSurface(let surface): set("surface", surface?.rawValue)
    case .authorizationState(let state): set("authorization_state", state?.rawValue)
    case .retryCount(let count): set("retry_count", count)
    case .smartReminderOutcome(let outcome): set("outcome", outcome?.rawValue)
    case .titleCustomized(let customized): set("title_customized", customized)
    case .bodyCustomized(let customized): set("body_customized", customized)
    case .retryTitleCustomized(let customized): set("retry_title_customized", customized)
    case .retryBodyCustomized(let customized): set("retry_body_customized", customized)
    case .reminderPreset(let preset): set("reminder_preset", preset?.rawValue)
    case .reminderPresetEdited(let edited): set("reminder_preset_edited", edited)
    case .restoreOutcome(let outcome):
      set("result", outcome?.analyticsResult.rawValue)
      switch outcome {
      case .restored, nil:
        break
      case .noActivePurchase:
        set("reason", "no_active_purchase")
      case .failed(let failure):
        set("error_category", failure.category.rawValue)
      }
    case .plusSetupStep(let step): set("step", step?.rawValue)
    case .plusSetupAction(let action): set("action", action?.rawValue)
    case .completedCount(let count): set("completed_count", count)
    case .todayAnswer(let answer):
      set("answer", answer.map { $0 == .taken ? "taken" : "not_yet" })
    case .onboardingAnswer(let answer):
      set("step", answer?.step.rawValue)
      set("answer", answer?.value)
    case .reminderPassed(let passed): set("reminder_passed", passed)
    case .streakChange(let change):
      set("from", change?.from)
      set("to", change?.to)
      set("reason", change?.reason.rawValue)
    case .reviewMoment(let moment): set("moment", moment?.rawValue)
    case .extendSource(let trigger): set("extend_source", trigger?.rawValue)
    case .extendOffering(let offering): set("offering_id", offering)
    case .winback(let winback):
      switch winback {
      case .push(let slot, let variant):
        set("slot", slot.rawValue)
        set("variant", variant?.rawValue)
      case .attributed(let open):
        set("winback_slot", open.slot.rawValue)
        set("winback_variant", open.variant.rawValue)
      case nil:
        break
      }
    case .garden(let garden):
      if let garden { properties.merge(garden.properties) { $1 } }
    case .gardenPerson:
      break
    }
  }
}

private extension AnalyticsEvent {
  /// Split onboarding funnel events carry an explicit common envelope so raw
  /// exports remain joinable even outside PostHog's SDK-generated `$` fields.
  var carriesSplitOnboardingContext: Bool {
    switch self {
    case .coreOnboardingCompleted,
         .onboardingCompleted,
         .trialOfferViewed,
         .trialActivated,
         .trialGranted,
         .blockerSetupStarted,
         .blockerSetupCompleted,
         .blockerSetupSkipped,
         .reminderOnlyCompletion,
         .protectionPlanActivated:
      return true
    default:
      return false
    }
  }
}

extension RestoreOutcome {
  /// The one event every restore surface records for this outcome (ENG-74).
  var analyticsEvent: AnalyticsEvent {
    switch self {
    case .restored: return .restoreSucceeded
    case .noActivePurchase: return .restoreCompleted
    case .failed: return .restoreFailed
    }
  }

  var analyticsResult: AnalyticsResult {
    switch self {
    case .restored, .noActivePurchase: return .completed
    case .failed: return .failed
    }
  }
}
