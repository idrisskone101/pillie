//
//  AppBlockingManager.swift
//  Pillie
//
//  Orchestrates Screen Time app blocking: authorization, shield management,
//  DeviceActivity scheduling, and FamilyActivitySelection persistence.
//

import Foundation
import FamilyControls
import ManagedSettings
import DeviceActivity
import os

@Observable
final class AppBlockingManager {
    static let shared = AppBlockingManager()
    private nonisolated static let logger = Logger(
        subsystem: "com.idrisskone.pillie",
        category: "AppBlockingManager"
    )

    private(set) var isAuthorized = false
    private(set) var authorizationStatus: AuthorizationStatus = .notDetermined
    /// Why the last authorization request failed, or nil when it succeeded.
    private(set) var refusal: ScreenTimeRefusal?

    var activitySelection = FamilyActivitySelection() {
        didSet { ScreenTimeSharedState.saveSelection(activitySelection) }
    }

    #if DEBUG
    /// QA seam (#169): FamilyControls tokens can never be selected on the
    /// simulator, so the blocker-configured cohort (Protection Off card,
    /// loss-framed Trial-End Paywall) is unreachable there without this.
    /// Set via `pillie://debug/trial-end-paywall?cohort=blocker`.
    var debugBlockerConfiguredOverride: Bool?

    /// QA seam (ENG-166): simulator FamilyControls always approves, so the
    /// refused editor is unreachable there without this.
    /// Set via `pillie://debug/screen-time-refused?reason=conflict|cancelled`.
    var debugSimulatorRefusal: ScreenTimeRefusal?

    /// QA seam: simulator FamilyControls is approved from first launch, so
    /// the editor's lead-in for a never-asked install is unreachable there
    /// without this. The next request clears it, as Apple's alert would.
    /// Set via `pillie://debug/screen-time-unasked`.
    var debugSimulatorNeverAsked = false

    /// QA seam: the simulator cannot pick FamilyControls tokens, so this stands
    /// in for a selection of that many. The onboarding picks card draws that
    /// many sample tiles. Set via `pillie://debug/plus-app-blocking-setup?selected=4`.
    var debugSelectionCountOverride: Int?
    /// Categories to go with it: `pillie://debug/...?picks=4,2` is 4 apps and 2 categories.
    var debugCategoryCountOverride = 0
    /// QA seam (F2): the simulator draws no token icons, so the tiles draw a
    /// stand-in this many points wide inside iOS's 32 pt label. `picks=4,2&icon=20`.
    var debugSampleIconSide: CGFloat?
    #endif

    var selectionState: BlockerSelectionState {
        #if DEBUG
        if let count = debugSelectionCountOverride, count > 0 {
            return BlockerSelectionState(applicationCount: count, categoryCount: debugCategoryCountOverride)
        }
        #endif
        return BlockerSelectionState(
            applicationCount: activitySelection.applicationTokens.count,
            categoryCount: activitySelection.categoryTokens.count
        )
    }

    var hasAppsSelected: Bool {
        #if DEBUG
        if let debugBlockerConfiguredOverride { return debugBlockerConfiguredOverride }
        #endif
        return selectionState.hasSelection
    }

    var selectedCount: Int {
        selectionState.selectedCount
    }

    struct RoutineState {
        let isTodayHandled: Bool
        let liveDay: Date
        let reminderHour: Int
        let reminderMinute: Int
        let method: ContraceptiveMethod
        let blockingSchedule: BlockingScheduleMirror
    }

    /// Whether blocking is effectively on: enabled, apps selected, and Screen Time
    /// access granted. Use this single source of truth across all views.
    var isEffectivelyOn: Bool {
        blockingEnabled && hasAppsSelected && authorizationStatus == .approved
    }

    /// Human-readable summary for display in settings/home.
    var statusSummary: String {
        if !blockingEnabled { return "Off" }
        if !hasAppsSelected { return "No apps" }
        let count = selectedCount
        return blockingActive ? "Active · \(count)" : "On · \(count)"
    }

    private let store = ManagedSettingsStore()
    private nonisolated(unsafe) let center = DeviceActivityCenter()
    /// DeviceActivity answers over XPC: 30 to 90 ms for a restart on an iPhone Air. Every call
    /// to `center` goes through `onMonitoringQueue`, so a reminder rebuild never holds a frame
    /// for it, and `center` is only ever touched on that one queue.
    private nonisolated let monitoring = DispatchQueue(label: "com.idrisskone.pillie.blocking-monitoring", qos: .userInitiated)
    private nonisolated static let activityName = DeviceActivityName("pillie.reminder.block")
    private nonisolated static let accessExpiryWakeName = DeviceActivityName(PlusAccessMirror.expiryWakeActivityName)
    private nonisolated static let legacySnoozeResumeActivityName = DeviceActivityName("pillie.blocking.snooze.resume")

    /// Locally tracked so @Observable fires UI updates.
    /// Kept in sync with ScreenTimeSharedState (App Group defaults).
    private(set) var blockingActive = false
    var blockingEnabled: Bool = true {
        didSet {
            ScreenTimeSharedState.isBlockingEnabled = blockingEnabled
            if !blockingEnabled {
                removeBlocking()
            }
        }
    }

    private init() {
        activitySelection = ScreenTimeSharedState.loadSelection()
        blockingActive = ScreenTimeSharedState.isBlockingRequested
        blockingEnabled = ScreenTimeSharedState.isBlockingEnabled
        updateAuthorizationStatus()
        scrubLegacyBlockingSnoozeState()
    }

    // MARK: - Authorization

    enum AuthorizationStatus {
        case notDetermined, approved, denied
    }

    func requestAuthorization() async {
        #if targetEnvironment(simulator)
        #if DEBUG
        debugSimulatorNeverAsked = false
        #endif
        updateAuthorizationStatus()
        return
        #else
        do {
            try await AuthorizationCenter.shared.requestAuthorization(for: .individual)
            refusal = nil
        } catch {
            refusal = ScreenTimeRefusal(error)
            Self.logger.error("Screen Time auth error: \(error.localizedDescription)")
            // `warning`, not `error`: this catch also fires when the user declines
            // the system dialog, which is a choice rather than a malfunction.
            ProductAnalyticsTelemetry.live.trackError(
                .screenTime, error: error,
                context: ["operation": "authorization"], severity: .warning
            )
        }
        updateAuthorizationStatus()
        #endif
    }

    /// Editor path: refresh, request if needed, return the live status.
    /// Onboarding calls `requestAuthorization()` itself from a full-screen step.
    /// The editor's Screen Time events (#163) fire here, tagged with the
    /// surface that opened `BlockedAppsEditor`.
    @MainActor
    func ensureAuthorized(from surface: AnalyticsBlockerSetupSurface) async -> Bool {
        updateAuthorizationStatus()
        if isAuthorized { return true }
        ProductAnalyticsTelemetry.live.editorScreenTimePermissionRequested(surface: surface)
        await requestAuthorization()
        updateAuthorizationStatus()
        ProductAnalyticsTelemetry.live.editorScreenTimePermissionCompleted(
            isAuthorized: isAuthorized,
            surface: surface
        )
        return isAuthorized
    }

    func updateAuthorizationStatus() {
        #if targetEnvironment(simulator)
        #if DEBUG
        if debugSimulatorNeverAsked {
            refusal = nil
            isAuthorized = false
            authorizationStatus = .notDetermined
            return
        }
        refusal = debugSimulatorRefusal
        #endif
        isAuthorized = refusal == nil
        authorizationStatus = isAuthorized ? .approved : .denied
        #else
        switch AuthorizationCenter.shared.authorizationStatus {
        case .approved, .approvedWithDataAccess:
            isAuthorized = true
            authorizationStatus = .approved
        case .denied:
            isAuthorized = false
            authorizationStatus = .denied
        case .notDetermined:
            isAuthorized = false
            authorizationStatus = .notDetermined
        @unknown default:
            isAuthorized = false
            authorizationStatus = .notDetermined
        }
        #endif
    }

    // MARK: - Shield Management

    /// Only `reconcileBlockingState` shields, so every caller passes its reminder
    /// and blocking-switch checks.
    private func applyBlocking(reason: String) {
        scrubLegacyBlockingSnoozeState()
        guard SubscriptionManager.shared.hasPlusAccess else { return }
        guard hasAppsSelected else { return }

        #if !targetEnvironment(simulator)
        store.shield.applications = ShieldApplicationLimit.shieldable(activitySelection.applicationTokens)
        store.shield.applicationCategories = activitySelection.categoryTokens.isEmpty
            ? nil
            : .specific(activitySelection.categoryTokens)
        store.shield.webDomains = activitySelection.webDomainTokens.isEmpty
            ? nil
            : activitySelection.webDomainTokens
        #endif

        ScreenTimeSharedState.isBlockingRequested = true
        ScreenTimeSharedState.blockingReason = reason
        blockingActive = true
    }

    func removeBlocking() {
        #if !targetEnvironment(simulator)
        store.shield.applications = nil
        store.shield.applicationCategories = nil
        store.shield.webDomains = nil
        #endif

        ScreenTimeSharedState.isBlockingRequested = false
        ScreenTimeSharedState.blockingReason = ""
        blockingActive = false
    }

    /// Reconciles blocking state: applies shields after reminder time only when
    /// today's action is still pending, and removes them when today is handled
    /// (completed, passive, or a break day).
    func reconcileBlockingState(
        isTodayHandled: Bool,
        liveDay: Date,
        reminderHour: Int,
        reminderMinute: Int,
        method: ContraceptiveMethod
    ) {
        scrubLegacyBlockingSnoozeState()
        guard SubscriptionManager.shared.hasPlusAccess else {
            if blockingActive { removeBlocking() }
            return
        }
        guard hasAppsSelected, blockingEnabled else {
            if !blockingEnabled { removeBlocking() }
            return
        }

        if isTodayHandled {
            removeBlocking()
            return
        }

        let now = PillieClock.now
        let calendar = Calendar.current
        guard let liveReminder = calendar.date(
            bySettingHour: reminderHour,
            minute: reminderMinute,
            second: 0,
            of: liveDay
        ), now >= liveReminder else {
            return
        }

        applyBlocking(reason: method.blockingReasonText)
    }

    func saveSelectionAndReconcile(routine: RoutineState) {
        saveSelection()
        ScreenTimeSharedState.setBlockingScheduleMirror(routine.blockingSchedule)
        scheduleDeviceActivityBlock(hour: routine.reminderHour, minute: routine.reminderMinute)
        reconcileBlockingState(
            isTodayHandled: routine.isTodayHandled,
            liveDay: routine.liveDay,
            reminderHour: routine.reminderHour,
            reminderMinute: routine.reminderMinute,
            method: routine.method
        )
    }

    func reconcileEnabledBlocking(routine: RoutineState) {
        ScreenTimeSharedState.setBlockingScheduleMirror(routine.blockingSchedule)
        reconcileBlockingState(
            isTodayHandled: routine.isTodayHandled,
            liveDay: routine.liveDay,
            reminderHour: routine.reminderHour,
            reminderMinute: routine.reminderMinute,
            method: routine.method
        )
        scheduleDeviceActivityBlock(hour: routine.reminderHour, minute: routine.reminderMinute)
    }

    // MARK: - DeviceActivity Scheduling

    func scheduleDeviceActivityBlock(hour: Int, minute: Int) {
        guard hasAppsSelected else {
            Self.logger.info("scheduleDeviceActivityBlock: no apps selected, stopping monitoring")
            stopMonitoring()
            return
        }

        #if targetEnvironment(simulator)
        Self.logger.debug("scheduleDeviceActivityBlock: skipped on simulator (hour: \(hour), minute: \(minute))")
        return
        #else
        let bounds = DoseWindow.deviceActivityBounds(hour: hour, minute: minute)
        Self.logger.info(
            "scheduleDeviceActivityBlock: scheduling \(hour):\(minute) → \(bounds.end.hour ?? 0):\(bounds.end.minute ?? 0)"
        )

        let schedule = DeviceActivitySchedule(
            intervalStart: bounds.start,
            intervalEnd: bounds.end,
            repeats: true
        )
        onMonitoringQueue { center in
            center.stopMonitoring([Self.activityName])
            do {
                try center.startMonitoring(Self.activityName, during: schedule)
                Self.logger.info("scheduleDeviceActivityBlock: monitoring started successfully")
            } catch {
                Self.logger.error("scheduleDeviceActivityBlock: failed — \(error.localizedDescription)")
                Self.reportMonitoringFailure(error, operation: "monitoring")
            }
        }
        scheduleAccessExpiryWake(
            validUntil: ScreenTimeSharedState.plusAccessValidUntilEpochSeconds
                .map(Date.init(timeIntervalSince1970:)) ?? .distantPast
        )
        #endif
    }

    func stopMonitoring() {
        #if !targetEnvironment(simulator)
        onMonitoringQueue { center in
            center.stopMonitoring([Self.activityName, Self.accessExpiryWakeName])
        }
        #endif
    }

    /// Runs one DeviceActivity change off the main thread, in the order it was asked. The
    /// process holds background time until the queue is empty, so a restart is never left
    /// stopped halfway when the change comes from a background refresh or just before the
    /// app is suspended.
    private nonisolated func onMonitoringQueue(_ change: @escaping @Sendable (DeviceActivityCenter) -> Void) {
        monitoring.async { change(self.center) }
        ProcessInfo.processInfo.performExpiringActivity(withReason: "pillie.blocking-monitoring") { [monitoring] expired in
            guard !expired else { return }
            monitoring.sync {}
        }
    }

    /// Telemetry belongs to the main thread; the monitoring queue only hands the error over.
    private nonisolated static func reportMonitoringFailure(_ error: Error, operation: String) {
        Task { @MainActor in
            ProductAnalyticsTelemetry.live.trackError(.screenTime, error: error, context: ["operation": operation])
        }
    }

    /// Wakes the monitor when Plus Access ends, so shields drop then even with
    /// Pillie closed: the daily interval only checks access when it starts at
    /// the reminder. Replaced on every access refresh and blocking reschedule,
    /// so a purchase or a moved expiry never leaves a stale wake. Without
    /// selected apps there is no shield to drop and no Screen Time
    /// authorization to schedule with.
    func scheduleAccessExpiryWake(validUntil: Date, now: Date = Date()) {
        #if !targetEnvironment(simulator)
        let interval = hasAppsSelected
            ? PlusAccessMirror.expiryWakeInterval(validUntil: validUntil, now: now, calendar: .current)
            : nil
        onMonitoringQueue { center in
            center.stopMonitoring([Self.accessExpiryWakeName])
            guard let interval else { return }
            do {
                try center.startMonitoring(
                    Self.accessExpiryWakeName,
                    during: DeviceActivitySchedule(
                        intervalStart: interval.start,
                        intervalEnd: interval.end,
                        repeats: false
                    )
                )
            } catch {
                Self.logger.error("scheduleAccessExpiryWake: failed — \(error.localizedDescription)")
                Self.reportMonitoringFailure(error, operation: "expiry_wake")
            }
        }
        #endif
    }

    // MARK: - Selection Persistence

    func saveSelection() {
        ScreenTimeSharedState.saveSelection(activitySelection)
    }

    func loadSelection() {
        activitySelection = ScreenTimeSharedState.loadSelection()
    }

    private func scrubLegacyBlockingSnoozeState() {
        #if !targetEnvironment(simulator)
        onMonitoringQueue { center in
            center.stopMonitoring([Self.legacySnoozeResumeActivityName])
        }
        #endif
        guard let defaults = AppGroupConstants.sharedDefaults else { return }
        for key in [
            "pillie_blocking_snooze_until",
            "pillie_blocking_snooze_ledger",
            "pillie_blocking_snooze_interval_minutes",
            "pillie_blocking_due_day_epoch",
        ] {
            defaults.removeObject(forKey: key)
        }
        defaults.synchronize()
    }
}

/// Why iOS refused Screen Time access. Only one app on an iPhone can hold
/// FamilyControls authorization, and that refusal needs its own sentence.
enum ScreenTimeRefusal: String, Equatable {
    case heldByAnotherApp = "conflict"
    case notAllowed = "cancelled"

    init(_ error: Error) {
        if case .authorizationConflict = error as? FamilyControlsError {
            self = .heldByAnotherApp
        } else {
            self = .notAllowed
        }
    }

    func detail(locale: Locale) -> String {
        switch self {
        case .heldByAnotherApp:
            PillieLocalization.string("error.screen_time.conflict_body", locale: locale)
        case .notAllowed:
            PillieLocalization.string("error.screen_time.body", locale: locale)
        }
    }
}
