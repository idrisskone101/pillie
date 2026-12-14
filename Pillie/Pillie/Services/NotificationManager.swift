//
//  NotificationManager.swift
//  Pillie
//

import Foundation
import UserNotifications
import os
import os.signpost

final class NotificationManager {
    static let shared = NotificationManager()

    private let center: any NotificationCenterScheduling
    private let legacyReminderID = "pillie_daily_reminder"
    private let legacyReminderPrefix = "pillie_due_reminder_"
    private let reminderPrefix = "pillie_reminder_"
    private let refillReminderPrefix = "pillie_refill_reminder_"
    private let cycleTransitionPrefix = "pillie_cycle_notice_"
    private let trialWarningPrefix = "pillie_trial_warning_"
    private let winbackPrefix = "pillie_winback_"
    private let earlyGiftPrefix = "pillie_early_gift_"
    /// Outside every managed prefix, so the reconcile never removes or counts it.
    private let reminderSoundTestID = "pillie_sound_test"
    private let categoryID = "PILL_REMINDER"
    /// The same reminder with Snooze, a Plus perk (ADR 0004).
    private let plusCategoryID = "PILL_REMINDER_PLUS"
    private let markTakenActionID = "MARK_TAKEN_ACTION"
    private let snoozeActionID = "SNOOZE_ACTION"
    private let minimumSupportedEpoch: TimeInterval = -2_208_988_800 // 1900-01-01
    private let maximumSupportedEpoch: TimeInterval = 7_258_118_400 // 2200-01-01
    private let schedulePlanner = ReminderSchedulePlanner()
    private static let perfLog = OSLog(subsystem: Bundle.main.bundleIdentifier ?? "com.idrisskone.pillie", category: "NotificationPerf")

    private let rescheduleDebounceDelay: TimeInterval = 0.25
    private let isRunningTests: Bool
    private let blocking: any ReminderAppBlocking
    private let telemetry: any ReminderSchedulingTelemetry
    private let hasPlusAccess: () -> Bool

    private var pendingRescheduleWorkItem: DispatchWorkItem?

    enum PayloadKey {
        static let dueDayEpoch = "dueDayEpoch"
        static let dueDayTimeZone = "dueDayTimeZone"
        static let actionTypeRaw = "actionTypeRaw"
        static let requestKind = SmartReminderDelivery.requestKindKey
        // Shared with the delivery decision so the payload and the
        // `trial_expiry_warning_sent` reader can never drift apart (#168).
        static let trialWarningDay = TrialExpiryWarningDelivery.dayKey
        /// The sound file a due reminder plays. `UNNotificationSound` does not
        /// expose its name, so the reword path reads it from here.
        static let soundName = "soundName"
    }

    struct ManagedReminderDiff {
        let stalePendingIDs: [String]
        let missingRequestIDs: [String]
        let staleDeliveredIDs: [String]
    }

    init(
        center: any NotificationCenterScheduling = UNUserNotificationCenter.current(),
        isRunningTests: Bool = ProcessRuntime.isRunningTests,
        blocking: any ReminderAppBlocking = LiveReminderAppBlocking(),
        telemetry: any ReminderSchedulingTelemetry = LiveReminderSchedulingTelemetry(),
        hasPlusAccess: @escaping () -> Bool = { SubscriptionManager.shared.hasPlusAccess }
    ) {
        self.center = center
        self.isRunningTests = isRunningTests
        self.blocking = blocking
        self.telemetry = telemetry
        self.hasPlusAccess = hasPlusAccess
        registerCategories()
    }

    // MARK: - Authorization

    /// `completion` delivers the system prompt's coarse outcome on the main
    /// queue so the caller can report `notification_permission_completed`
    /// (#175). Never invoked under XCTest (the whole request is skipped).
    func requestAuthorization(completion: ((Bool) -> Void)? = nil) {
        guard !isRunningTests else { return }
        center.requestAuthorization(options: [.alert, .sound, .badge]) { granted, error in
            if let error {
                os_log(.error, "Pillie notification auth error: %{public}@", error.localizedDescription)
                ProductAnalyticsTelemetry.live.trackError(
                    .notifications, error: error, context: ["operation": "authorization"]
                )
            }
            // Settle the answer before Home's first frame, which would
            // otherwise promise a first reminder until its own refresh lands.
            Task { await NotificationPermission.shared.refresh() }
            if let completion {
                DispatchQueue.main.async { completion(granted) }
            }
        }
    }

    // MARK: - Scheduling

    func requestReschedule(from store: PillStore, reason: String) {
        guard !isRunningTests else { return }
        if reason == "full-reset" {
            // PillStore.resetAndStartFresh asks with this reason. Today's reminder was the old
            // routine's, so it must not stand in for the new routine's start-day catch-up.
            var ledger = ServedBaseReminderLedger.load()
            ledger.clearServedRecord(dueDayEpoch: Int(Calendar.current.startOfDay(for: store.today).timeIntervalSince1970))
            ledger.save()
        }
        DispatchQueue.main.async { [weak self, weak store] in
            guard let self, let store else { return }

            self.pendingRescheduleWorkItem?.cancel()

            let workItem = DispatchWorkItem { [weak self, weak store] in
                guard let self, let store else { return }
                self.rescheduleFromStore(store, snoozeOverride: nil, reason: reason)
            }

            self.pendingRescheduleWorkItem = workItem
            DispatchQueue.main.asyncAfter(deadline: .now() + self.rescheduleDebounceDelay, execute: workItem)
        }
    }

    /// The sound picker's "Send me a test": one notification `delay` seconds
    /// out. It carries no category and no payload, so a tap only opens the app.
    func sendReminderSoundTest(title: String, body: String, soundName: String?, delay: TimeInterval) {
        guard !isRunningTests else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = ReminderSoundFile.notificationSound(named: soundName)
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        let request = UNNotificationRequest(identifier: reminderSoundTestID, content: content, trigger: trigger)
        let errorReporter = NotificationScheduleBatchErrorReporter(report: telemetry.schedulingFailed)
        center.removePendingNotificationRequests(withIdentifiers: [reminderSoundTestID])
        center.add(request) { error in
            if let error {
                errorReporter.reportOnce(error)
            }
        }
    }

    func rescheduleFromStore(_ store: PillStore) {
        guard !isRunningTests else { return }
        pendingRescheduleWorkItem?.cancel()
        pendingRescheduleWorkItem = nil
        rescheduleFromStore(store, snoozeOverride: nil, reason: "immediate")
    }

    private func rescheduleFromStore(_ store: PillStore, snoozeOverride: ReminderSchedulePlanner.SnoozeOverride?, reason: String) {
        let signpostID = OSSignpostID(log: Self.perfLog)
        os_signpost(.begin, log: Self.perfLog, name: "reminderRebuild", signpostID: signpostID)
        defer { os_signpost(.end, log: Self.perfLog, name: "reminderRebuild", signpostID: signpostID) }

        os_signpost(.event, log: Self.perfLog, name: "reminderRebuildReason", "%{public}s", reason)

        // Ensure the extension has the latest taken state before scheduling
        store.syncTodayTakenToAppGroup()

        // Re-register so the action titles follow the app language.
        registerCategories()

        let now = Date()
        let calendar = Calendar.current

        center.getPendingNotificationRequests { [weak self] pending in
            guard let self else { return }
            self.center.getDeliveredNotifications { delivered in
                Self.onMain { [weak self] in
                    guard let self else { return }

                    let ledger = ServedBaseReminderLedger.load()
                    let managedPending = pending.filter { self.isManagedReminderID($0.identifier) }
                    let managedDelivered = delivered.filter { self.isManagedReminderID($0.request.identifier) }
                    let servedMap = ledger.servedBaseFireDates(
                        pendingManagedRequests: managedPending,
                        deliveredManagedNotifications: managedDelivered,
                        now: now,
                        calendar: calendar
                    )

                    let requests = self.buildReminderRequests(
                        store: store,
                        now: now,
                        snoozeOverride: snoozeOverride ?? Self.pendingSnooze(in: managedPending, now: now),
                        locale: PillieLocalization.appLocale,
                        servedBaseFireDateByDueDayEpoch: servedMap
                    )
                    self.applyManagedReminderRequests(requests, store: store)
                }
            }
        }

        // Sync DeviceActivity schedule with reminder time
        blocking.scheduleDeviceActivityBlock(hour: store.reminderHour, minute: store.reminderMinute)
    }

    func cancelAllMethodReminders() {
        clearAllManagedPendingAndDelivered()
    }

    // MARK: - Category Registration

    /// Registers the reminder categories, with and without Snooze. Snooze is a Smart
    /// Reminders perk (ADR 0004), and iOS reads a reminder's actions when it shows it,
    /// so each reminder names the category for Plus Access at its own fire time.
    private func registerCategories() {
        center.setNotificationCategories([
            UNNotificationCategory(
                identifier: categoryID,
                actions: reminderCategoryActions(includeSnooze: false),
                intentIdentifiers: []
            ),
            UNNotificationCategory(
                identifier: plusCategoryID,
                actions: reminderCategoryActions(includeSnooze: true),
                intentIdentifiers: []
            ),
        ])
    }

    private func reminderCategoryActions(
        includeSnooze: Bool,
        locale: Locale = PillieLocalization.appLocale
    ) -> [UNNotificationAction] {
        var actions = [
            UNNotificationAction(
                identifier: markTakenActionID,
                title: PillieLocalization.string(
                    "notification.action.complete",
                    locale: locale
                ),
                options: []
            )
        ]
        if includeSnooze {
            actions.append(
                UNNotificationAction(
                    identifier: snoozeActionID,
                    title: PillieLocalization.string(
                        "notification.action.snooze",
                        locale: locale
                    ),
                    options: []
                )
            )
        }
        return actions
    }

    // MARK: - Action Handling

    func handleMarkTakenAction(store: PillStore, response: UNNotificationResponse) {
        let dueDate = dueDateFromPayload(userInfo: response.notification.request.content.userInfo)
            ?? store.today
        completeReminder(store: store, dueDate: dueDate)
    }

    /// The reminder's Complete action once its payload is read. DEBUG's
    /// `pillie://debug/notification-complete` calls it too, since the simulator can't tap the action.
    /// It logs what Home's button would: the live day's dose, or a missed patch or
    /// ring task still open for catch-up. A reminder whose window has closed logs nothing.
    func completeReminder(store: PillStore, dueDate: Date) {
        let calendar = Calendar.current
        let dueDay = calendar.startOfDay(for: dueDate)
        let dueEpoch = Int(dueDay.timeIntervalSince1970)
        let wasTaken = store.statusForDate(dueDay) == .taken

        let logged: Bool
        if calendar.isDate(dueDay, inSameDayAs: store.today) {
            store.markActionAsTaken(on: dueDay)
            logged = !wasTaken && store.statusForDate(dueDay) == .taken
        } else if let catchUp = store.openCatchUp, calendar.isDate(catchUp.date, inSameDayAs: dueDay) {
            store.logCatchUp()
            logged = true
        } else {
            logged = false
        }
        if logged {
            ProductAnalyticsTelemetry.live.todayActionCompleted(source: .notification)
            StreakChangeReport.record(store, reason: .logged)
        }
        if store.statusForDate(dueDay) == .taken {
            var ledger = ServedBaseReminderLedger.load()
            ledger.clearServedRecord(dueDayEpoch: dueEpoch)
            ledger.save()
        }
        clearReminders(forDueDayEpoch: dueEpoch)
        rescheduleFromStore(store)
    }

    func handleSnoozeAction(store: PillStore, response: UNNotificationResponse) {
        guard let dueDate = dueDateFromPayload(userInfo: response.notification.request.content.userInfo) else {
            rescheduleFromStore(store)
            return
        }

        let calendar = Calendar.current
        let dueDay = calendar.startOfDay(for: dueDate)
        let dueEpoch = Int(dueDay.timeIntervalSince1970)

        // If it was already confirmed, just rebuild future reminders.
        if store.statusForDate(dueDay) == .taken {
            rescheduleFromStore(store)
            return
        }

        let snoozeStart = Date().addingTimeInterval(TimeInterval(store.autoReminderIntervalMinutes * 60))
        rescheduleAfterSnooze(store: store, dueDayEpoch: dueEpoch, firstFireDate: snoozeStart)
    }

    func rescheduleAfterSnooze(store: PillStore, dueDayEpoch: Int, firstFireDate: Date) {
        guard !isRunningTests else { return }
        pendingRescheduleWorkItem?.cancel()
        pendingRescheduleWorkItem = nil
        clearReminders(forDueDayEpoch: dueDayEpoch)
        rescheduleFromStore(
            store,
            snoozeOverride: ReminderSchedulePlanner.SnoozeOverride(
                dueDayEpoch: dueDayEpoch,
                firstFireDate: firstFireDate
            ),
            reason: "snooze"
        )
    }

    /// Returns the action identifier for "Mark as Taken"
    var markTakenAction: String { markTakenActionID }

    /// Returns the action identifier for "Snooze"
    var snoozeAction: String { snoozeActionID }

    // MARK: - Request Construction

    private func buildReminderRequests(
        store: PillStore,
        now: Date,
        snoozeOverride: ReminderSchedulePlanner.SnoozeOverride?,
        locale: Locale,
        servedBaseFireDateByDueDayEpoch: [Int: Date]
    ) -> [UNNotificationRequest] {
        let calendar = Calendar.current
        let candidateDueActions = DoseScheduleEngine.nextDueActions(
            from: store.today,
            limit: ReminderSchedulePlanner.dueScanLimit,
            pack: store.pack
        )
        let intents = schedulePlanner.planReminders(
            ReminderSchedulePlanner.Input(
                now: now,
                scheduleDay: store.today,
                pack: store.pack,
                reminderHour: store.reminderHour,
                reminderMinute: store.reminderMinute,
                autoReminderIntervalMinutes: store.autoReminderIntervalMinutes,
                autoReminderRetryLimit: store.autoReminderRetryLimit,
                refillReminderThresholdDays: store.refillReminderThresholdDays,
                patchRestockReminderThresholdPatches: store.patchRestockReminderThresholdPatches,
                candidateDueActions: candidateDueActions,
                statusByEpochDay: store.statusesByEpochDay(for: candidateDueActions.map(\.date)),
                snoozeOverride: snoozeOverride,
                smartRemindersEnabled: hasPlusAccess(),
                cycleTransitionEnabled: store.cycleTransitionNoticeEnabled,
                supplyReminderEnabled: store.supplyReminderEnabled,
                newPackNudge: store.newPackNudge,
                trialGrantDate: SubscriptionManager.shared.trialGrantDate,
                hasEntitlement: SubscriptionManager.shared.hasEntitlement,
                trialCohort: blocking.hasAppsSelected ? .blockerConfigured : .reminderOnly,
                trialEndTerms: SubscriptionManager.shared.trialEndTerms,
                currentStreak: store.currentStreak,
                winback: winbackContext(store: store),
                servedBaseFireDateByDueDayEpoch: servedBaseFireDateByDueDayEpoch,
                calendar: calendar,
                reminderChange: store.reminderTimeChange,
                trialSchedule: SubscriptionManager.shared.plusAccessState.schedule,
                trialLivedDays: SubscriptionManager.shared.plusAccessState.trialLivedDays,
                trialLength: SubscriptionManager.shared.trialLength,
                earlyGift: SubscriptionManager.shared.activeEarlyGift
            )
        )

        // Custom Reminder Messages (Pillie+): resolve once per reschedule. The build-time
        // gate lives in `CustomReminderCopy` — a non-Plus user's stored copy is ignored and
        // defaults fire. Enforcement is eventual: already-queued notifications revert on the
        // next reschedule (ADR 0004).
        let isPlus = hasPlusAccess()
        let customTitle = store.customDueReminderTitle
        let customBody = store.customDueReminderBody
        let customRetryTitle = store.customRetryReminderTitle
        let customRetryBody = store.customRetryReminderBody
        let reminderSound = store.reminderSound

        return intents.map { intent in
            switch intent {
            case .due(let due):
                return makeRequest(
                    for: due,
                    calendar: calendar,
                    customTitle: customTitle,
                    customBody: customBody,
                    customRetryTitle: customRetryTitle,
                    customRetryBody: customRetryBody,
                    reminderSound: reminderSound,
                    isPlus: isPlus
                )
            case .supply(let supply):
                return makeRefillRequest(for: supply, calendar: calendar)
            case .cycleTransition(let notice):
                return makeCycleTransitionRequest(for: notice, calendar: calendar)
            case .trialExpiryWarning(let warning):
                return makeTrialWarningRequest(
                    for: warning,
                    calendar: calendar,
                    locale: locale
                )
            case .winback(let winback):
                return makeWinbackRequest(for: winback, calendar: calendar, locale: locale)
            case .earlyGiftNotice(let notice):
                return makeEarlyGiftRequest(for: notice, calendar: calendar, locale: locale)
            }
        }
    }

    /// Win-back inputs (ENG-173), read only for a hard-paywall user with a
    /// grant and no entitlement, so nobody else pays for the dose-history walk.
    private func winbackContext(store: PillStore) -> WinbackContext? {
        let subscription = SubscriptionManager.shared
        // Win-backs sell Plus; a gifted install is never asked to pay.
        guard subscription.trialEndTerms == .hardPaywall,
              subscription.activeEarlyGift == nil,
              !subscription.hasEntitlement,
              let grantDate = subscription.trialGrantDate
        else { return nil }
        return WinbackContext(
            daysLogged: store.doseRecord(from: grantDate, to: store.today).taken,
            lastAppOpen: WinbackStorage.lastAppOpen(),
            slot2Arm: WinbackSlot2Arm.assigned()
        )
    }

    /// Builds a win-back push (ENG-173). Informational, so no category. The id
    /// names only the slot and fire time: changed words are re-added under the
    /// same id by the reword path.
    private func makeWinbackRequest(
        for winback: WinbackIntent,
        calendar: Calendar,
        locale: Locale
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = WinbackCopy.title(for: winback, locale: locale)
        content.body = WinbackCopy.body(for: winback, locale: locale)
        content.sound = .default
        content.userInfo = WinbackPayload.userInfo(for: winback)

        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: winback.fireDate)
        if components.second == nil {
            components.second = 0
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let id = "\(winbackPrefix)slot\(winback.slot.rawValue)_\(Int(winback.fireDate.timeIntervalSince1970))"
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    /// Builds an early gift notice (ADR 0008). Informational, so no category.
    private func makeEarlyGiftRequest(
        for notice: ReminderSchedulePlanner.EarlyGiftNoticeIntent,
        calendar: Calendar,
        locale: Locale
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = EarlyGiftNoticeCopy.title(for: notice.kind, locale: locale)
        content.body = EarlyGiftNoticeCopy.body(for: notice.kind, locale: locale)
        content.sound = .default

        let components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: notice.fireDate)
        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let id = "\(earlyGiftPrefix)\(notice.kind.rawValue)_\(Int(notice.fireDate.timeIntervalSince1970))"
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    /// Builds a Reverse Trial notice (#168): a day-10/13 warning or the day-15
    /// expiry-day notice. Copy is Pillie-authored (`TrialExpiryWarningCopy`),
    /// informational, so no category/actions.
    private func makeTrialWarningRequest(
        for warning: ReminderSchedulePlanner.TrialExpiryWarningIntent,
        calendar: Calendar,
        locale: Locale
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = TrialExpiryWarningCopy.title(day: warning.day, locale: locale)
        content.body = TrialExpiryWarningCopy.body(
            day: warning.day,
            cohort: warning.cohort,
            terms: warning.terms,
            locale: locale
        )
        content.sound = .default
        content.userInfo = [
            PayloadKey.requestKind: TrialExpiryWarningDelivery.requestKindValue,
            PayloadKey.trialWarningDay: warning.day
        ]

        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: warning.fireDate)
        if components.second == nil {
            components.second = 0
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let id = trialWarningIdentifier(warning)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    /// Default copy for the Auto-Reminder Retry, used as the fallback when a custom retry
    /// field is blank or the user is not Plus.
    static var defaultRetryTitle: String {
        PillieLocalization.string("notification.followup.title")
    }
    static var defaultRetryBody: String {
        PillieLocalization.string("notification.followup.body")
    }

    private func makeRequest(
        for due: ReminderSchedulePlanner.DueReminderIntent,
        calendar: Calendar,
        customTitle: String,
        customBody: String,
        customRetryTitle: String,
        customRetryBody: String,
        reminderSound: ReminderSoundSettings,
        isPlus: Bool
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        if due.kind == .newPack, due.action.method == .pill {
            content.title = PillieLocalization.string("notification.reminder.pill.new_pack.title")
            content.body = PillieLocalization.string("notification.reminder.pill.new_pack.body")
        } else if due.kind == .retry {
            // The Auto-Reminder Retry carries the user's custom follow-up copy when Plus;
            // each field falls back independently to the default retry copy when blank, so
            // an empty notification can never fire (same gate as the base reminder).
            content.title = CustomReminderCopy.effective(
                custom: customRetryTitle,
                default: Self.defaultRetryTitle,
                cap: CustomReminderCopy.titleCap,
                isPlus: isPlus
            )
            content.body = CustomReminderCopy.effective(
                custom: customRetryBody,
                default: Self.defaultRetryBody,
                cap: CustomReminderCopy.bodyCap,
                isPlus: isPlus
            )
        } else {
            // The base (and snooze re-fire) Due Action Reminder carries the user's custom
            // copy when Plus; any blank field falls back independently to the default
            // method-aware copy, so an empty notification can never fire.
            let defaultBody = due.streakAtRisk.map {
                PillieLocalization.formatted("notification.reminder.pill.streak.body", arguments: $0)
            } ?? due.action.reminderBody
            content.title = CustomReminderCopy.effective(
                custom: customTitle,
                default: due.action.reminderTitle,
                cap: CustomReminderCopy.titleCap,
                isPlus: isPlus
            )
            content.body = CustomReminderCopy.effective(
                custom: customBody,
                default: defaultBody,
                cap: CustomReminderCopy.bodyCap,
                isPlus: isPlus
            )
        }
        // The chosen sound is a Plus perk, gated like the custom copy above.
        let soundName = isPlus
            ? ReminderSoundFile.name(
                for: reminderSound.choice(for: ReminderSoundSlot(due.kind), dueDayEpoch: due.dueDayEpoch)
            )
            : nil
        content.sound = ReminderSoundFile.notificationSound(named: soundName)
        // The new-pack nudge carries no Complete action: the pack is started on Home.
        if due.kind != .newPack {
            content.categoryIdentifier = due.offersSnooze ? plusCategoryID : categoryID
        }
        var userInfo: [AnyHashable: Any] = [
            PayloadKey.dueDayEpoch: due.dueDayEpoch,
            PayloadKey.dueDayTimeZone: calendar.timeZone.identifier,
            PayloadKey.actionTypeRaw: due.action.type.rawValue,
            PayloadKey.requestKind: due.kind.rawValue
        ]
        if let soundName {
            userInfo[PayloadKey.soundName] = soundName
        }
        content.userInfo = userInfo

        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: due.fireDate)
        if components.second == nil {
            components.second = 0
        }
        if due.kind != .base {
            // A follow-up fires a set time after its reminder. A fixed offset keeps that instant
            // in the hour a fall-back repeats, where wall-clock components match the first pass.
            components.timeZone = TimeZone(secondsFromGMT: calendar.timeZone.secondsFromGMT(for: due.fireDate))
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let id = reminderIdentifier(
            dueDayEpoch: due.dueDayEpoch,
            kind: due.kind,
            streakAtRisk: due.streakAtRisk,
            offersSnooze: due.offersSnooze,
            fireDate: due.fireDate
        )
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    private func makeRefillRequest(
        for supply: ReminderSchedulePlanner.SupplyReminderIntent,
        calendar: Calendar
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        switch supply.method {
        case .pill:
            content.title = PillieLocalization.string("notification.refill.title")
            content.body = PillieLocalization.string("notification.refill.body")
        case .patch:
            content.title = PillieLocalization.string("notification.refill.patch.title")
            content.body = PillieLocalization.string("notification.refill.patch.body")
        case .ring:
            content.title = PillieLocalization.string("notification.refill.ring.title")
            content.body = PillieLocalization.string("notification.refill.ring.body")
        }
        content.sound = .default

        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: supply.fireDate)
        if components.second == nil {
            components.second = 0
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let id = refillReminderIdentifier(dueDayEpoch: supply.dueDayEpoch, fireDate: supply.fireDate)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    /// Builds the free Cycle Transition Notice (#123). Copy is Pillie-authored and
    /// method-aware (`CycleTransitionCopy`) — never the user's custom reminder copy, since
    /// this is not part of the Custom Reminder Message perk. The notice is informational,
    /// so it carries no category/actions (no Mark as Taken / Snooze).
    private func makeCycleTransitionRequest(
        for notice: ReminderSchedulePlanner.CycleTransitionIntent,
        calendar: Calendar
    ) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.title = CycleTransitionCopy.title(for: notice.method)
        content.body = CycleTransitionCopy.body(
            for: notice.method,
            resumeDate: notice.resumeDate,
            calendar: calendar
        )
        content.sound = .default
        content.userInfo = [
            PayloadKey.dueDayEpoch: notice.transitionDayEpoch,
            PayloadKey.requestKind: "cycleTransition"
        ]

        var components = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: notice.fireDate)
        if components.second == nil {
            components.second = 0
        }

        let trigger = UNCalendarNotificationTrigger(dateMatching: components, repeats: false)
        let id = cycleTransitionIdentifier(transitionDayEpoch: notice.transitionDayEpoch, fireDate: notice.fireDate)
        return UNNotificationRequest(identifier: id, content: content, trigger: trigger)
    }

    // MARK: - Trial-end extend reminder (ENG-172)

    /// Schedules the renewal reminder the extend card promised. Skipped when
    /// notifications are not allowed: the card then showed the last day to
    /// cancel instead of a reminder.
    func scheduleTrialEndExtendReminder(
        for offer: TrialEndExtendOffer,
        calendar: Calendar = .current,
        locale: Locale = PillieLocalization.appLocale
    ) {
        guard !isRunningTests,
              let request = TrialEndExtendReminder.request(offer: offer, calendar: calendar, locale: locale)
        else { return }
        center.getAuthorizationStatus { [weak self] status in
            guard let self, status.permitsNotificationScheduling else { return }
            self.center.add(request) { [telemetry] error in
                if let error { telemetry.schedulingFailed(error) }
            }
        }
    }

    /// Drops the extend free-week reminder once it no longer matches the
    /// subscription. A future warning for an active, renewing extend trial stays.
    /// Reminder rebuilds do not call this: the id sits outside the managed
    /// prefixes, so a replan must not cancel a promise that is still true.
    func reconcileTrialEndExtendReminder(
        isActive: Bool,
        productID: String?,
        willRenew: Bool,
        isTrial: Bool,
        now: Date = Date()
    ) {
        let stillInExtendTrial = TrialEndExtendReminder.shouldKeep(
            isActive: isActive,
            productID: productID,
            willRenew: willRenew,
            isTrial: isTrial,
            fireDate: nil,
            now: now
        )
        guard stillInExtendTrial else {
            removeTrialEndExtendReminder()
            return
        }
        center.getPendingNotificationRequests { [weak self] pending in
            guard let self else { return }
            let request = pending.first { $0.identifier == TrialEndExtendReminder.identifier }
            let fireDate = request.flatMap { Self.fireDate(from: $0) }
            guard TrialEndExtendReminder.shouldKeep(
                isActive: isActive,
                productID: productID,
                willRenew: willRenew,
                isTrial: isTrial,
                fireDate: fireDate,
                now: now
            ) else {
                self.removeTrialEndExtendReminder()
                return
            }
        }
    }

    private func removeTrialEndExtendReminder() {
        let identifier = TrialEndExtendReminder.identifier
        center.removePendingNotificationRequests(withIdentifiers: [identifier])
        center.removeDeliveredNotifications(withIdentifiers: [identifier])
    }

    // MARK: - Removal

    private func clearAllManagedPendingAndDelivered() {
        center.getPendingNotificationRequests { [weak self] requests in
            guard let self else { return }
            let ids = requests
                .map(\.identifier)
                .filter(self.isManagedReminderID)
            if !ids.isEmpty {
                self.center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }

        center.getDeliveredNotifications { [weak self] notifications in
            guard let self else { return }
            let ids = notifications
                .map { $0.request.identifier }
                .filter(self.isManagedReminderID)
            if !ids.isEmpty {
                self.center.removeDeliveredNotifications(withIdentifiers: ids)
            }
        }
    }

    private func clearReminders(forDueDayEpoch dueDayEpoch: Int) {
        let token = "_due_\(dueDayEpoch)_"

        center.getPendingNotificationRequests { [weak self] requests in
            guard let self else { return }
            let ids = requests
                .map(\.identifier)
                .filter { self.isManagedReminderID($0) && $0.contains(token) }
            if !ids.isEmpty {
                self.center.removePendingNotificationRequests(withIdentifiers: ids)
            }
        }

        center.getDeliveredNotifications { [weak self] notifications in
            guard let self else { return }
            let ids = notifications
                .map { $0.request.identifier }
                .filter { self.isManagedReminderID($0) && $0.contains(token) }
            if !ids.isEmpty {
                self.center.removeDeliveredNotifications(withIdentifiers: ids)
            }
        }
    }

    private func applyManagedReminderRequests(
        _ newRequests: [UNNotificationRequest],
        store: PillStore
    ) {
        center.getAuthorizationStatus { [weak self] status in
            guard let self else { return }
            guard status.permitsNotificationScheduling else {
                if status == .denied {
                    os_log(.info, "Pillie: notifications denied by user — reminders will not fire")
                }
                return
            }
            self.applyAuthorizedManagedReminderRequests(newRequests, store: store)
        }
    }

    private func applyAuthorizedManagedReminderRequests(
        _ newRequests: [UNNotificationRequest],
        store: PillStore
    ) {
        let managedNewRequests = newRequests.filter { isManagedReminderID($0.identifier) }
        let newRequestByID = Dictionary(uniqueKeysWithValues: managedNewRequests.map { ($0.identifier, $0) })
        let newManagedIDs = Array(newRequestByID.keys)
        let errorReporter = NotificationScheduleBatchErrorReporter(report: telemetry.schedulingFailed)
        let calendar = Calendar.current

        center.getPendingNotificationRequests { [weak self] existingRequests in
            guard let self else { return }

            let existingManaged = existingRequests.filter { self.isManagedReminderID($0.identifier) }

            let diff = Self.managedReminderDiff(
                existingPendingIDs: existingManaged.map(\.identifier),
                existingDeliveredIDs: [],
                newRequestIDs: newManagedIDs
            )
            // Identifiers carry the due day and fire time, not the words or the sound, so a
            // language change, new custom copy or a new sound keeps every ID. Re-adding an ID
            // replaces its content.
            let rewordedIDs = Self.rewordedReminderIDs(
                existing: Dictionary(
                    existingManaged.map { ($0.identifier, ReminderWording($0.content)) },
                    uniquingKeysWith: { first, _ in first }
                ),
                new: newRequestByID.mapValues { ReminderWording($0.content) }
            )

            // No-op fast path: do not perform any writes when the managed set and its words are unchanged.
            guard !diff.stalePendingIDs.isEmpty || !diff.missingRequestIDs.isEmpty || !rewordedIDs.isEmpty else {
                return
            }

            if !diff.stalePendingIDs.isEmpty {
                self.center.removePendingNotificationRequests(withIdentifiers: diff.stalePendingIDs)
            }

            // The ledger is written once, when the last reminder is in. A write per reminder
            // was a main-thread save for each one, under whatever the tap was animating.
            let requestsToAdd = (diff.missingRequestIDs + rewordedIDs).compactMap { newRequestByID[$0] }
            let adds = OSAllocatedUnfairLock(initialState: PendingAdds(remaining: requestsToAdd.count))
            for request in requestsToAdd {
                self.center.add(request) { error in
                    if error == nil,
                       let winback = WinbackPayload.push(from: request.content.userInfo) {
                        DispatchQueue.main.async { WinbackStorage.reportScheduled(winback.slot) }
                    }
                    if let error {
                        errorReporter.reportOnce(error)
                    }
                    let scheduled = error == nil ? Self.firstReminder(in: request) : nil
                    if let all = adds.withLock({ $0.finishOne(scheduled) }) {
                        Self.onMain { Self.recordScheduled(all, store: store, calendar: calendar) }
                    }
                }
            }

            let scheduledRetryCount = diff.missingRequestIDs.reduce(into: 0) { count, id in
                guard let request = newRequestByID[id],
                      request.content.userInfo[PayloadKey.requestKind] as? String
                        == ReminderSchedulePlanner.DueReminderKind.retry.rawValue else { return }
                count += 1
            }
            if scheduledRetryCount > 0 {
                self.telemetry.smartReminderRetryScheduled(count: scheduledRetryCount)
            }

            self.center.getDeliveredNotifications { [weak self] notifications in
                guard let self else { return }
                let existingManagedDeliveredIDs = notifications
                    .map { $0.request.identifier }
                    .filter(self.isManagedReminderID)
                let deliveredDiff = Self.managedReminderDiff(
                    existingPendingIDs: [],
                    existingDeliveredIDs: existingManagedDeliveredIDs,
                    newRequestIDs: newManagedIDs
                )

                if !deliveredDiff.staleDeliveredIDs.isEmpty {
                    self.center.removeDeliveredNotifications(withIdentifiers: deliveredDiff.staleDeliveredIDs)
                }
            }
        }
    }

    /// The reminders one rebuild is still adding, and the first reminders that went in.
    private struct PendingAdds {
        var remaining: Int
        var scheduled: [(dueDayEpoch: Int, fireDate: Date)] = []

        /// The whole batch once the last add has answered, nil until then.
        mutating func finishOne(_ reminder: (dueDayEpoch: Int, fireDate: Date)?) -> [(dueDayEpoch: Int, fireDate: Date)]? {
            if let reminder { scheduled.append(reminder) }
            remaining -= 1
            return remaining == 0 && !scheduled.isEmpty ? scheduled : nil
        }
    }

    /// The due day and fire time of a first reminder (base or new pack), nil for any other request.
    private static func firstReminder(in request: UNNotificationRequest) -> (dueDayEpoch: Int, fireDate: Date)? {
        let firstReminderKinds: [ReminderSchedulePlanner.DueReminderKind] = [.base, .newPack]
        guard firstReminderKinds.map(\.rawValue).contains(
            request.content.userInfo[PayloadKey.requestKind] as? String ?? ""
        ),
            let dueEpoch = request.content.userInfo[PayloadKey.dueDayEpoch] as? Int,
            let fireDate = Self.fireDate(from: request) else { return nil }
        return (dueEpoch, fireDate)
    }

    private static func recordScheduled(
        _ scheduled: [(dueDayEpoch: Int, fireDate: Date)],
        store: PillStore,
        calendar: Calendar
    ) {
        var ledger = ServedBaseReminderLedger.load()
        for reminder in scheduled {
            ledger.recordScheduled(dueDayEpoch: reminder.dueDayEpoch, fireDate: reminder.fireDate)
        }
        let candidateDates = DoseScheduleEngine.nextDueActions(
            from: Date(),
            limit: ReminderSchedulePlanner.dueScanLimit,
            pack: store.pack
        ).map(\.date)
        let takenEpochs = Set(
            store.statusesByEpochDay(for: candidateDates).compactMap { epoch, status in
                status == .taken ? epoch : nil
            }
        )
        ledger.prune(
            takenDueDayEpochs: takenEpochs,
            todayStart: calendar.startOfDay(for: store.today),
            calendar: calendar
        )
        ledger.save()
    }

    /// UNUserNotificationCenter answers on a background queue, and PillStore, its models,
    /// and the served-reminder ledger belong to the main thread.
    private static func onMain(_ work: @escaping () -> Void) {
        if Thread.isMainThread {
            work()
        } else {
            DispatchQueue.main.async(execute: work)
        }
    }

    private final class NotificationScheduleBatchErrorReporter: @unchecked Sendable {
        private let lock = NSLock()
        private var didReport = false
        private let report: (_ error: any Error) -> Void

        init(report: @escaping (_ error: any Error) -> Void) {
            self.report = report
        }

        func reportOnce(_ error: any Error) {
            lock.lock()
            guard !didReport else {
                lock.unlock()
                return
            }
            didReport = true
            lock.unlock()
            report(error)
        }
    }

    struct ReminderWording: Equatable {
        let title: String
        let body: String
        /// The sound file, or nil for the iPhone's own sound.
        let sound: String?

        init(title: String, body: String, sound: String? = nil) {
            self.title = title
            self.body = body
            self.sound = sound
        }

        init(_ content: UNNotificationContent) {
            self.init(
                title: content.title,
                body: content.body,
                sound: content.userInfo[PayloadKey.soundName] as? String
            )
        }
    }

    /// Pending reminders that keep their identifier but now need different words or a different sound.
    static func rewordedReminderIDs(
        existing: [String: ReminderWording],
        new: [String: ReminderWording]
    ) -> [String] {
        new.compactMap { id, wording in
            guard let old = existing[id], old != wording else { return nil }
            return id
        }
        .sorted()
    }

    static func managedReminderDiff(
        existingPendingIDs: [String],
        existingDeliveredIDs: [String],
        newRequestIDs: [String]
    ) -> ManagedReminderDiff {
        let pendingSet = Set(existingPendingIDs)
        let deliveredSet = Set(existingDeliveredIDs)
        let newSet = Set(newRequestIDs)

        let stalePendingIDs = Array(pendingSet.subtracting(newSet)).sorted()
        let missingRequestIDs = Array(newSet.subtracting(pendingSet)).sorted()
        let staleDeliveredIDs = Array(deliveredSet.subtracting(newSet)).sorted()

        return ManagedReminderDiff(
            stalePendingIDs: stalePendingIDs,
            missingRequestIDs: missingRequestIDs,
            staleDeliveredIDs: staleDeliveredIDs
        )
    }

    // MARK: - ID + Payload

    /// The streak and Snooze are part of the id so a change to either replaces the
    /// pending request (same reasoning as `trialWarningIdentifier`): the managed diff
    /// is by identifier, and an unchanged id would keep the stale copy or actions.
    private func reminderIdentifier(
        dueDayEpoch: Int,
        kind: ReminderSchedulePlanner.DueReminderKind,
        streakAtRisk: Int?,
        offersSnooze: Bool,
        fireDate: Date
    ) -> String {
        let streakToken = streakAtRisk.map { "_streak\($0)" } ?? ""
        let snoozeToken = offersSnooze ? "_snooze" : ""
        return "\(reminderPrefix)due_\(dueDayEpoch)_\(kind.rawValue)\(streakToken)\(snoozeToken)_\(Int(fireDate.timeIntervalSince1970))"
    }

    private func refillReminderIdentifier(dueDayEpoch: Int, fireDate: Date) -> String {
        "\(refillReminderPrefix)day_\(dueDayEpoch)_\(Int(fireDate.timeIntervalSince1970))"
    }

    private func cycleTransitionIdentifier(transitionDayEpoch: Int, fireDate: Date) -> String {
        "\(cycleTransitionPrefix)day_\(transitionDayEpoch)_\(Int(fireDate.timeIntervalSince1970))"
    }

    /// The cohort, terms, and copy revision are part of the id so a blocker
    /// setup, terms, or copy change replaces the pending request: the managed
    /// diff is by identifier, and an unchanged id would keep the stale copy.
    private func trialWarningIdentifier(_ warning: ReminderSchedulePlanner.TrialExpiryWarningIntent) -> String {
        let terms = warning.terms == .hardPaywall ? "hard" : "legacy"
        return "\(trialWarningPrefix)day_\(warning.day)_\(warning.cohort.rawValue)_\(terms)_"
            + "r\(TrialExpiryWarningCopy.revision)_\(Int(warning.fireDate.timeIntervalSince1970))"
    }

    private func isManagedReminderID(_ id: String) -> Bool {
        id == legacyReminderID
            || id.hasPrefix(legacyReminderPrefix)
            || id.hasPrefix(reminderPrefix)
            || id.hasPrefix(refillReminderPrefix)
            || id.hasPrefix(cycleTransitionPrefix)
            || id.hasPrefix(trialWarningPrefix)
            || id.hasPrefix(winbackPrefix)
            || id.hasPrefix(earlyGiftPrefix)
    }

    static func fireDate(from request: UNNotificationRequest) -> Date? {
        if let trigger = request.trigger as? UNCalendarNotificationTrigger,
           let date = Calendar.current.date(from: trigger.dateComponents) {
            return date
        }

        guard let lastComponent = request.identifier.split(separator: "_").last,
              let fireEpoch = TimeInterval(lastComponent) else {
            return nil
        }
        return Date(timeIntervalSince1970: fireEpoch)
    }

    /// A Snooze still waiting to fire keeps its time across rebuilds, until it fires or its day is logged.
    private static func pendingSnooze(in requests: [UNNotificationRequest], now: Date) -> ReminderSchedulePlanner.SnoozeOverride? {
        for request in requests
        where request.content.userInfo[PayloadKey.requestKind] as? String == ReminderSchedulePlanner.DueReminderKind.snooze.rawValue {
            guard let dueDayEpoch = request.content.userInfo[PayloadKey.dueDayEpoch] as? Int,
                  let fireDate = fireDate(from: request),
                  fireDate > now
            else { continue }
            return ReminderSchedulePlanner.SnoozeOverride(dueDayEpoch: dueDayEpoch, firstFireDate: fireDate)
        }
        return nil
    }

    /// The day a reminder was for, on the same date after a time zone change.
    func dueDateFromPayload(userInfo: [AnyHashable: Any]) -> Date? {
        storedDueDate(userInfo: userInfo).map {
            StoredDay.day(of: $0, writtenIn: userInfo[PayloadKey.dueDayTimeZone] as? String)
        }
    }

    private func storedDueDate(userInfo: [AnyHashable: Any]) -> Date? {
        if let value = userInfo[PayloadKey.dueDayEpoch] as? Int {
            return dateFromEpoch(TimeInterval(value))
        }
        if let value = userInfo[PayloadKey.dueDayEpoch] as? Double {
            return dateFromEpoch(value)
        }
        if let value = userInfo[PayloadKey.dueDayEpoch] as? String,
           let epoch = Double(value) {
            return dateFromEpoch(epoch)
        }
        return nil
    }

    private func dateFromEpoch(_ epoch: TimeInterval) -> Date? {
        guard epoch.isFinite, epoch >= minimumSupportedEpoch, epoch <= maximumSupportedEpoch else {
            return nil
        }
        return Date(timeIntervalSince1970: epoch)
    }

    #if DEBUG
    struct ReminderRequestDebugSummary: Hashable {
        let identifier: String
        let title: String
        let body: String
        let categoryIdentifier: String
        let dueDayEpoch: Int?
        let actionTypeRaw: String?
        let requestKind: String?
        let trialWarningDay: Int?
        let dateComponents: DateComponents

        var fireDate: Date? {
            Calendar.current.date(from: dateComponents)
        }
    }

    func reminderCategoryActionIdentifiersForTesting(isPlus: Bool) -> [String] {
        reminderCategoryActions(includeSnooze: isPlus).map(\.identifier)
    }

    func reminderCategoryActionTitlesForTesting(
        isPlus: Bool,
        locale: Locale = PillieLocalization.appLocale
    ) -> [String] {
        reminderCategoryActions(includeSnooze: isPlus, locale: locale).map(\.title)
    }

    func managedRequestIdentifiersForTesting(store: PillStore, now: Date = Date()) -> [String] {
        buildReminderRequests(
            store: store,
            now: now,
            snoozeOverride: nil,
            locale: PillieLocalization.appLocale,
            servedBaseFireDateByDueDayEpoch: [:]
        )
            .map(\.identifier)
            .sorted()
    }

    func managedRequestSummariesForTesting(
        store: PillStore,
        now: Date = Date(),
        locale: Locale = PillieLocalization.appLocale
    ) -> [ReminderRequestDebugSummary] {
        reminderRequestSummaries(
            from: buildReminderRequests(
                store: store,
                now: now,
                snoozeOverride: nil,
                locale: locale,
                servedBaseFireDateByDueDayEpoch: [:]
            )
        )
    }

    func managedRequestSummariesForTesting(
        store: PillStore,
        now: Date,
        snoozeFirstFireDate: Date
    ) -> [ReminderRequestDebugSummary] {
        let dueDayEpoch = Int(Calendar.current.startOfDay(for: now).timeIntervalSince1970)
        return reminderRequestSummaries(
                from: buildReminderRequests(
                    store: store,
                    now: now,
                    snoozeOverride: ReminderSchedulePlanner.SnoozeOverride(
                        dueDayEpoch: dueDayEpoch,
                        firstFireDate: snoozeFirstFireDate
                    ),
                    locale: PillieLocalization.appLocale,
                    servedBaseFireDateByDueDayEpoch: [:]
                )
            )
        }

    private func reminderRequestSummaries(from requests: [UNNotificationRequest]) -> [ReminderRequestDebugSummary] {
        requests.compactMap { request in
            guard let trigger = request.trigger as? UNCalendarNotificationTrigger else {
                return nil
            }
            let userInfo = request.content.userInfo
            return ReminderRequestDebugSummary(
                identifier: request.identifier,
                title: request.content.title,
                body: request.content.body,
                categoryIdentifier: request.content.categoryIdentifier,
                dueDayEpoch: userInfo[PayloadKey.dueDayEpoch] as? Int,
                actionTypeRaw: userInfo[PayloadKey.actionTypeRaw] as? String,
                requestKind: userInfo[PayloadKey.requestKind] as? String,
                trialWarningDay: userInfo[PayloadKey.trialWarningDay] as? Int,
                dateComponents: trigger.dateComponents
            )
        }
        .sorted { $0.identifier < $1.identifier }
    }
    #endif
}

protocol NotificationCenterScheduling: AnyObject {
    func getAuthorizationStatus(completion: @escaping @Sendable (UNAuthorizationStatus) -> Void)
    func requestAuthorization(
        options: UNAuthorizationOptions,
        completionHandler: @escaping @Sendable (Bool, (any Error)?) -> Void
    )
    func setNotificationCategories(_ categories: Set<UNNotificationCategory>)
    func getPendingNotificationRequests(completionHandler: @escaping @Sendable ([UNNotificationRequest]) -> Void)
    func add(
        _ request: UNNotificationRequest,
        withCompletionHandler completionHandler: (@Sendable ((any Error)?) -> Void)?
    )
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func getDeliveredNotifications(completionHandler: @escaping @Sendable ([UNNotification]) -> Void)
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
}

extension UNUserNotificationCenter: NotificationCenterScheduling {
    func getAuthorizationStatus(completion: @escaping @Sendable (UNAuthorizationStatus) -> Void) {
        getNotificationSettings { settings in
            completion(settings.authorizationStatus)
        }
    }
}

extension UNAuthorizationStatus {
    var permitsNotificationScheduling: Bool {
        switch self {
        case .authorized, .provisional, .ephemeral:
            true
        case .notDetermined, .denied:
            false
        @unknown default:
            false
        }
    }
}
