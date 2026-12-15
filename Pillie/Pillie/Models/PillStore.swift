// xcode: set sdk=iOS

//
//  PillStore.swift
//  Pillie
//

import Foundation
import SwiftUI
import SwiftData
import UIKit
import os.signpost

@Observable
class PillStore {
    private(set) var packs: [PillPack]
    var protocolChangeVersion: Int = 0
    /// Wall-clock date. Copy that says "today" or "tomorrow" reads this so it
    /// redraws at midnight, which does not move the live dose day.
    private(set) var civilDay: Date = Calendar.current.startOfDay(for: PillieClock.now)
    private(set) var dayRecordsRevision: Int = 0

    var pack: PillPack {
        if let current = activePack {
            return current
        }
        guard let last = packs.last else {
            let fallback = PillPack(startDate: PillieClock.now, packNumber: 1)
            return fallback
        }
        return last
    }

    var reminderHour: Int {
        didSet {
            UserDefaults.standard.set(reminderHour, forKey: Self.reminderHourKey)
            handleReminderTimeChange()
        }
    }
    var reminderMinute: Int {
        didSet {
            UserDefaults.standard.set(reminderMinute, forKey: Self.reminderMinuteKey)
            handleReminderTimeChange()
        }
    }
    /// The last reminder time saved in Settings, kept until the routine restarts.
    private(set) var reminderTimeChange: ReminderTimeChange? {
        didSet {
            if let data = reminderTimeChange.flatMap({ try? JSONEncoder().encode($0) }) {
                UserDefaults.standard.set(data, forKey: Self.reminderTimeChangeKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.reminderTimeChangeKey)
            }
        }
    }
    /// What Home says after the reminder moved with her to a new time zone. Nil once
    /// she closes it or picks a time herself.
    private(set) var reminderTravelNotice: ReminderTravelNotice? {
        didSet {
            if let data = reminderTravelNotice.flatMap({ try? JSONEncoder().encode($0) }) {
                UserDefaults.standard.set(data, forKey: Self.reminderTravelNoticeKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.reminderTravelNoticeKey)
            }
        }
    }
    var autoReminderIntervalMinutes: Int {
        didSet {
            let normalized = Self.normalizedAutoReminderInterval(autoReminderIntervalMinutes)
            if normalized != autoReminderIntervalMinutes {
                autoReminderIntervalMinutes = normalized
                return
            }
            UserDefaults.standard.set(normalized, forKey: Self.autoReminderIntervalKey)
        }
    }
    var autoReminderRetryLimit: Int {
        didSet {
            let normalized = Self.normalizedAutoReminderRetryLimit(autoReminderRetryLimit)
            if normalized != autoReminderRetryLimit {
                autoReminderRetryLimit = normalized
                return
            }
            UserDefaults.standard.set(normalized, forKey: Self.autoReminderRetryLimitKey)
        }
    }
    /// Whether the user has chosen their follow-up nudges themselves. The
    /// retry limit has a default, so its value alone can't say that.
    let followUpDefaults: FollowUpDefaults
    var autoRemindersConfigured: Bool {
        didSet { UserDefaults.standard.set(autoRemindersConfigured, forKey: Self.autoRemindersConfiguredKey) }
    }
    var refillReminderThresholdDays: Int {
        didSet {
            let normalized = Self.normalizedRefillReminderThreshold(refillReminderThresholdDays)
            if normalized != refillReminderThresholdDays {
                refillReminderThresholdDays = normalized
                return
            }
            UserDefaults.standard.set(normalized, forKey: Self.refillReminderThresholdDaysKey)
        }
    }
    var patchRestockReminderThresholdPatches: Int {
        didSet {
            let normalized = Self.normalizedPatchRestockReminderThreshold(patchRestockReminderThresholdPatches)
            if normalized != patchRestockReminderThresholdPatches {
                patchRestockReminderThresholdPatches = normalized
                return
            }
            UserDefaults.standard.set(normalized, forKey: Self.patchRestockReminderThresholdPatchesKey)
        }
    }
    /// Whether the free Cycle Transition Notice (#123) is planned. Defaults ON. This is a
    /// free, informational notice — it is NOT a Smart Reminders / Pillie+ perk and is not
    /// gated by the entitlement.
    var cycleTransitionNoticeEnabled: Bool {
        didSet { UserDefaults.standard.set(cycleTransitionNoticeEnabled, forKey: Self.cycleTransitionNoticeEnabledKey) }
    }
    var newPackNudge: ReminderSchedulePlanner.NewPackNudge {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(newPackNudge), forKey: Self.newPackNudgeKey)
        }
    }
    /// Whether the supply reminder is planned (Settings, Supply reminder). Defaults ON.
    var supplyReminderEnabled: Bool {
        didSet { UserDefaults.standard.set(supplyReminderEnabled, forKey: Self.supplyReminderEnabledKey) }
    }
    var contraceptiveMethod: ContraceptiveMethod {
        didSet { UserDefaults.standard.set(contraceptiveMethod.rawValue, forKey: Self.contraceptiveMethodKey) }
    }

    /// Whether a method was ever chosen. Until then `contraceptiveMethod` holds
    /// the default, which onboarding must not show as her pick.
    var hasChosenContraceptiveMethod: Bool {
        UserDefaults.standard.string(forKey: Self.contraceptiveMethodKey) != nil
    }
    /// Raw custom Due Action Reminder title (Pillie+ perk). A Personalization Setting,
    /// not Tracking Data: it survives a contraception method change and a Tracking Data
    /// Reset, and is retained — but ignored — when Plus lapses (build-time gate lives in
    /// `CustomReminderCopy`). Empty string means "use the default method-aware copy".
    var customDueReminderTitle: String {
        didSet { UserDefaults.standard.set(customDueReminderTitle, forKey: Self.customDueReminderTitleKey) }
    }
    /// Raw custom Due Action Reminder body (Pillie+ perk). See `customDueReminderTitle`.
    var customDueReminderBody: String {
        didSet { UserDefaults.standard.set(customDueReminderBody, forKey: Self.customDueReminderBodyKey) }
    }
    /// Raw custom Auto-Reminder Retry title (Pillie+ perk). Same Personalization-Setting
    /// semantics as `customDueReminderTitle`; empty means "use the default retry copy".
    var customRetryReminderTitle: String {
        didSet { UserDefaults.standard.set(customRetryReminderTitle, forKey: Self.customRetryReminderTitleKey) }
    }
    /// Raw custom Auto-Reminder Retry body (Pillie+ perk). See `customRetryReminderTitle`.
    var customRetryReminderBody: String {
        didSet { UserDefaults.standard.set(customRetryReminderBody, forKey: Self.customRetryReminderBodyKey) }
    }
    /// The reminder sound (Pillie+). A Personalization Setting like the custom
    /// copy: kept but ignored when Plus lapses.
    var reminderSound: ReminderSoundSettings {
        didSet {
            UserDefaults.standard.set(try? JSONEncoder().encode(reminderSound), forKey: Self.reminderSoundKey)
        }
    }
    /// Whether the Home Review Prompt's Sentiment Gate has been permanently answered
    /// (PRD #132 / ADR 0005). A positive OR negative response sets this once and the card
    /// never returns. Default off.
    var reviewPromptPermanentlySuppressed: Bool {
        didSet { UserDefaults.standard.set(reviewPromptPermanentlySuppressed, forKey: Self.reviewPromptPermanentlySuppressedKey) }
    }
    /// When the Review Prompt card was last soft-dismissed (the close control). Starts the
    /// 90-day cooldown so the success-gated ask only re-shows after a long while (#132).
    var reviewPromptLastSoftDismissal: Date? {
        didSet {
            if let date = reviewPromptLastSoftDismissal {
                UserDefaults.standard.set(date, forKey: Self.reviewPromptLastSoftDismissalKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.reviewPromptLastSoftDismissalKey)
            }
        }
    }
    /// How many times the Review Prompt card has been soft-dismissed. The card is
    /// permanently suppressed once this reaches the lifetime cap (#132).
    var reviewPromptSoftDismissalCount: Int {
        didSet { UserDefaults.standard.set(reviewPromptSoftDismissalCount, forKey: Self.reviewPromptSoftDismissalCountKey) }
    }
    var appActivatedDate: Date? {
        didSet {
            if let date = appActivatedDate {
                UserDefaults.standard.set(date, forKey: Self.appActivatedDateKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.appActivatedDateKey)
            }
            invalidateAllSnapshotCaches()
        }
    }
    var streakResetDate: Date? {
        didSet {
            if let date = streakResetDate {
                UserDefaults.standard.set(date, forKey: Self.streakResetDateKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.streakResetDateKey)
            }
        }
    }

    /// The run a same-method reset carried past `streakResetDate`: a new pack type or
    /// pill number rewrites the records, not her streak.
    struct StreakCarry: Codable, Equatable {
        var days: Int
        var tasks: Int
    }

    private(set) var streakCarry: StreakCarry? {
        didSet {
            if let streakCarry, let data = try? JSONEncoder().encode(streakCarry) {
                UserDefaults.standard.set(data, forKey: Self.streakCarryKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.streakCarryKey)
            }
        }
    }

    /// Starts the streak walk over on `anchor`. A same-method change keeps the run
    /// that ended the day before; it must be read before the old records go.
    private func restartStreak(on anchor: Date, carrying carry: StreakCarry?) {
        streakResetDate = anchor
        streakCarry = carry
    }

    /// The run up to the day before `anchor`, read from the records as they stand.
    private func streakCarry(before anchor: Date) -> StreakCarry? {
        guard let lastDay = Calendar.current.date(byAdding: .day, value: -1, to: startOfDaySafe(anchor)) else { return nil }
        let carry = StreakCarry(days: streak(from: lastDay, countingFirstAsTaken: false), tasks: taskStreak(from: lastDay))
        return carry.days > 0 || carry.tasks > 0 ? carry : nil
    }

    /// Clears a carried run along with the cutoff, for QA states that set their own.
    func setStreakResetDateForTesting(_ date: Date?) {
        streakResetDate = date
        streakCarry = nil
    }
    var painPoints: Set<PainPoint> {
        didSet {
            let rawValues = painPoints.map { $0.rawValue }
            UserDefaults.standard.set(rawValues, forKey: Self.painPointsKey)
        }
    }
    var personalGoal: PersonalGoal? {
        didSet {
            if let goal = personalGoal {
                UserDefaults.standard.set(goal.rawValue, forKey: Self.personalGoalKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.personalGoalKey)
            }
        }
    }
    var missFrequency: MissFrequency? {
        didSet {
            if let freq = missFrequency {
                UserDefaults.standard.set(freq.rawValue, forKey: Self.missFrequencyKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.missFrequencyKey)
            }
        }
    }
    var acquisitionSource: AcquisitionSource? {
        didSet {
            if let source = acquisitionSource {
                UserDefaults.standard.set(source.rawValue, forKey: Self.acquisitionSourceKey)
            } else {
                UserDefaults.standard.removeObject(forKey: Self.acquisitionSourceKey)
            }
        }
    }

    private let modelContext: ModelContext
    // Retains the container in previews so backing data isn't destroyed
    private var _containerRef: ModelContainer?

    // MARK: - Read-model indexes + caches

    private struct PackTimelineEntry {
        let pack: PillPack
        let startEpochDay: Int
        let packNumber: Int
    }

    private var dayRecordIndexByPackID: [UUID: [Int: PillDay]] = [:]
    /// Memoization only. Observing a fill during layout aborts AttributeGraph.
    @ObservationIgnored
    private var snapshotCacheByPackID: [UUID: [Int: PillScheduleSnapshot]] = [:]
    /// Bumped whenever a snapshot is invalidated, so memos built on snapshots know to rebuild.
    @ObservationIgnored
    private(set) var snapshotGeneration = 0
    /// Memoization only: the pill question's log (ENG-318), read by several Home views per
    /// update. Rebuilt when its key changes.
    @ObservationIgnored
    var pillQuestionLogMemo: (key: PillQuestionLogKey, log: [PillQuestionDay])?
    private var packTimeline: [PackTimelineEntry] = []

    /// Live day the cached read model was last computed against. Status is
    /// relative to the next reminder, so only crossing it invalidates the caches.
    @ObservationIgnored private var lastKnownLiveDay: Date?
    @ObservationIgnored private var lastKnownTimeZone: TimeZone?
    @ObservationIgnored private var dayContextObservers: [NSObjectProtocol] = []
    @ObservationIgnored private var doseWindowTimer: Timer?

    // MARK: - UserDefaults keys (settings only)

    private static let reminderHourKey = "pillie_reminder_hour"
    private static let reminderMinuteKey = "pillie_reminder_minute"
    private static let autoReminderIntervalKey = "pillie_auto_reminder_interval_minutes"
    private static let autoReminderRetryLimitKey = "pillie_auto_reminder_retry_limit"
    private static let autoRemindersConfiguredKey = "pillie_auto_reminders_configured"
    private static let calmFollowUpDefaultsKey = "pillie_calm_follow_up_defaults"
    private static let refillReminderThresholdDaysKey = "pillie_refill_reminder_threshold_days"
    private static let patchRestockReminderThresholdPatchesKey = "pillie_patch_restock_threshold_patches"
    private static let contraceptiveMethodKey = "pillie_contraceptive_method"
    private static let cycleTransitionNoticeEnabledKey = "pillie_cycle_transition_notice_enabled"
    private static let supplyReminderEnabledKey = "pillie_supply_reminder_enabled"
    private static let newPackNudgeKey = "pillie_new_pack_nudge"
    private static let customDueReminderTitleKey = "pillie_custom_due_reminder_title"
    private static let customDueReminderBodyKey = "pillie_custom_due_reminder_body"
    private static let customRetryReminderTitleKey = "pillie_custom_retry_reminder_title"
    private static let customRetryReminderBodyKey = "pillie_custom_retry_reminder_body"
    private static let reminderSoundKey = "pillie_reminder_sound"
    private static let reviewPromptPermanentlySuppressedKey = "pillie_review_prompt_permanently_suppressed"
    private static let reviewPromptLastSoftDismissalKey = "pillie_review_prompt_last_soft_dismissal"
    private static let reviewPromptSoftDismissalCountKey = "pillie_review_prompt_soft_dismissal_count"
    private static let appActivatedDateKey = "pillie_app_activated_date"
    private static let streakResetDateKey = "pillie_streak_reset_date"
    private static let streakCarryKey = "pillie_streak_carry"
    private static let storedDaysTimeZoneKey = "pillie_stored_days_time_zone"
    private static let reminderTimeChangeKey = "pillie_reminder_time_change"
    private static let reminderTravelNoticeKey = "pillie_reminder_travel_notice"
    private static let painPointsKey = "pillie_pain_points"
    private static let personalGoalKey = "personalGoal"
    private static let missFrequencyKey = "missFrequency"
    // Read by SubscriptionManager to tag the RevenueCat subscriber with acquisition_source.
    static let acquisitionSourceKey = "pillie_acquisition_source"
    private static let minimumSupportedEpoch: TimeInterval = -2_208_988_800 // 1900-01-01
    private static let maximumSupportedEpoch: TimeInterval = 7_258_118_400 // 2200-01-01
    private static let snapshotCacheLimitPerPack = 512
    private static let perfLog = OSLog(subsystem: Bundle.main.bundleIdentifier ?? "com.idrisskone.pillie", category: "PillStorePerf")

    static let autoReminderIntervalOptions: [Int] = [5, 10, 15, 30]
    static let autoReminderRetryLimitOptions: [Int] = [0, 1, 2, 3, 5]

    /// What follow-ups do until the user picks their own.
    struct FollowUpDefaults: Equatable {
        let intervalMinutes: Int
        let retryLimit: Int

        /// One follow-up, half an hour after the reminder.
        static let calm = FollowUpDefaults(intervalMinutes: 30, retryLimit: 1)
        /// Installs from before the calm defaults keep the cadence they had.
        static let legacy = FollowUpDefaults(intervalMinutes: 10, retryLimit: 3)
    }

    /// Decides once, on the first launch of a build that has calm defaults,
    /// which ones this install uses. Call it before the store is created.
    static func recordFollowUpDefaults(hasExistingAppState: Bool, defaults: UserDefaults = .standard) {
        guard defaults.object(forKey: calmFollowUpDefaultsKey) == nil else { return }
        defaults.set(!hasExistingAppState, forKey: calmFollowUpDefaultsKey)
    }
    static let refillReminderThresholdOptions: [Int] = [3, 5, 7]
    static let patchRestockReminderThresholdOptions: [Int] = [1, 2]
    // MARK: - Computed

    /// The live day: last reminder through the next one, not civil midnight. It
    /// never precedes the active pack's first day, or the day its setup named as
    /// today's pill, so a routine started before that day's reminder begins its
    /// first live day right away.
    var today: Date {
        guard let activePack else { return liveDoseDay }
        let firstLiveDay = activePack.firstLiveDay.map { startOfDaySafe($0) } ?? .distantPast
        return max(liveDoseDay, startOfDaySafe(activePack.resolvedCycleAnchor().date), firstLiveDay)
    }

    /// The day a "today is cycle day N" edit lands on. Before an evening reminder
    /// the live day is still yesterday, whose reminder already passed: an unlogged
    /// pill placed there reads overdue at once, firing a catch-up reminder and the
    /// shields. So only a taken answer lands on the live day; anything else lands
    /// on the calendar day, the pill the next reminder is for.
    func anchorDay(for answer: TodayPillPick.Answer?) -> Date {
        TodayPillPick.Answer.anchorDay(
            for: answer,
            now: PillieClock.now,
            reminderHour: reminderHour,
            reminderMinute: reminderMinute
        )
    }

    /// The live day read from the clock alone. Code that replaces or re-anchors
    /// the pack, and the rollover check, use it: `today` depends on the pack
    /// being replaced, and on a pinned QA clock the clamp hides the clock moving.
    private var liveDoseDay: Date {
        reminderClock.liveDay(at: PillieClock.now)
    }

    /// Each dose day's reminder moment. A time saved in Settings applies from the
    /// next dose day; days already lived keep theirs.
    var reminderClock: ReminderClock {
        ReminderClock(
            current: ReminderTimeChange.Time(hour: reminderHour, minute: reminderMinute),
            change: reminderTimeChange
        )
    }

    /// Settings' reminder time. A late dose never turns missed and a missed one
    /// never reopens because the reminder moved.
    func changeReminderTime(hour: Int, minute: Int) {
        let previous = ReminderTimeChange.Time(hour: reminderHour, minute: reminderMinute)
        let new = ReminderTimeChange.Time(hour: hour, minute: minute)
        guard new != previous else { return }
        reminderTravelNotice = nil
        reminderTimeChange = ReminderTimeChange.moving(
            from: previous,
            to: new,
            at: PillieClock.now,
            pending: reminderTimeChange
        ) { [self] day, clock in
            isLate(day, under: clock)
        }
        reminderHour = hour
        reminderMinute = minute
    }

    func dismissReminderTravelNotice() {
        reminderTravelNotice = nil
    }

    private func isLate(_ day: Date, under clock: ReminderClock) -> Bool {
        guard day >= today,
              let snapshot = scheduleSnapshot(for: day),
              snapshot.dueAction?.type.enforcesAdherence == true,
              snapshot.status != .taken, snapshot.status != .breakDay,
              let reminder = clock.reminder(on: day) else { return false }
        return !DoseStanding.startedAfterReminder(packStartedAt: snapshot.pack.startedAt, day: day, reminder: reminder)
    }

    var activePack: PillPack? {
        if let current = packs.first(where: { $0.isCurrent }) {
            return current
        }
        return packs.last
    }

    var currentDayIndex: Int {
        pack.cycleDayIndex(on: today)
    }

    var daysOnCurrentPack: Int {
        Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: pack.startDate), to: today).day ?? 0
    }

    var isRefillDue: Bool {
        if pack.method == .ring,
           let action = dueAction(on: today),
           action.type == .ringReinsert {
            return false
        }
        // elapsedCycleDays honors the mid-cycle anchor (and pinned ring insertion),
        // so a pack that started on cycle day N completes after cycleLength - (N-1)
        // calendar days — the same day cycleDayIndex wraps back to day 1.
        return pack.elapsedCycleDays(on: today) >= pack.cycleLength
    }

    var daysOverdue: Int {
        max(0, pack.elapsedCycleDays(on: today) - pack.cycleLength)
    }

    var refillCTALabel: String {
        pack.method == .pill ? "Start New Pack" : "Start New Cycle"
    }

    var refillBannerTitle: String {
        pack.method == .pill ? "Pack Complete!" : "Cycle Complete!"
    }

    var refillBannerSubtitle: String {
        let n = pack.packNumber
        let overdue = daysOverdue
        if pack.method == .pill {
            if overdue > 1 {
                return "Your pack ended \(overdue) days ago. Start a new pack to continue tracking."
            } else if overdue == 1 {
                return "Your pack ended 1 day ago. Start a new pack to continue tracking."
            }
            return "You've finished Pack \(n). Start a new pack to keep tracking."
        } else {
            let methodName = pack.method == .patch ? "patch" : "ring"
            if overdue > 1 {
                return "Your \(methodName) cycle ended \(overdue) days ago. Start a new cycle to continue tracking."
            } else if overdue == 1 {
                return "Your \(methodName) cycle ended 1 day ago. Start a new cycle to continue tracking."
            }
            return "You've completed Cycle \(n). Start a new cycle to keep tracking."
        }
    }

    /// Missed days a bought watering can covered, mirrored from the saved garden. Only the
    /// streak reads this: it bridges them, and nothing else about the day changes.
    var canCoveredDays: Set<DayStamp> = []

    var currentStreak: Int {
        streak(from: today, countingFirstAsTaken: false)
    }

    var streakAfterCompletingToday: Int {
        streak(from: today, countingFirstAsTaken: true)
    }

    /// The streak as it would stand with `days` covered by watering cans too, so the can sheet
    /// can name the run a purchase keeps before anything is bought.
    func streak(alsoCovering days: some Sequence<DayStamp>) -> Int {
        streak(from: today, countingFirstAsTaken: false, covered: canCoveredDays.union(days))
    }

    /// The streak once Home's button has logged `log`, with the last seven days it is
    /// read from (the shake screen's ending). A late log leaves the missed task missed,
    /// so the streak starts over on today's wearing day.
    func shakeWeek(after log: TodayLog?) -> ShakeWeek {
        let today = self.today
        let isCatchUp = if case .catchUp = log { true } else { false }
        let restartsToday = isCatchUp && scheduleSnapshot(for: today).map {
            $0.isPassiveActive && $0.pack.elapsedCycleDays(on: today) < $0.pack.cycleLength
        } == true
        let walk = streakWalk(from: today, countingFirstAsTaken: !isCatchUp)
        let carried = activePack == nil ? 0 : streakCarry?.days ?? 0
        return ShakeWeek(
            walk: walk,
            today: today,
            streak: restartsToday ? 1 : StreakWalk.streak(of: walk, carried: carried),
            carried: carried,
            restartsToday: restartsToday,
            isLate: wasLoggedLate
        )
    }

    /// The days after `day` up to today, oldest first, each with its verdict and the run
    /// ending on it. The garden settles from these, so it counts what the streak counts.
    /// `takingToday` reads today as taken before it is logged, for the pill screen's forecast.
    func gardenDays(after day: DayStamp?, takingToday: Bool = false) -> [GardenDay] {
        GardenDay.days(
            from: streakWalk(from: today, countingFirstAsTaken: takingToday),
            carried: activePack == nil ? 0 : streakCarry?.days ?? 0,
            after: day,
            today: DayStamp(today),
            saidMissed: { MissedDoseSwitch.isOn && self.missedDoseAnswer(on: $0) == .saidMissed }
        )
    }

    /// The run ending on `currentDay`. A run that reaches `streakResetDate` unbroken
    /// goes on with the run a same-method reset carried over.
    private func streak(from currentDay: Date, countingFirstAsTaken: Bool, covered: Set<DayStamp>? = nil) -> Int {
        guard activePack != nil else { return 0 }
        return StreakWalk.streak(
            of: streakWalk(from: currentDay, countingFirstAsTaken: countingFirstAsTaken, covered: covered),
            carried: streakCarry?.days ?? 0
        )
    }

    /// Every calendar day from `currentDay` back to where the routine began, each with its
    /// verdict, with any bridgeable run of missed days a watering can covered read as such.
    /// `covered` is `canCoveredDays` when nil.
    private func streakWalk(from currentDay: Date, countingFirstAsTaken: Bool, covered: Set<DayStamp>? = nil) -> some Sequence<StreakWalkDay> {
        let calendar = Calendar.current
        let routine = activePack?.method
        let start = calendar.startOfDay(for: currentDay)
        let resetCutoff = streakResetDate.map { calendar.startOfDay(for: $0) }
        let walk = sequence(first: start) { calendar.date(byAdding: .day, value: -1, to: $0) }
            .lazy
            .map { self.scheduleSnapshot(for: $0) }
            .prefix { routine != nil && $0?.pack.method == routine }
            .compactMap { $0 }
            .map { snapshot in
                StreakWalkDay(
                    date: snapshot.date,
                    verdict: StreakVerdict(
                        snapshot,
                        isFirstDay: snapshot.date == start,
                        countingFirstAsTaken: countingFirstAsTaken
                    ),
                    isBeforeReset: resetCutoff.map { snapshot.date < $0 } ?? false
                )
            }
        return StreakWalk.bridged(walk, covered: covered ?? canCoveredDays, calendar: calendar)
    }

    /// Checked in after the day it was due had ended. A check-in after the reminder on
    /// its own day is the ordinary case, so it stays a plain check.
    private func wasLoggedLate(_ day: Date) -> Bool {
        guard let takenAt = takenAt(on: day) else { return false }
        return !Calendar.current.isDate(takenAt, inSameDayAs: day)
    }

    /// The dose record inside a date window (issue #169, the Trial-End
    /// Paywall's own-stats): decided due actions and how many were completed.
    /// Only terminal statuses count — `.upcoming` (today, not yet logged),
    /// break days, and `.noData` gaps are excluded from both sides so a gap or
    /// an unfinished today never reads as a miss.
    func doseRecord(from startDate: Date, to endDate: Date) -> (taken: Int, due: Int) {
        guard let routine = activePack?.method else { return (0, 0) }
        let cal = Calendar.current
        let windowStart = cal.startOfDay(for: startDate)
        let windowEnd = min(cal.startOfDay(for: endDate), today)

        var taken = 0
        var due = 0
        for snapshot in dueSnapshotsBackwards(from: windowEnd, routine: routine) {
            if snapshot.date < windowStart { break }
            guard let status = snapshot.status else { continue }
            switch status {
            case .taken:
                taken += 1
                due += 1
            case .missed:
                due += 1
            case .upcoming, .breakDay, .noData:
                continue
            }
        }
        return (taken, due)
    }

    var nextReminderTime: String {
        let h = reminderHour
        let m = reminderMinute
        let period = h >= 12 ? "PM" : "AM"
        let displayHour = h == 0 ? 12 : (h > 12 ? h - 12 : h)
        return String(format: "%d:%02d %@", displayHour, m, period)
    }

    var autoReminderIntervalDisplay: String {
        "Every \(autoReminderIntervalMinutes) min"
    }

    var autoReminderRetryLimitDisplay: String {
        switch autoReminderRetryLimit {
        case 0:
            return "Off"
        case 1:
            return "1 nudge"
        default:
            return "\(autoReminderRetryLimit) nudges"
        }
    }

    var refillReminderThresholdDisplay: String {
        "\(refillReminderThresholdDays) days before end"
    }

    var patchRestockReminderThresholdDisplay: String {
        let patches = patchRestockReminderThresholdPatches
        return patches == 1 ? "1 patch left" : "\(patches) patches left"
    }

    var isTodayTaken: Bool {
        statusForDate(today) == .taken
    }

    /// Whether today requires no blocking: taken, or no hormone dose is due.
    /// An untaken sugar pill is handled, and so is the first day of a pack
    /// started after that day's reminder: its catch-up reminder still fires,
    /// but shields wait for the next reminder.
    var isTodayHandled: Bool {
        if isTodayTaken { return true }
        guard let snapshot = scheduleSnapshot(for: today), let due = snapshot.dueAction else { return false }
        guard due.type.enforcesAdherence else { return true }
        guard let reminder = reminderClock.reminder(on: today) else { return false }
        return DoseStanding.startedAfterReminder(packStartedAt: snapshot.pack.startedAt, day: today, reminder: reminder)
    }

    /// Whether today has nothing to log: a passive wearing day or a no-pill break.
    var isTodayNothingDue: Bool {
        guard let due = dueAction(on: today) else { return false }
        return !due.type.requiresUserAction
    }

    /// Periodic action-day rule mirrored to the DeviceActivity extension. The
    /// indices come from DoseScheduleEngine itself so blocking cannot drift from
    /// the schedule used by Home, Calendar, and reminders.
    var blockingScheduleMirror: BlockingScheduleMirror {
        let activePack = pack
        let calendar = Calendar.current
        let referenceDate = today
        let cycleLength = activePack.cycleLength
        let anchor = activePack.resolvedCycleAnchor()
        var actionDayIndices: Set<Int> = []

        for offset in 0..<cycleLength {
            guard let date = calendar.date(byAdding: .day, value: offset, to: referenceDate),
                  let action = DoseScheduleEngine.dueAction(
                    on: date,
                    pack: activePack,
                    calendar: calendar
                  ),
                  action.type.enforcesAdherence else {
                continue
            }
            actionDayIndices.insert(action.cycleDay - 1)
        }

        return BlockingScheduleMirror(
            anchorDate: anchor.date,
            anchorCycleDayIndex: anchor.dayIndex,
            cycleLength: cycleLength,
            actionDayIndices: Array(actionDayIndices),
            timeZoneIdentifier: calendar.timeZone.identifier
        )
    }

    var todayDueAction: DoseScheduleAction? {
        guard !isRefillDue else { return nil }
        guard let action = dueAction(on: today) else { return nil }
        return action.type.requiresUserAction ? action : nil
    }

    var nextDueAction: DoseScheduleAction? {
        guard let activePack else { return nil }
        return DoseScheduleEngine.nextDueActions(from: today, limit: 1, pack: activePack).first
    }

    func nextUntakenDueAction(from date: Date = Date()) -> DoseScheduleAction? {
        guard let targetPack = pack(for: date) else { return nil }
        let start = startOfDaySafe(date)
        let scanLimit = max(48, targetPack.cycleLength * 6)

        let dueActions = DoseScheduleEngine.nextDueActions(
            from: start,
            limit: scanLimit,
            pack: targetPack
        )

        for due in dueActions {
            if let snapshot = scheduleSnapshot(for: due.date, in: targetPack), snapshot.status != .taken {
                return due
            }
        }

        return nil
    }

    var alarmAction: DoseScheduleAction? {
        guard !isRefillDue else { return nil }
        return nextUntakenDueAction(from: today)
    }

    /// Set while Today waits on this install's first Due Action Reminder with
    /// nothing logged. `isTodayTaken || isCaughtUpToday` stands in for "anything
    /// logged": before the first reminder fires, only the open live day can hold one.
    var firstReminderHandoff: FirstReminderHandoff? {
        let now = PillieClock.now
        return FirstReminderHandoff.resolve(
            installedAt: FirstReminderInstall.date(),
            reminderHour: reminderHour,
            reminderMinute: reminderMinute,
            now: now,
            hasLoggedAnything: isTodayTaken || isCaughtUpToday,
            isDoseDue: isTodayDoseDue(at: now),
            notificationsDenied: NotificationPermission.shared.isDenied
        )
    }

    /// Whether today's dose is untaken and past its reminder: the planner's
    /// catch-up territory, so a reminder for it is already on its way.
    private func isTodayDoseDue(at now: Date) -> Bool {
        guard todayDueAction != nil, !isTodayTaken,
              let reminder = reminderClock.reminder(on: today)
        else { return false }
        return now >= reminder
    }

    var alarmBadge: String {
        alarmAction?.badgeLabel ?? "NONE"
    }

    var alarmDisplayTime: String {
        nextReminderTime
    }

    var todayCTA: String {
        todayDueAction?.ctaLabel ?? "No Action Due Today"
    }

    var todayStatusBadge: String {
        todayDueAction?.badgeLabel ?? "NONE"
    }

    // MARK: - Schedule Read Model

    /// Returns the single-source schedule snapshot used by Home/Calendar/Settings
    /// for date-based status and due-action rendering.
    func scheduleSnapshot(for date: Date) -> PillScheduleSnapshot? {
        let signpostID = OSSignpostID(log: Self.perfLog)
        os_signpost(.begin, log: Self.perfLog, name: "scheduleSnapshot", signpostID: signpostID)
        defer { os_signpost(.end, log: Self.perfLog, name: "scheduleSnapshot", signpostID: signpostID) }

        let day = startOfDaySafe(date)
        guard let targetPack = pack(for: day) else { return nil }
        return scheduleSnapshot(for: day, in: targetPack)
    }

    /// Resolves a cycle-day index (0-based) into a schedule snapshot for a specific pack.
    /// Used by cycle-strip UIs so they share the same status logic as calendar cells.
    func scheduleSnapshot(forCycleIndex index: Int, in pack: PillPack) -> PillScheduleSnapshot? {
        let cycleLength = max(1, pack.cycleLength)
        let normalizedIndex = ((index % cycleLength) + cycleLength) % cycleLength

        let baseDate: Date
        let dayOffset: Int
        if pack.method == .ring, let ringDate = pack.ringInsertionDate {
            baseDate = startOfDaySafe(ringDate)
            dayOffset = normalizedIndex
        } else {
            let normalizedAnchor = PillPack.normalizedCycleDayAnchorIndex(pack.cycleDayAnchorIndex, cycleLength: cycleLength)
            dayOffset = normalizedIndex - normalizedAnchor
            baseDate = startOfDaySafe(pack.startDate)
        }

        guard let resolvedDate = Calendar.current.date(byAdding: .day, value: dayOffset, to: baseDate) else {
            return nil
        }
        // Indices before a mid-cycle anchor resolve to dates owned by the previous
        // pack (e.g. the pill days logged before a method switch). Render those from
        // the pack that actually tracked them so real records show instead of
        // phantom misses.
        if let owner = self.pack(for: resolvedDate), owner.id != pack.id {
            return scheduleSnapshot(for: resolvedDate, in: owner)
        }
        return scheduleSnapshot(for: resolvedDate, in: pack)
    }

    /// Batch API for month grid consumers. Keys are month day numbers (1-based).
    func monthSnapshots(for month: Date) -> [Int: PillScheduleSnapshot] {
        let calendar = Calendar.current
        let components = calendar.dateComponents([.year, .month], from: month)
        guard let monthStart = calendar.date(from: components),
              let dayRange = calendar.range(of: .day, in: .month, for: monthStart) else {
            return [:]
        }

        var snapshots: [Int: PillScheduleSnapshot] = [:]
        snapshots.reserveCapacity(dayRange.count)

        for day in dayRange {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart),
                  let snapshot = scheduleSnapshot(for: date) else {
                continue
            }
            snapshots[day] = snapshot
        }

        return snapshots
    }

    /// Batch API for cycle-strip consumers. Keys are requested cycle indices.
    func cycleSnapshots(for indices: [Int], in pack: PillPack) -> [Int: PillScheduleSnapshot] {
        var snapshots: [Int: PillScheduleSnapshot] = [:]
        snapshots.reserveCapacity(indices.count)

        for index in indices {
            if let snapshot = scheduleSnapshot(forCycleIndex: index, in: pack) {
                snapshots[index] = snapshot
            }
        }

        return snapshots
    }

    /// Batch status lookup keyed by epoch-day used by notification scheduling.
    func statusesByEpochDay(for dates: [Date]) -> [Int: PillDay.Status] {
        var statuses: [Int: PillDay.Status] = [:]
        statuses.reserveCapacity(dates.count)

        for date in dates {
            let day = startOfDaySafe(date)
            let key = epochDay(for: day)
            if statuses[key] != nil { continue }
            if let status = scheduleSnapshot(for: day)?.status {
                statuses[key] = status
            }
        }

        return statuses
    }

    // MARK: - Home Review Prompt (#132)

    /// Whether the Home Review Prompt's Sentiment Gate card shows this pass, or why it is
    /// suppressed. `higherPriorityCardShowing` is supplied by Home (whether the Refill
    /// or Blocking card would render) so the "one ask per visit" rule stays a pure,
    /// tested branch rather than view logic. Streak basis is the active pack's method,
    /// matching how `currentStreak` is counted.
    func reviewPromptDecision(higherPriorityCardShowing: Bool) -> ReviewPromptEligibility.Decision {
        ReviewPromptEligibility.evaluate(
            for: ReviewPromptEligibility.State(
                method: pack.method,
                currentStreak: completedTaskStreak,
                permanentlySuppressed: reviewPromptPermanentlySuppressed,
                lastSoftDismissal: reviewPromptLastSoftDismissal,
                softDismissalCount: reviewPromptSoftDismissalCount,
                higherPriorityCardShowing: higherPriorityCardShowing,
                now: PillieClock.now
            )
        )
    }

    /// Records that the user answered the Sentiment Gate (positive or negative). Both
    /// answers permanently suppress the prompt — a responder is never re-asked, even after
    /// Apple's annual quota resets.
    func recordReviewPromptAnswered() {
        reviewPromptPermanentlySuppressed = true
    }

    /// Soft-dismisses the Review Prompt card (the close control): starts the 90-day
    /// cooldown and counts the appearance toward the lifetime cap.
    func softDismissReviewPrompt() {
        reviewPromptLastSoftDismissal = PillieClock.now
        reviewPromptSoftDismissalCount += 1
    }

    // MARK: - Actions

    func markTodayAsTaken() {
        markActionAsTaken(on: today)
        syncTodayTakenToAppGroup()
        AppBlockingManager.shared.removeBlocking()
        scheduleNotificationResync()
    }

    func unmarkTodayAsTaken() {
        unmarkActionAsTaken(on: today)
        reconcileBlocking()
        scheduleNotificationResync()
    }

    /// The time app blocking's daily schedule starts at: the next reminder's.
    var blockingScheduleTime: ReminderTimeChange.Time {
        reminderClock.nextTime(after: PillieClock.now)
    }

    /// What app blocking needs to know about the routine right now.
    var blockingRoutine: AppBlockingManager.RoutineState {
        AppBlockingManager.RoutineState(
            isTodayHandled: isTodayHandled,
            liveDay: today,
            liveDayReminder: reminderClock.time(on: today),
            scheduleTime: blockingScheduleTime,
            method: pack.method,
            blockingSchedule: blockingScheduleMirror
        )
    }

    func syncTodayTakenToAppGroup() {
        ScreenTimeSharedState.setTodayTaken(isTodayHandled, day: today)
        let scheduleTime = blockingScheduleTime
        ScreenTimeSharedState.setReminderTime(hour: scheduleTime.hour, minute: scheduleTime.minute)
        ScreenTimeSharedState.setBlockingScheduleMirror(blockingScheduleMirror)
    }

    /// Shields go up only after today's reminder with its dose still due, and only
    /// while blocking is switched on. Every in-app shield decision goes through here.
    func reconcileBlocking() {
        syncTodayTakenToAppGroup()
        AppBlockingManager.shared.reconcileBlockingState(routine: blockingRoutine)
    }

    /// Schedule mutations cannot wait for the debounced notification rebuild:
    /// the app may suspend before it writes the extension mirror, and an already-
    /// active shield must be cleared immediately when today becomes a no-action day.
    private func reconcileBlockingAfterScheduleChange() {
        SubscriptionManager.shared.updateActiveDaySchedule(pack: activePack)
        reconcileBlocking()
    }

    func markActionAsTaken(on date: Date) {
        markActionAsTaken(on: date, keeping: nil)
    }

    /// `earlier` is the check-in this log puts back after its record was rebuilt, so the
    /// day keeps the time it was really checked in.
    private func markActionAsTaken(on date: Date, keeping earlier: DoseCheckIn?) {
        let day = startOfDaySafe(date)
        guard let snapshot = scheduleSnapshot(for: day),
              let due = snapshot.dueAction else { return }
        let targetPack = snapshot.pack
        let liveDay = today
        let isToday = Calendar.current.isDate(day, inSameDayAs: liveDay)
        let wasTodayTaken = isTodayTaken
        defer { noteTodayTakenChange(from: wasTodayTaken) }
        let checkIn = earlier ?? makeCheckIn(on: day)

        upsertDayRecord(
            in: targetPack,
            day: day,
            status: .taken,
            actionType: due.type,
            takenAt: isToday ? checkIn.at : nil,
            checkIn: checkIn
        )

        pinRingInsertionAnchorIfNeeded(for: targetPack)

        // Auto-start a new cycle when the ring is reinserted after
        // the 7-day ring-free interval.
        if due.type == .ringReinsert {
            startNewPack(on: day)
            // Mark new cycle's day 1 (ringInsert) as taken
            let newDay = startOfDaySafe(date)
            if let newSnapshot = scheduleSnapshot(for: newDay),
               newSnapshot.dueAction?.type == .ringInsert {
                let newPack = newSnapshot.pack
                newPack.ringInsertionDate = newDay
                upsertDayRecord(
                    in: newPack,
                    day: newDay,
                    status: .taken,
                    actionType: .ringReinsert,
                    checkIn: checkIn
                )
            }
        }

        // Sync app group state when marking today
        if isToday {
            syncTodayTakenToAppGroup()
            AppBlockingManager.shared.removeBlocking()
        }
    }

    /// Rewrites a past day's record from the History correction sheet.
    ///
    /// `.breakDay` on a due day is a user-declared skip: it keeps the due
    /// action type but is excluded from adherence and does not break a streak.
    /// `.unlogged` writes an explicit `.missed` record so the day reads as
    /// missed even where the schedule fallback would be `.noData`.
    @discardableResult
    func correctPastDay(on date: Date, to outcome: DayCorrectionOutcome) -> Bool {
        let day = startOfDaySafe(date)
        guard day < today else { return false }
        guard let snapshot = scheduleSnapshot(for: day),
              let options = DayCorrectionPolicy.options(for: snapshot, relation: .past),
              options.allows(outcome),
              let due = snapshot.dueAction else {
            return false
        }

        let targetPack = snapshot.pack

        // Every outcome writes an explicit record, including `.unlogged`.
        // Deleting the record instead would let the snapshot fall back to
        // `.noData` on days before `appActivatedDate` (anyone who onboarded
        // mid-cycle) or in a past cycle-end gap, which renders blank and is
        // not editable again: a one-way door.
        let status: PillDay.Status = switch outcome {
        case .taken: .taken
        case .unlogged: .missed
        case .breakDay: .breakDay
        }
        upsertDayRecord(
            in: targetPack,
            day: day,
            status: status,
            actionType: due.type
        )
        // Taken contradicts "Missed it". Missed leaves either answer, and a break day reads none.
        if outcome == .taken,
           let record = dayRecord(forPackID: targetPack.id, epochDay: epochDay(for: day)),
           record.missedDoseAnswer == .saidMissed {
            record.missedDoseAnswer = .none
        }
        if outcome == .taken {
            pinRingInsertionAnchorIfNeeded(for: targetPack)
        }

        return true
    }

    /// Pin the ring insertion anchor on the first taken record so future
    /// cycle-day edits in Settings don't shift the removal date.
    ///
    /// Pinning moves `resolvedCycleAnchor` for a pack that started mid-cycle,
    /// which reshapes the active-day rhythm a legacy Reverse Trial walks, so
    /// the manager has to adopt the new snapshot in the same turn.
    private func pinRingInsertionAnchorIfNeeded(for targetPack: PillPack) {
        guard targetPack.method == .ring, targetPack.ringInsertionDate == nil else { return }
        targetPack.ringInsertionDate = targetPack.startDate
        SubscriptionManager.shared.updateActiveDaySchedule(pack: activePack)
    }

    func unmarkActionAsTaken(on date: Date) {
        let day = startOfDaySafe(date)
        let dayEpoch = epochDay(for: day)
        guard let snapshot = scheduleSnapshot(for: day) else { return }
        let targetPack = snapshot.pack
        let wasTodayTaken = isTodayTaken

        guard let existingDay = existingDayRecord(in: targetPack, day: day, epochDay: dayEpoch),
              existingDay.status == .taken else {
            return
        }

        // Revert the cycle a ring reinsert auto-started. A cycle the user started
        // herself logs `.ringInsert` and survives the undo.
        if existingDay.actionType == .ringReinsert,
           targetPack.packNumber > 1,
           Calendar.current.isDate(targetPack.startDate, inSameDayAs: day) {
            let previousPackNumber = targetPack.packNumber - 1
            if let previousPack = packs.first(where: { $0.packNumber == previousPackNumber }) {
                // Delete the auto-created pack
                modelContext.delete(targetPack)
                // Restore previous pack and unmark its ringReinsert
                previousPack.isCurrent = true
                if dayRecord(forPackID: previousPack.id, epochDay: dayEpoch)?.actionType == .ringReinsert {
                    deleteDayRecord(in: previousPack, day: day)
                }
                persist()
                packs = Self.fetchPacks(context: modelContext)
                rebuildReadIndexes()
                protocolChangeVersion &+= 1
                dayRecordsRevision &+= 1
                return
            }
        }

        deleteDayRecord(in: targetPack, day: day)
        noteTodayTakenChange(from: wasTodayTaken)
    }

    /// Home redraws on `protocolChangeVersion`. Every log and undo, from Home, a notification
    /// action or a schedule edit, bumps it here when today's taken state flips. A sugar pill is
    /// handled before it is logged, so the handled state can't be the signal.
    private func noteTodayTakenChange(from wasTodayTaken: Bool) {
        if isTodayTaken != wasTodayTaken {
            protocolChangeVersion &+= 1
        }
    }

    func dueAction(on date: Date) -> DoseScheduleAction? {
        scheduleSnapshot(for: date)?.dueAction
    }

    func statusForDate(_ date: Date) -> PillDay.Status? {
        scheduleSnapshot(for: date)?.status
    }

    func doseStanding(on day: Date) -> DoseStanding? {
        guard let snapshot = scheduleSnapshot(for: day), let status = snapshot.status else { return nil }
        return DoseStanding.resolve(
            action: snapshot.dueAction?.type,
            status: status,
            day: snapshot.date,
            packStartedAt: snapshot.pack.startedAt,
            now: PillieClock.now,
            reminder: reminderClock.reminder(on: snapshot.date),
            deadline: reminderClock.deadline(for: snapshot.date),
            grace: LateGrace.current
        )
    }

    // MARK: - Catch-up

    /// The missed patch or ring task whose catch-up window covers today, logged late or not.
    var catchUp: CatchUp? {
        guard !isRefillDue, let method = RoutineDialMethod(pack.method) else { return nil }
        let live = pack
        let cycleDay = live.elapsedCycleDays(on: today) + 1
        guard let taskDay = CatchUpWindow.taskDay(on: cycleDay, method: method),
              let date = Calendar.current.date(byAdding: .day, value: taskDay - cycleDay, to: today),
              let snapshot = scheduleSnapshot(for: date),
              snapshot.pack.id == live.id,
              snapshot.status == .missed,
              let action = snapshot.dueAction,
              action.type.enforcesAdherence else { return nil }
        return CatchUp(action: action, caughtUpAt: caughtUpAt(on: date))
    }

    /// The missed task Home's button can still log today.
    var openCatchUp: DoseScheduleAction? {
        guard let catchUp, catchUp.caughtUpAt == nil else { return nil }
        return catchUp.action
    }

    /// Whether the window's missed task was logged late during today's live day.
    var isCaughtUpToday: Bool {
        guard let caughtUpAt = catchUp?.caughtUpAt else { return false }
        return isOnLiveDay(caughtUpAt)
    }

    func caughtUpAt(on date: Date) -> Date? {
        let day = startOfDaySafe(date)
        guard let snapshot = scheduleSnapshot(for: day) else { return nil }
        return dayRecord(forPackID: snapshot.pack.id, epochDay: epochDay(for: day))?.caughtUpAt
    }

    func takenAt(on date: Date) -> Date? {
        let day = startOfDaySafe(date)
        guard let snapshot = scheduleSnapshot(for: day) else { return nil }
        return dayRecord(forPackID: snapshot.pack.id, epochDay: epochDay(for: day))?.takenAt
    }

    // MARK: - Missed dose answers

    /// What she answered about `date`'s dose. `.none` on a day that cannot hold an answer.
    func missedDoseAnswer(on date: Date) -> MissedDoseAnswer {
        guard let snapshot = answerableSnapshot(on: date) else { return .none }
        return dayRecord(forPackID: snapshot.pack.id, epochDay: epochDay(for: snapshot.date))?.missedDoseAnswer ?? .none
    }

    /// Saves her answer on the day's record. Refused for a sugar pill, a break, a day before
    /// install, a day with nothing due and a day still ahead.
    @discardableResult
    func recordMissedDoseAnswer(_ answer: MissedDoseAnswer, on date: Date) -> Bool {
        guard let snapshot = answerableSnapshot(on: date), let due = snapshot.dueAction else { return false }
        let day = snapshot.date
        let dayEpoch = epochDay(for: day)
        if let record = existingDayRecord(in: snapshot.pack, day: day, epochDay: dayEpoch) {
            record.missedDoseAnswer = answer
        } else {
            guard answer != .none else { return true }
            // `.upcoming` pins nothing: the schedule still decides the day's status.
            let record = PillDay(date: day, status: .upcoming, actionType: due.type, pack: snapshot.pack)
            record.missedDoseAnswer = answer
            modelContext.insert(record)
            index(dayRecord: record, forPackID: snapshot.pack.id, epochDay: dayEpoch)
        }
        noteDayRecordChange(packID: snapshot.pack.id, epochDay: dayEpoch)
        return true
    }

    /// `date`'s check-in and the reminder it answered. Nil with no check-in, after a
    /// History correction, and on a day from before ENG-313.
    func checkIn(on date: Date) -> DoseCheckIn? {
        let day = startOfDaySafe(date)
        guard let snapshot = scheduleSnapshot(for: day) else { return nil }
        return dayRecord(forPackID: snapshot.pack.id, epochDay: epochDay(for: day))?.checkIn
    }

    /// How late `date`'s check-in came. Nil when unknown: no check-in, a History correction,
    /// or a day from before ENG-313. Unknown is never on time and never late.
    func checkInLateness(on date: Date) -> CheckInLateness? {
        checkIn(on: date)?.lateness
    }

    /// When `date`'s dose was checked in, on its own day or later. Nil for a day never checked
    /// in and for one only fixed in History, setup or a cycle-day edit, which leave no time.
    func checkedInAt(on date: Date) -> Date? {
        let day = startOfDaySafe(date)
        guard let snapshot = scheduleSnapshot(for: day),
              let record = dayRecord(forPackID: snapshot.pack.id, epochDay: epochDay(for: day)) else { return nil }
        return record.checkIn?.at ?? record.takenAt
    }

    /// Whether anything was written for `date`. A pill day with no check-in reads missed from
    /// the schedule with no record; a missed record is a History correction.
    func hasDayRecord(on date: Date) -> Bool {
        let day = startOfDaySafe(date)
        guard let snapshot = scheduleSnapshot(for: day) else { return false }
        return dayRecord(forPackID: snapshot.pack.id, epochDay: epochDay(for: day)) != nil
    }

    #if DEBUG
    /// QA only: forget what `date` holds, as if nothing had been logged that day.
    func forgetDayForTesting(_ date: Date) {
        let day = startOfDaySafe(date)
        guard let snapshot = scheduleSnapshot(for: day) else { return }
        deleteDayRecord(in: snapshot.pack, day: day)
        noteDayRecordChange(packID: snapshot.pack.id, epochDay: epochDay(for: day))
    }
    #endif

    /// "Yes, on Monday" on a patch or ring task she never checked in (`CycleTaskQuestionRules`).
    /// The task is done on the day it was due, so the wear days after it stop reading as
    /// lapsed and count for the streak again, and a new patch or ring begins its cycle there
    /// instead of on the day she answered. Refused for a day ahead and for a method with no
    /// cycle tasks. Called by the Home ticket, not from here.
    @discardableResult
    func confirmCycleTaskDone(on dueDay: Date) -> Bool {
        let day = startOfDaySafe(dueDay)
        guard day <= today, let live = activePack, RoutineDialMethod(live.method) != nil,
              DoseScheduleEngine.dueAction(on: day, pack: live)?.type.enforcesAdherence == true else { return false }
        // Past this pack's end the schedule only wraps as a prediction: the day she names is
        // the next cycle's first, so that cycle starts on it before the task is logged.
        if live.elapsedCycleDays(on: day) >= live.cycleLength {
            startNewPack(on: day)
        }
        markActionAsTaken(on: day)
        guard statusForDate(day) == .taken else { return false }
        recordMissedDoseAnswer(.saidTaken, on: day)
        return true
    }

    /// A hormone dose day up to today, on or after install, that is not a break.
    ///
    /// The day the next pack was due is answerable too (ENG-320). It sits past this pack's
    /// end, where the schedule only wraps as a prediction and the status reads `.noData`, so
    /// without this it could hold no answer about a pack that was never started.
    private func answerableSnapshot(on date: Date) -> PillScheduleSnapshot? {
        let day = startOfDaySafe(date)
        guard day <= today,
              appActivatedDate.map({ day >= startOfDaySafe($0, fallback: day) }) ?? true,
              let snapshot = scheduleSnapshot(for: day),
              snapshot.dueAction?.type.enforcesAdherence == true,
              let status = snapshot.status, status != .breakDay,
              status != .noData
                || isNewCycleDueDay(day, in: snapshot.pack)
                || snapshot.pack.nextPackDueDay() == day else { return nil }
        return snapshot
    }

    /// The day after the active cycle's last. Nothing was genuinely due on it, so the schedule
    /// reads `.noData`, but the new patch or ring was due on it and her answer belongs there.
    private func isNewCycleDueDay(_ day: Date, in pack: PillPack) -> Bool {
        pack.id == activePack?.id && pack.elapsedCycleDays(on: day, calendar: .current) == pack.cycleLength
    }

    func isOnLiveDay(_ instant: Date) -> Bool {
        reminderClock.liveDay(at: instant) == today
    }

    /// Logs the missed task late. The day keeps `.missed`, written explicitly, so streak and adherence still count the miss.
    func logCatchUp() {
        guard let action = openCatchUp else { return }
        let checkIn = makeCheckIn(on: action.date)
        upsertDayRecord(
            in: pack,
            day: action.date,
            status: .missed,
            actionType: action.type,
            caughtUpAt: checkIn.at,
            checkIn: checkIn
        )
        protocolChangeVersion &+= 1
    }

    /// What Home's button logs: the live day's due action, else the open catch-up.
    enum TodayLog: Equatable {
        case due(DoseScheduleAction)
        case catchUp(DoseScheduleAction)

        var action: DoseScheduleAction {
            switch self {
            case .due(let action), .catchUp(let action): action
            }
        }
    }

    var todayLog: TodayLog? {
        if let action = todayDueAction { return .due(action) }
        return openCatchUp.map(TodayLog.catchUp)
    }

    /// Logs what Home showed, even when the shake outlasts the live day it began on:
    /// a due dose whose window closed mid-shake still logs as taken, never the next
    /// day's. A catch-up logs only while it is still open.
    @discardableResult
    func complete(_ shown: TodayLog) -> Bool {
        let calendar = Calendar.current
        switch shown {
        case .due(let action):
            if calendar.isDate(action.date, inSameDayAs: today) {
                markTodayAsTaken()
                return true
            }
            guard let windowJustClosed = calendar.date(byAdding: .day, value: -1, to: today),
                  calendar.isDate(action.date, inSameDayAs: windowJustClosed) else { return false }
            markActionAsTaken(on: action.date)
            reconcileBlocking()
            scheduleNotificationResync()
            return true
        case .catchUp(let action):
            guard let open = openCatchUp, calendar.isDate(open.date, inSameDayAs: action.date) else { return false }
            logCatchUp()
            return true
        }
    }

    func undoCatchUp() {
        guard let catchUp, catchUp.caughtUpAt != nil else { return }
        upsertDayRecord(in: pack, day: catchUp.action.date, status: .missed, actionType: catchUp.action.type)
        protocolChangeVersion &+= 1
    }

    func actionTypeForDate(_ date: Date) -> PillDay.ActionType? {
        scheduleSnapshot(for: date)?.actionType
    }

    func monthAdherence(for month: Date) -> (completed: Int, due: Int, percentage: Int) {
        let signpostID = OSSignpostID(log: Self.perfLog)
        os_signpost(.begin, log: Self.perfLog, name: "monthAdherence", signpostID: signpostID)
        defer { os_signpost(.end, log: Self.perfLog, name: "monthAdherence", signpostID: signpostID) }

        let calendar = Calendar.current
        let cutoff = today
        let monthStartComponents = calendar.dateComponents([.year, .month], from: month)
        guard let monthStart = calendar.date(from: monthStartComponents),
              let dayRange = calendar.range(of: .day, in: .month, for: monthStart) else {
            return (0, 0, 0)
        }

        let snapshots = monthSnapshots(for: month)
        var completed = 0
        var due = 0

        for day in dayRange {
            guard let date = calendar.date(byAdding: .day, value: day - 1, to: monthStart),
                  date <= cutoff,
                  let snapshot = snapshots[day] else {
                continue
            }

            // The open live day is undecided until the next reminder, so it is not a miss yet.
            if snapshot.status == .noData || snapshot.status == .upcoming { continue }
            if snapshot.countsTowardAdherence {
                due += 1
                if snapshot.status == .taken {
                    completed += 1
                }
            }
        }

        let percentage = due > 0 ? min(100, (completed * 100) / due) : 0
        return (completed, due, percentage)
    }

    @discardableResult
    func startNewProtocol(
        method: ContraceptiveMethod,
        regimen: PillPack.PillRegimenPreset,
        customRegimen: PackRegimen?,
        cycleDay: Int,
        preserveHistory: Bool,
        cycleDayWasExplicitlyConfirmedForMethodSwitch: Bool = true,
        anchorDay: Date? = nil
    ) -> Bool {
        let normalizedCycleLength = cycleLengthFor(
            method: method,
            regimen: regimen,
            customRegimen: customRegimen
        )
        let safeCycleDay = max(1, min(cycleDay, normalizedCycleLength))
        let previousMethod = activePack?.method ?? pack.method
        let methodChanged = previousMethod != method
        if preserveHistory && methodChanged && !cycleDayWasExplicitlyConfirmedForMethodSwitch {
            return false
        }
        let useTodayAsStartDate = preserveHistory && methodChanged
        reminderTimeChange = nil
        let anchor = anchorDay.map { startOfDaySafe($0) } ?? liveDoseDay
        let carry = methodChanged ? nil : streakCarry(before: anchor)
        let startDate: Date = {
            if useTodayAsStartDate {
                return anchor
            }
            return Calendar.current.date(byAdding: .day, value: -(safeCycleDay - 1), to: anchor) ?? anchor
        }()
        let cycleDayAnchorIndex = useTodayAsStartDate ? (safeCycleDay - 1) : 0

        if preserveHistory {
            for existing in packs where existing.isCurrent {
                existing.isCurrent = false
            }
            let nextPackNumber = (packs.map(\.packNumber).max() ?? 0) + 1
            let nextPack = PillPack(
                method: method,
                pillRegimen: method == .pill ? regimen : .twentyOneSeven,
                customRegimen: customRegimen,
                startDate: startDate,
                cycleDayAnchorIndex: cycleDayAnchorIndex,
                packNumber: nextPackNumber
            )
            nextPack.markStarted(at: PillieClock.now, firstLiveDay: anchor)
            modelContext.insert(nextPack)

            // Same-method restart mid-cycle: the back-dated startDate makes this
            // pack own the overlapped days, hiding the old pack's records. Backfill
            // them as taken (mirroring the mid-cycle onboarding assumption) so they
            // don't surface as missed, and keep the streak honest.
            if !useTodayAsStartDate && safeCycleDay > 1 {
                backfillPriorDays(from: startDate, count: safeCycleDay - 1, pack: nextPack, calendar: Calendar.current)
                restartStreak(on: anchor, carrying: carry)
            }
        } else if let activePack {
            activePack.method = method
            activePack.setPillRegimen(method == .pill ? regimen : .twentyOneSeven, customRegimen: customRegimen)
            activePack.startDate = startDate
            activePack.markStarted(at: PillieClock.now, firstLiveDay: anchor)
            activePack.scheduledStartDay = nil
            activePack.ringInsertionDate = nil
            activePack.cycleDayAnchorIndex = PillPack.normalizedCycleDayAnchorIndex(
                cycleDayAnchorIndex,
                cycleLength: activePack.cycleLength
            )
            activePack.isCurrent = true
            for existing in packs where existing.id != activePack.id {
                existing.isCurrent = false
            }

            for day in Array(activePack.days) {
                modelContext.delete(day)
            }
            backfillPriorDays(from: startDate, count: safeCycleDay - 1, pack: activePack, calendar: Calendar.current)
            restartStreak(on: anchor, carrying: carry)
            appActivatedDate = liveDoseDay
        } else {
            let nextPackNumber = (packs.map(\.packNumber).max() ?? 0) + 1
            let nextPack = PillPack(
                method: method,
                pillRegimen: method == .pill ? regimen : .twentyOneSeven,
                customRegimen: customRegimen,
                startDate: startDate,
                cycleDayAnchorIndex: cycleDayAnchorIndex,
                packNumber: nextPackNumber
            )
            nextPack.markStarted(at: PillieClock.now, firstLiveDay: anchor)
            modelContext.insert(nextPack)

            backfillPriorDays(from: startDate, count: safeCycleDay - 1, pack: nextPack, calendar: Calendar.current)
            restartStreak(on: anchor, carrying: carry)
            appActivatedDate = liveDoseDay
        }

        contraceptiveMethod = method
        persist()
        refreshPacks()
        if methodChanged {
            protocolChangeVersion &+= 1
        }
        reconcileBlockingAfterScheduleChange()
        NotificationManager.shared.requestReschedule(from: self, reason: "protocol-change")
        return true
    }

    // MARK: - Full Reset (Contraception Type Change)

    /// Deletes all existing data and starts fresh, as if the user just onboarded.
    /// Marks prior active days in the current cycle as taken. `anchorDay` is the
    /// day that becomes `cycleDay`; see `anchorDay(for:)`.
    func resetAndStartFresh(
        method: ContraceptiveMethod,
        regimen: PillPack.PillRegimenPreset,
        customRegimen: PackRegimen?,
        cycleDay: Int,
        anchorDay: Date
    ) {
        let calendar = Calendar.current
        let normalizedCycleLength = cycleLengthFor(
            method: method,
            regimen: regimen,
            customRegimen: customRegimen
        )
        let safeCycleDay = max(1, min(cycleDay, normalizedCycleLength))
        let methodChanged = method != (activePack?.method ?? contraceptiveMethod)
        // A new pack type or pill number keeps her streak; a new method starts one.
        let carry = methodChanged ? nil : streakCarry(before: anchorDay)
        reminderTimeChange = nil

        // 1. Delete all existing records
        try? modelContext.delete(model: PillDay.self)
        try? modelContext.delete(model: PillPack.self)

        // 2. Compute startDate so the anchor day aligns with safeCycleDay
        let anchor = startOfDaySafe(anchorDay)
        let startDate = calendar.date(byAdding: .day, value: -(safeCycleDay - 1), to: anchor) ?? anchor

        // 3. Create a fresh pack
        let freshPack = PillPack(
            method: method,
            pillRegimen: method == .pill ? regimen : .twentyOneSeven,
            customRegimen: customRegimen,
            startDate: startDate,
            cycleDayAnchorIndex: 0,
            packNumber: 1
        )
        freshPack.markStarted(at: PillieClock.now, firstLiveDay: anchor)
        modelContext.insert(freshPack)

        // 4. Backfill current cycle days before today (days 1 through safeCycleDay-1)
        //    Prior action days → .taken; break days → .breakDay. Nothing is .missed.
        //    They sit before `firstLiveDay`, so History draws them in the pale
        //    before-Pillie green, not as check-ins. The streak walk stops at the
        //    anchor and goes on with the run carried from before the change.
        backfillPriorDays(from: startDate, count: safeCycleDay - 1, pack: freshPack, calendar: calendar)
        restartStreak(on: anchor, carrying: carry)

        // 5. Dates before the backfill read as .noData (not .missed). Explicit
        //    PillDay records created above take precedence in the snapshot engine.
        appActivatedDate = methodChanged ? anchor : liveDoseDay

        // 6. Persist and rebuild
        contraceptiveMethod = method
        persist()
        packs = Self.fetchPacks(context: modelContext)
        rebuildReadIndexes()
        protocolChangeVersion &+= 1
        reconcileBlockingAfterScheduleChange()
        NotificationManager.shared.requestReschedule(from: self, reason: "full-reset")
    }

    // MARK: - Backfill Helpers

    /// Creates PillDay records for prior cycle days. Action days are treated as
    /// completed while break days remain neutral because nothing was due.
    /// Handles pill, patch, and ring methods with correct action types.
    private func backfillPriorDays(from startDate: Date, count: Int, pack: PillPack, calendar: Calendar = .current) {
        guard count > 0 else { return }
        for offset in 0..<count {
            guard let date = calendar.date(byAdding: .day, value: offset, to: startDate) else { continue }
            let actionType: PillDay.ActionType
            if pack.method == .ring, pack.ringInsertionDate != nil {
                let ringDayInCycle = offset + 1
                switch ringDayInCycle {
                case 1:       actionType = .ringInsert
                case 2...21:  actionType = .ringActive
                case 22:      actionType = .ringRemove
                case 23...28: actionType = .ringBreak
                default:      actionType = .ringActive
                }
            } else {
                actionType = DoseScheduleEngine.dueAction(on: date, pack: pack, calendar: calendar)?.type
                    ?? fallbackActionType(for: pack, on: date, calendar: calendar)
            }
            let status: PillDay.Status = actionType.isBreakType ? .breakDay : .taken
            let record = PillDay(date: date, status: status, actionType: actionType, pack: pack)
            modelContext.insert(record)
        }
    }

    private func fallbackActionType(for pack: PillPack, on date: Date, calendar: Calendar = .current) -> PillDay.ActionType {
        let dayIndex = pack.cycleDayIndex(on: date, calendar: calendar)
        let isBreak = pack.isBreakDay(dayIndex: dayIndex)
        switch pack.method {
        case .pill:   return isBreak ? .pillBreak : .pillActive
        case .patch:  return isBreak ? .patchBreak : .patchActive
        case .ring:   return isBreak ? .ringBreak : .ringActive
        }
    }

    // MARK: - Update Cycle Day (Backfill Taken)

    /// Makes the day the editor shows, `today`, cycle day `newCycleDay` and backfills
    /// prior action days as taken. Break days stay neutral and nothing is missed.
    /// Saving the day already shown changes nothing. A finished pack keeps its
    /// history: the adjusted cycle becomes the next pack.
    func updateCycleDay(_ newCycleDay: Int) {
        guard let currentPack = activePack else { return }
        let calendar = Calendar.current
        let liveDay = today
        let safeCycleDay = max(1, min(newCycleDay, max(1, currentPack.cycleLength)))
        let packIsFinished = isRefillDue
        guard packIsFinished || safeCycleDay != currentDayIndex + 1 else { return }

        // Remember whether today was already logged so a cycle-day adjustment
        // doesn't silently undo the day's check-in.
        let hadTakenToday = isTodayTaken
        let todaysCheckIn = checkIn(on: liveDay)
        let carry = streakCarry(before: liveDay)

        // 1. Adjust the pack so today = safeCycleDay.
        //    All methods (pill, patch, ring) recompute startDate so the
        //    schedule engine anchors correctly and backfilled action types
        //    match the user's chosen cycle day.
        let newStartDate = calendar.date(byAdding: .day, value: -(safeCycleDay - 1), to: liveDay) ?? liveDay
        let adjustedPack = packIsFinished
            ? insertNewPack(startingOn: newStartDate, after: currentPack)
            : currentPack
        adjustedPack.startDate = newStartDate
        adjustedPack.cycleDayAnchorIndex = 0

        // Ring: update pinned insertion date to match the new cycle day anchor.
        if adjustedPack.method == .ring, adjustedPack.ringInsertionDate != nil {
            adjustedPack.ringInsertionDate = newStartDate
        }

        // 2. Delete all existing PillDay records for this pack
        for day in Array(adjustedPack.days) {
            modelContext.delete(day)
        }

        // 3. Backfill days 1 through (safeCycleDay - 1). Action days are .taken;
        //    break days are .breakDay, and no day is marked .missed.
        backfillPriorDays(from: newStartDate, count: safeCycleDay - 1, pack: adjustedPack, calendar: calendar)

        // 4. Count from today so the backfilled records don't inflate the streak; the run before it carries over.
        restartStreak(on: liveDay, carrying: carry)

        // 5. Persist and rebuild
        persist()
        refreshPacks()

        // 6. Re-log today if it was already checked in before the adjustment and the
        //    reshaped schedule still expects a user action today.
        if hadTakenToday,
           let snapshot = scheduleSnapshot(for: liveDay),
           snapshot.dueAction?.type.requiresUserAction == true {
            markActionAsTaken(on: liveDay, keeping: todaysCheckIn)
            persist()
        }

        protocolChangeVersion &+= 1
        reconcileBlockingAfterScheduleChange()
        NotificationManager.shared.requestReschedule(from: self, reason: "cycle-day-update")
    }

    func startNewPack() {
        reminderTimeChange = nil
        startNewPack(on: newPackStartDay())
    }

    /// The first check-in logged past the finished pack's end, when its reminders
    /// kept coming and she started the new pack without telling Pillie. Otherwise
    /// the calendar day, the pill the next reminder is for, as `anchorDay(for:)`
    /// places a pill she hasn't logged.
    private func newPackStartDay() -> Date {
        let calendarDay = anchorDay(for: nil)
        guard let currentPack = activePack else { return calendarDay }
        let firstCheckIn = currentPack.days
            .filter { $0.status == .taken && currentPack.elapsedCycleDays(on: $0.date) >= currentPack.cycleLength }
            .map { startOfDaySafe($0.date) }
            .min()
        guard let firstCheckIn,
              let packEnd = Calendar.current.date(byAdding: .day, value: currentPack.cycleLength, to: firstCheckIn),
              packEnd > today else { return calendarDay }
        return firstCheckIn
    }

    /// Starts the next pack on `startDay`, which may be a past day: the new pack keeps the day
    /// it was due, so a pack started late reads late (ENG-313).
    func startNewPack(on startDay: Date) {
        guard let currentPack = activePack else { return }
        insertNewPack(startingOn: startDay, after: currentPack)

        // Persist, rebuild caches, trigger UI refresh + notification reschedule
        persist()
        packs = Self.fetchPacks(context: modelContext)
        rebuildReadIndexes()
        protocolChangeVersion &+= 1
        reconcileBlockingAfterScheduleChange()
        NotificationManager.shared.requestReschedule(from: self, reason: "refill-new-pack")
    }

    @discardableResult
    private func insertNewPack(startingOn startDay: Date, after currentPack: PillPack) -> PillPack {
        for existing in packs where existing.isCurrent {
            existing.isCurrent = false
        }

        let nextPackNumber = (packs.map(\.packNumber).max() ?? 0) + 1
        let newPack = PillPack(
            method: currentPack.method,
            pillRegimen: currentPack.method == .pill ? currentPack.pillRegimen : .twentyOneSeven,
            customRegimen: currentPack.regimen,
            startDate: startDay,
            cycleDayAnchorIndex: 0,
            packNumber: nextPackNumber
        )
        newPack.markStarted(at: PillieClock.now, firstLiveDay: startDay)
        newPack.scheduledStartDay = currentPack.nextPackDueDay()
        modelContext.insert(newPack)

        // The new pack owns every day from startDay, so check-ins already logged
        // there move with it instead of hiding behind it.
        for record in Array(currentPack.days) where startOfDaySafe(record.date) >= startDay {
            record.pack = newPack
            if let due = DoseScheduleEngine.dueAction(on: record.date, pack: newPack) {
                record.actionType = due.type
            }
        }
        return newPack
    }

    // MARK: - Init

    init(modelContext: ModelContext) {
        self.modelContext = modelContext
        let defaults = UserDefaults.standard

        let loadedPacks = Self.fetchPacks(context: modelContext)
        var resolvedPacks: [PillPack] = loadedPacks
        if resolvedPacks.isEmpty {
            let defaultPack = PillPack(
                method: .pill,
                pillRegimen: .twentyOneSeven,
                startDate: PillieClock.today,
                packNumber: 1
            )
            modelContext.insert(defaultPack)
            try? modelContext.save()
            resolvedPacks = [defaultPack]
        }

        // The phone changed time zone while Pillie was closed. The reminder keeps its
        // moment, and the stored days move with it.
        let storedReminder = ReminderTimeChange.Time(
            hour: defaults.object(forKey: Self.reminderHourKey) as? Int ?? 8,
            minute: defaults.object(forKey: Self.reminderMinuteKey) as? Int ?? 0
        )
        let travel = ReminderTravel.moving(
            storedReminder,
            from: defaults.string(forKey: Self.storedDaysTimeZoneKey),
            at: PillieClock.now
        )
        let loadedReminder = travel?.time(storedReminder) ?? storedReminder
        if let travel {
            Self.moveStoredDays(context: modelContext, packs: resolvedPacks, by: travel)
            defaults.set(loadedReminder.hour, forKey: Self.reminderHourKey)
            defaults.set(loadedReminder.minute, forKey: Self.reminderMinuteKey)
        }
        Self.sanitizePersistedDataIfNeeded(context: modelContext, packs: resolvedPacks)
        resolvedPacks = Self.fetchPacks(context: modelContext)

        if !resolvedPacks.contains(where: { $0.isCurrent }),
           let last = resolvedPacks.sorted(by: { $0.packNumber < $1.packNumber }).last {
            last.isCurrent = true
            try? modelContext.save()
        }

        self.packs = resolvedPacks

        // Load settings from UserDefaults
        self.reminderHour = loadedReminder.hour
        self.reminderMinute = loadedReminder.minute
        let storedChange = defaults.data(forKey: Self.reminderTimeChangeKey)
            .flatMap { try? JSONDecoder().decode(ReminderTimeChange.self, from: $0) }
        self.reminderTimeChange = travel.flatMap { travel in storedChange?.moved(by: travel) } ?? storedChange
        let storedNotice = defaults.data(forKey: Self.reminderTravelNoticeKey)
            .flatMap { try? JSONDecoder().decode(ReminderTravelNotice.self, from: $0) }
        self.reminderTravelNotice = travel.map { travel in
            ReminderTravelNotice.after(
                travel, from: storedReminder, to: loadedReminder, pending: storedNotice, at: PillieClock.now
            )
        } ?? storedNotice
        let followUpDefaults: FollowUpDefaults = defaults.bool(forKey: Self.calmFollowUpDefaultsKey) ? .calm : .legacy
        self.followUpDefaults = followUpDefaults
        self.autoReminderIntervalMinutes = Self.normalizedAutoReminderInterval(
            defaults.object(forKey: Self.autoReminderIntervalKey) as? Int ?? followUpDefaults.intervalMinutes
        )
        self.autoReminderRetryLimit = Self.normalizedAutoReminderRetryLimit(
            defaults.object(forKey: Self.autoReminderRetryLimitKey) as? Int ?? followUpDefaults.retryLimit
        )
        // Only a save writes the retry limit, so a stored one means the user
        // picked it before this flag existed.
        self.autoRemindersConfigured = defaults.object(forKey: Self.autoRemindersConfiguredKey) as? Bool
            ?? (defaults.object(forKey: Self.autoReminderRetryLimitKey) != nil)
        self.refillReminderThresholdDays = Self.normalizedRefillReminderThreshold(
            defaults.object(forKey: Self.refillReminderThresholdDaysKey) as? Int ?? 5
        )
        self.patchRestockReminderThresholdPatches = Self.normalizedPatchRestockReminderThreshold(
            defaults.object(forKey: Self.patchRestockReminderThresholdPatchesKey) as? Int ?? 1
        )

        // Default ON: the Cycle Transition Notice is a free clarity aid (#123).
        self.cycleTransitionNoticeEnabled = defaults.object(forKey: Self.cycleTransitionNoticeEnabledKey) as? Bool ?? true
        self.supplyReminderEnabled = defaults.object(forKey: Self.supplyReminderEnabledKey) as? Bool ?? true
        self.newPackNudge = defaults.data(forKey: Self.newPackNudgeKey)
            .flatMap { try? JSONDecoder().decode(ReminderSchedulePlanner.NewPackNudge.self, from: $0) }
            ?? ReminderSchedulePlanner.NewPackNudge()

        self.customDueReminderTitle = defaults.string(forKey: Self.customDueReminderTitleKey) ?? ""
        self.customDueReminderBody = defaults.string(forKey: Self.customDueReminderBodyKey) ?? ""
        self.customRetryReminderTitle = defaults.string(forKey: Self.customRetryReminderTitleKey) ?? ""
        self.customRetryReminderBody = defaults.string(forKey: Self.customRetryReminderBodyKey) ?? ""
        self.reminderSound = defaults.data(forKey: Self.reminderSoundKey)
            .flatMap { try? JSONDecoder().decode(ReminderSoundSettings.self, from: $0) }
            ?? ReminderSoundSettings()

        // Default off: set once a user answers the Review Prompt's Sentiment Gate (#133).
        self.reviewPromptPermanentlySuppressed = defaults.bool(forKey: Self.reviewPromptPermanentlySuppressedKey)
        // Home Review Prompt soft-dismiss lifecycle (#132) — default "never dismissed".
        if let storedReviewDismissal = defaults.object(forKey: Self.reviewPromptLastSoftDismissalKey) as? Date,
           Self.isValidPersistedDate(storedReviewDismissal) {
            self.reviewPromptLastSoftDismissal = storedReviewDismissal
        } else {
            self.reviewPromptLastSoftDismissal = nil
        }
        self.reviewPromptSoftDismissalCount = defaults.object(forKey: Self.reviewPromptSoftDismissalCountKey) as? Int ?? 0

        let defaultMethod = resolvedPacks
            .sorted(by: { $0.packNumber < $1.packNumber })
            .last(where: { $0.isCurrent })?.method ?? .pill
        if let raw = defaults.string(forKey: Self.contraceptiveMethodKey),
           let method = ContraceptiveMethod(rawValue: raw) {
            self.contraceptiveMethod = method
        } else {
            self.contraceptiveMethod = defaultMethod
        }

        if let storedActivation = defaults.object(forKey: Self.appActivatedDateKey) as? Date,
           Self.isValidPersistedDate(storedActivation) {
            self.appActivatedDate = travel?.day(of: storedActivation) ?? Calendar.current.startOfDay(for: storedActivation)
        } else {
            self.appActivatedDate = nil
            defaults.removeObject(forKey: Self.appActivatedDateKey)
        }

        if let storedStreakReset = defaults.object(forKey: Self.streakResetDateKey) as? Date,
           Self.isValidPersistedDate(storedStreakReset) {
            self.streakResetDate = travel?.day(of: storedStreakReset) ?? Calendar.current.startOfDay(for: storedStreakReset)
        } else {
            self.streakResetDate = nil
            defaults.removeObject(forKey: Self.streakResetDateKey)
        }
        self.streakCarry = (defaults.data(forKey: Self.streakCarryKey)).flatMap { try? JSONDecoder().decode(StreakCarry.self, from: $0) }
        // So the first streak read here (StreakChangeReport, notification scheduling)
        // already bridges what the saved garden covered.
        self.canCoveredDays = GardenSwitch.isOn ? GardenStore.savedCoveredDays(defaults: defaults) : []

        if let rawPainPoints = defaults.stringArray(forKey: Self.painPointsKey) {
            self.painPoints = Set(rawPainPoints.compactMap { PainPoint(rawValue: $0) })
        } else {
            self.painPoints = []
        }

        if let goalRaw = defaults.string(forKey: Self.personalGoalKey) {
            self.personalGoal = PersonalGoal(rawValue: goalRaw)
        } else {
            self.personalGoal = nil
        }
        if let freqRaw = defaults.string(forKey: Self.missFrequencyKey) {
            self.missFrequency = MissFrequency(rawValue: freqRaw)
        } else {
            self.missFrequency = nil
        }
        if let sourceRaw = defaults.string(forKey: Self.acquisitionSourceKey) {
            self.acquisitionSource = AcquisitionSource(rawValue: sourceRaw)
        } else {
            self.acquisitionSource = nil
        }

        rebuildReadIndexes()

        dayContextObservers.append(
            NotificationCenter.default.addObserver(
                forName: UIApplication.significantTimeChangeNotification, object: nil, queue: .main
            ) { [weak self] _ in
                self?.refreshDayContext(force: true)
            }
        )
        dayContextObservers.append(
            NotificationCenter.default.addObserver(
                forName: .NSCalendarDayChanged, object: nil, queue: .main
            ) { [weak self] _ in
                self?.refreshDayContext(force: false)
            }
        )

        if travel != nil { saveTravelledState() }
        lastKnownTimeZone = Calendar.current.timeZone
        defaults.set(Calendar.current.timeZone.identifier, forKey: Self.storedDaysTimeZoneKey)
        refreshDayContext(force: true)
    }

    /// `init` sets these without their `didSet`, so after a time zone change at launch it
    /// writes them itself. Otherwise the next launch would read the days from before the trip
    /// in the new zone.
    private func saveTravelledState() {
        let defaults = UserDefaults.standard
        func save(_ value: (some Encodable)?, forKey key: String) {
            if let data = value.flatMap({ try? JSONEncoder().encode($0) }) {
                defaults.set(data, forKey: key)
            } else {
                defaults.removeObject(forKey: key)
            }
        }
        save(reminderTimeChange, forKey: Self.reminderTimeChangeKey)
        save(reminderTravelNotice, forKey: Self.reminderTravelNoticeKey)
        defaults.set(appActivatedDate, forKey: Self.appActivatedDateKey)
        defaults.set(streakResetDate, forKey: Self.streakResetDateKey)
    }

    deinit {
        doseWindowTimer?.invalidate()
        for observer in dayContextObservers {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    // MARK: - Day Rollover

    /// Drops the day-relative read model when the live day moved while the app
    /// stayed resident or suspended past a reminder.
    func refreshDayContextIfNeeded() {
        refreshDayContext(force: false)
    }

    private func refreshDayContext(force: Bool) {
        let timeZone = Calendar.current.timeZone
        let previousTimeZone = lastKnownTimeZone
        lastKnownTimeZone = timeZone
        let movedTimeZone = previousTimeZone.map { $0.identifier != timeZone.identifier } ?? false
        if movedTimeZone, let previousTimeZone {
            travel(from: previousTimeZone.identifier)
        }
        let wallClockDay = Calendar.current.startOfDay(for: PillieClock.now)
        if wallClockDay != civilDay { civilDay = wallClockDay }
        let liveDay = liveDoseDay
        guard force || movedTimeZone || liveDay != lastKnownLiveDay else { return }
        lastKnownLiveDay = liveDay
        invalidateAllSnapshotCaches()
        protocolChangeVersion &+= 1
        syncTodayTakenToAppGroup()
        scheduleDoseWindowRefresh(after: liveDay)
        // A foreground or a background refresh plans reminders again. A zone change while
        // Pillie stays open has neither, and its follow-ups keep the old zone's offset.
        if movedTimeZone {
            scheduleNotificationResync(reason: "time-zone-change")
        } else if blockingScheduleTime != reminderClock.time(on: liveDay) {
            // The day a reminder time change lands on has just opened at its own time.
            // App blocking's daily schedule moves on to the new time with the replan.
            scheduleNotificationResync(reason: "reminder-time-change-landed")
        }
    }

    /// A time zone change while Pillie stays resident. The reminder keeps its moment,
    /// and the stored days and the record index move to the dates it falls on here.
    private func travel(from identifier: String) {
        let left = ReminderTimeChange.Time(hour: reminderHour, minute: reminderMinute)
        guard let travel = ReminderTravel.moving(left, from: identifier, at: PillieClock.now) else { return }
        let here = travel.time(left)
        Self.moveStoredDays(context: modelContext, packs: packs, by: travel)
        appActivatedDate = appActivatedDate.map { travel.day(of: $0) }
        streakResetDate = streakResetDate.map { travel.day(of: $0) }
        reminderTimeChange = reminderTimeChange.map { $0.moved(by: travel) }
        UserDefaults.standard.set(Calendar.current.timeZone.identifier, forKey: Self.storedDaysTimeZoneKey)
        refreshPacks()
        reminderTravelNotice = ReminderTravelNotice.after(
            travel, from: left, to: here, pending: reminderTravelNotice, at: PillieClock.now
        )
        if here != left {
            reminderHour = here.hour
            reminderMinute = here.minute
        }
    }

    /// Every stored day is the midnight of its date in the zone it was written in.
    /// After a time zone change, moves each one to the midnight of the date its
    /// reminder falls on here.
    private static func moveStoredDays(context: ModelContext, packs: [PillPack], by travel: ReminderTravel) {
        let move = { (stored: Date) in travel.day(of: stored) }
        for pack in packs {
            pack.startDate = move(pack.startDate)
            pack.ringInsertionDate = pack.ringInsertionDate.map(move)
            pack.firstLiveDay = pack.firstLiveDay.map(move)
            pack.scheduledStartDay = pack.scheduledStartDay.map(move)
        }
        for day in (try? context.fetch(FetchDescriptor<PillDay>())) ?? [] {
            day.date = move(day.date)
        }
        try? context.save()
    }

    private func handleReminderTimeChange() {
        refreshDayContext(force: true)
    }

    /// A check-in for `day` now, measured from the day's reminder.
    private func makeCheckIn(on day: Date) -> DoseCheckIn {
        DoseCheckIn(at: PillieClock.now, reminder: reminderClock.reminder(on: day), timeZoneChanged: false)
    }

    private func scheduleDoseWindowRefresh(after liveDay: Date) {
        doseWindowTimer?.invalidate()
        doseWindowTimer = nil
        let now = PillieClock.now
        guard let next = doseWindowMoments(on: liveDay).first(where: { $0 > now }) else { return }
        doseWindowTimer = Timer.scheduledTimer(
            withTimeInterval: next.timeIntervalSince(now),
            repeats: false
        ) { [weak self] _ in
            guard let self else { return }
            refreshDayContext(force: false)
            // The grace ends inside the day, so the day itself did not change and
            // refreshDayContext stopped early. The cards still have to redraw (ENG-319).
            guard liveDoseDay == liveDay else { return }
            protocolChangeVersion &+= 1
            scheduleDoseWindowRefresh(after: liveDay)
        }
    }

    /// The moments `liveDay`'s card changes on its own. The dose goes late, then its
    /// window closes.
    private func doseWindowMoments(on liveDay: Date) -> [Date] {
        let grace = LateGrace.current
        let late = grace.hours > 0
            ? reminderClock.reminder(on: liveDay)?.addingTimeInterval(grace.interval)
            : nil
        return [late, reminderClock.deadline(for: liveDay)].compactMap { $0 }.sorted()
    }

    #if DEBUG
    /// A pinned QA clock jumps where the window timer cannot fire. Nothing about the day
    /// need have changed, so the cards are told to redraw and the timer takes its new moment.
    func debugClockDidMove() {
        refreshDayContext(force: false)
        protocolChangeVersion &+= 1
        scheduleDoseWindowRefresh(after: liveDoseDay)
    }
    #endif

    private func isDoseWindowOpen(for day: Date) -> Bool {
        reminderClock.isOpen(day: day, now: PillieClock.now)
    }

    #if DEBUG
    /// Seeds a fresh pill pack whose recent due actions are all taken, producing an
    /// unbroken Streak well past the pill threshold so the Home Review Prompt's Sentiment
    /// Gate card (#133) surfaces for simulator QA. Replaces existing packs/days and clears
    /// permanent suppression. DEBUG-only QA shortcut — never compiled into release.
    func seedReviewPromptEligibleStreak(days: Int = 6) {
        try? modelContext.delete(model: PillDay.self)
        try? modelContext.delete(model: PillPack.self)

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: PillieClock.now)
        let startDate = calendar.date(byAdding: .day, value: -days, to: today) ?? today

        let pack = PillPack(
            method: .pill,
            pillRegimen: .twentyOneSeven,
            startDate: startDate,
            packNumber: 1
        )
        modelContext.insert(pack)
        try? modelContext.save()
        refreshPacks()
        rebuildReadIndexes()

        // Mark every due action from the pack start through today taken.
        for dayOffset in stride(from: days, through: 0, by: -1) {
            guard let date = calendar.date(byAdding: .day, value: -dayOffset, to: today) else { continue }
            markActionAsTaken(on: date)
        }

        // Clear the full suppression lifecycle so the card reliably surfaces for QA.
        reviewPromptPermanentlySuppressed = false
        reviewPromptLastSoftDismissal = nil
        reviewPromptSoftDismissalCount = 0
        try? modelContext.save()
        refreshPacks()
        rebuildReadIndexes()
    }

    /// Starts a fresh 21 + 7 patch or ring routine on `cycleDay` today, like onboarding, but as an
    /// established routine: no start-day grace, so an untaken task past its reminder reads late.
    func seedRoutineDay(method: ContraceptiveMethod, cycleDay: Int) {
        // Seed as the same method so the earlier tasks are backfilled as logged.
        activePack?.method = method
        contraceptiveMethod = method
        resetAndStartFresh(method: method, regimen: .twentyOneSeven, customRegimen: nil, cycleDay: cycleDay, anchorDay: liveDoseDay)
        activePack?.startedAt = nil
        persist()
        rebuildReadIndexes()
        protocolChangeVersion &+= 1
    }

    /// Replaces the live pack with a DEBUG history plan (missed days, finished
    /// pack, marketing calendar). Sets `appActivatedDate` to the pack start so
    /// unmarked past due days resolve as missed instead of no-data.
    func replacePack(with plan: DebugPackHistoryPlan) {
        replacePacks(with: [plan])
    }

    /// Replaces every pack with the given plans, oldest first; the last one is live.
    /// A plan's `firstLiveDaysAgo` marks the days before it as backfilled before Pillie.
    func replacePacks(with plans: [DebugPackHistoryPlan]) {
        try? modelContext.delete(model: PillDay.self)
        try? modelContext.delete(model: PillPack.self)

        let calendar = Calendar.current
        let today = calendar.startOfDay(for: PillieClock.now)
        var earliestStart = today

        for (index, plan) in plans.enumerated() {
            let startDate = calendar.date(byAdding: .day, value: -plan.startDaysAgo, to: today) ?? today
            earliestStart = min(earliestStart, startDate)
            let pack = PillPack(
                method: .pill,
                pillRegimen: .twentyOneSeven,
                startDate: startDate,
                packNumber: index + 1
            )
            pack.isCurrent = index == plans.count - 1
            pack.firstLiveDay = plan.firstLiveDaysAgo.flatMap {
                calendar.date(byAdding: .day, value: -$0, to: today)
            }
            modelContext.insert(pack)

            for (offset, status) in plan.pastStatuses.enumerated() {
                guard let date = calendar.date(byAdding: .day, value: offset, to: startDate) else { continue }
                let action: PillDay.ActionType = status == .breakDay ? .pillBreak : .pillActive
                let day = PillDay(date: date, status: status, actionType: action, pack: pack)
                // Logged in Pillie on the day, so History shows when: near the reminder, never the same minute twice running.
                if status == .taken, pack.firstLiveDay.map({ date >= calendar.startOfDay(for: $0) }) ?? true {
                    let drift = Self.debugCheckInDrift[offset % Self.debugCheckInDrift.count]
                    day.takenAt = calendar.date(
                        bySettingHour: reminderHour,
                        minute: reminderMinute,
                        second: 0,
                        of: date
                    ).flatMap { calendar.date(byAdding: .minute, value: drift, to: $0) }
                }
                modelContext.insert(day)
            }
        }

        appActivatedDate = earliestStart
        try? modelContext.save()
        refreshPacks()
        rebuildReadIndexes()
        protocolChangeVersion &+= 1
    }

    /// Minutes either side of the reminder that seeded check-ins land on.
    private static let debugCheckInDrift = [-7, 3, 12, -2, 5, 26, 1, -11, 8, 0, 14, -4, 2, 41]
    #endif

    // MARK: - Preview

    static let previewContainer: ModelContainer = {
        let schema = Schema([PillPack.self, PillDay.self])
        let config = ModelConfiguration(isStoredInMemoryOnly: true)
        do {
            return try ModelContainer(for: schema, configurations: [config])
        } catch {
            fatalError("Preview store failed to open: \(error)")
        }
    }()

    static func previewStore() -> PillStore {
        let container = previewContainer
        let context = container.mainContext

        // Clear any stale data from previous preview runs
        try? context.delete(model: PillDay.self)
        try? context.delete(model: PillPack.self)

        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())
        let startDate = cal.date(byAdding: .day, value: -15, to: today) ?? today

        let pack = PillPack(
            method: .pill,
            pillRegimen: .twentyOneSeven,
            startDate: startDate,
            packNumber: 2
        )
        context.insert(pack)

        for i in 0..<15 {
            guard let date = cal.date(byAdding: .day, value: i, to: startDate) else { continue }
            let status: PillDay.Status = (i == 5 || i == 10) ? .missed : .taken
            let action: PillDay.ActionType = i < 21 ? .pillActive : .pillBreak
            context.insert(PillDay(date: date, status: status, actionType: action, pack: pack))
        }
        for i in 16..<28 {
            guard let date = cal.date(byAdding: .day, value: i, to: startDate) else { continue }
            let status: PillDay.Status = i >= 21 ? .breakDay : .upcoming
            let action: PillDay.ActionType = i >= 21 ? .pillBreak : .pillActive
            context.insert(PillDay(date: date, status: status, actionType: action, pack: pack))
        }

        try? context.save()
        let store = PillStore(modelContext: context)
        store._containerRef = container
        return store
    }

    // MARK: - Internal Helpers

    private static func fetchPacks(context: ModelContext) -> [PillPack] {
        let descriptor = FetchDescriptor<PillPack>(sortBy: [SortDescriptor(\.packNumber, order: .forward)])
        return (try? context.fetch(descriptor)) ?? []
    }

    private static func isValidPersistedDate(_ date: Date) -> Bool {
        let epoch = date.timeIntervalSince1970
        return epoch.isFinite && epoch >= minimumSupportedEpoch && epoch <= maximumSupportedEpoch
    }

    private static func validatedDate(_ date: Date, fallback: Date) -> Date {
        isValidPersistedDate(date) ? date : fallback
    }

    private func startOfDaySafe(_ date: Date, fallback: Date = Date()) -> Date {
        let validated = Self.validatedDate(date, fallback: fallback)
        return Calendar.current.startOfDay(for: validated)
    }

    private static func sanitizePersistedDataIfNeeded(context: ModelContext, packs: [PillPack]) {
        let calendar = Calendar.current
        let today = PillieClock.today
        var didMutate = false

        for pack in packs {
            let sanitizedStart = calendar.startOfDay(for: validatedDate(pack.startDate, fallback: today))
            if pack.startDate != sanitizedStart {
                pack.startDate = sanitizedStart
                didMutate = true
            }
            let normalizedAnchor = PillPack.normalizedCycleDayAnchorIndex(pack.cycleDayAnchorIndex, cycleLength: pack.cycleLength)
            if pack.cycleDayAnchorIndex != normalizedAnchor {
                pack.cycleDayAnchorIndex = normalizedAnchor
                didMutate = true
            }
        }

        let dayDescriptor = FetchDescriptor<PillDay>()
        let allDays = (try? context.fetch(dayDescriptor)) ?? []
        for day in allDays {
            let fallback = day.pack.map { calendar.startOfDay(for: validatedDate($0.startDate, fallback: today)) } ?? today
            let sanitizedDay = calendar.startOfDay(for: validatedDate(day.date, fallback: fallback))
            if day.date != sanitizedDay {
                day.date = sanitizedDay
                didMutate = true
            }
            // Cycle-day adjustment builds from older releases could persist
            // no-action break records as completed. Repair that invalid state
            // once so raw-record consumers agree with the schedule snapshot.
            if day.actionType.isBreakType, !day.actionType.requiresUserAction, day.status == .taken {
                day.status = .breakDay
                didMutate = true
            }
        }

        if didMutate {
            try? context.save()
        }
    }

    private func refreshPacks() {
        packs = Self.fetchPacks(context: modelContext)
        rebuildReadIndexes()
    }

    private func rebuildReadIndexes() {
        rebuildPackTimeline()
        rebuildDayRecordIndex()
        snapshotCacheByPackID.removeAll(keepingCapacity: true)
        snapshotGeneration &+= 1
    }

    private func rebuildPackTimeline() {
        let entries = packs.map {
            PackTimelineEntry(
                pack: $0,
                startEpochDay: epochDay(for: startOfDaySafe($0.startDate)),
                packNumber: $0.packNumber
            )
        }

        packTimeline = entries.sorted {
            if $0.startEpochDay == $1.startEpochDay {
                return $0.packNumber < $1.packNumber
            }
            return $0.startEpochDay < $1.startEpochDay
        }
    }

    private func rebuildDayRecordIndex() {
        var index: [UUID: [Int: PillDay]] = [:]

        for pack in packs {
            var dayMap: [Int: PillDay] = [:]
            for day in pack.days {
                let safeDay = startOfDaySafe(day.date, fallback: pack.startDate)
                let key = epochDay(for: safeDay)
                dayMap[key] = day
            }
            index[pack.id] = dayMap
        }

        dayRecordIndexByPackID = index
    }

    private func dayRecord(forPackID packID: UUID, epochDay: Int) -> PillDay? {
        dayRecordIndexByPackID[packID]?[epochDay]
    }

    private func existingDayRecord(in pack: PillPack, day: Date, epochDay: Int) -> PillDay? {
        dayRecord(forPackID: pack.id, epochDay: epochDay)
            ?? pack.days.first(where: {
                Calendar.current.isDate(Self.validatedDate($0.date, fallback: day), inSameDayAs: day)
            })
    }

    /// Every write sets `caughtUpAt`, `takenAt` and `checkIn`, so a log or a History correction
    /// clears an earlier catch-up or check-in time. The missed dose answer stays.
    private func upsertDayRecord(
        in pack: PillPack,
        day: Date,
        status: PillDay.Status,
        actionType: PillDay.ActionType,
        caughtUpAt: Date? = nil,
        takenAt: Date? = nil,
        checkIn: DoseCheckIn? = nil
    ) {
        let dayEpoch = epochDay(for: day)
        if let existing = existingDayRecord(in: pack, day: day, epochDay: dayEpoch) {
            existing.date = day
            existing.status = status
            existing.actionType = actionType
            existing.caughtUpAt = caughtUpAt
            existing.takenAt = takenAt
            existing.checkIn = checkIn
            index(dayRecord: existing, forPackID: pack.id, epochDay: dayEpoch)
        } else {
            let newDay = PillDay(
                date: day,
                status: status,
                actionType: actionType,
                pack: pack
            )
            newDay.caughtUpAt = caughtUpAt
            newDay.takenAt = takenAt
            newDay.checkIn = checkIn
            modelContext.insert(newDay)
            index(dayRecord: newDay, forPackID: pack.id, epochDay: dayEpoch)
        }
        noteDayRecordChange(packID: pack.id, epochDay: dayEpoch)
    }

    private func deleteDayRecord(in pack: PillPack, day: Date) {
        let dayEpoch = epochDay(for: day)
        guard let existing = existingDayRecord(in: pack, day: day, epochDay: dayEpoch) else { return }
        modelContext.delete(existing)
        removeDayRecordIndex(forPackID: pack.id, epochDay: dayEpoch)
        noteDayRecordChange(packID: pack.id, epochDay: dayEpoch)
    }

    private func noteDayRecordChange(packID: UUID, epochDay: Int) {
        invalidateSnapshotCache(forPackID: packID, epochDay: epochDay)
        dayRecordsRevision &+= 1
        scheduleStoreCommit()
    }

    private func index(dayRecord: PillDay, forPackID packID: UUID, epochDay: Int) {
        var packIndex = dayRecordIndexByPackID[packID] ?? [:]
        packIndex[epochDay] = dayRecord
        dayRecordIndexByPackID[packID] = packIndex
    }

    private func removeDayRecordIndex(forPackID packID: UUID, epochDay: Int) {
        guard var packIndex = dayRecordIndexByPackID[packID] else { return }
        packIndex.removeValue(forKey: epochDay)
        dayRecordIndexByPackID[packID] = packIndex
    }

    private func invalidateAllSnapshotCaches() {
        snapshotCacheByPackID.removeAll(keepingCapacity: true)
        snapshotGeneration &+= 1
    }

    private func invalidateSnapshotCache(forPackID packID: UUID, epochDay: Int) {
        snapshotGeneration &+= 1
        guard var packCache = snapshotCacheByPackID[packID] else { return }
        // A patch or ring task decides whether the wearing days after it are worn.
        if packs.first(where: { $0.id == packID })?.method != .pill {
            packCache.removeAll(keepingCapacity: true)
        }
        packCache.removeValue(forKey: epochDay)
        snapshotCacheByPackID[packID] = packCache
    }

    private func cache(snapshot: PillScheduleSnapshot, forPackID packID: UUID, epochDay: Int) {
        var packCache = snapshotCacheByPackID[packID] ?? [:]
        if packCache.count >= Self.snapshotCacheLimitPerPack {
            packCache.removeAll(keepingCapacity: true)
        }
        packCache[epochDay] = snapshot
        snapshotCacheByPackID[packID] = packCache
    }

    private func pack(for date: Date) -> PillPack? {
        guard !packTimeline.isEmpty else { return nil }
        let dayEpoch = epochDay(for: startOfDaySafe(date))
        guard let earliest = packTimeline.first, dayEpoch >= earliest.startEpochDay else {
            return nil
        }
        // The current pack owns every day from its start, even after a cycle-day
        // edit moved that start before an older pack's.
        if let current = activePack, dayEpoch >= epochDay(for: startOfDaySafe(current.startDate)) {
            return current
        }

        var low = 0
        var high = packTimeline.count - 1
        var bestMatch = 0

        while low <= high {
            let mid = (low + high) / 2
            let candidate = packTimeline[mid]

            if candidate.startEpochDay <= dayEpoch {
                bestMatch = mid
                low = mid + 1
            } else {
                high = mid - 1
            }
        }

        return packTimeline[bestMatch].pack
    }

    private func scheduleSnapshot(for date: Date, in pack: PillPack) -> PillScheduleSnapshot? {
        let day = startOfDaySafe(date)
        let dayEpoch = epochDay(for: day)

        if let cached = snapshotCacheByPackID[pack.id]?[dayEpoch] {
            return cached
        }

        let due = DoseScheduleEngine.dueAction(on: day, pack: pack)
        let dayRecord = dayRecord(forPackID: pack.id, epochDay: dayEpoch)
        let actionType = dayRecord?.actionType ?? due?.type

        let isBeforeActivation: Bool = {
            guard let activation = appActivatedDate else { return false }
            return day < startOfDaySafe(activation, fallback: day)
        }()

        // A pack models exactly one cycle. Past days beyond its end (the gap between
        // finishing a cycle and tapping Start New Pack/Cycle) had nothing genuinely
        // due — the schedule engine only wraps them as a forward-looking prediction —
        // so without an explicit record they carry no tracking data. Future days keep
        // the wrapped prediction.
        let isPastCycleEndGap = day < today
            && pack.elapsedCycleDays(on: day, calendar: Calendar.current) >= pack.cycleLength
        let hasNoTrackingContext = isBeforeActivation || isPastCycleEndGap

        let resolvedStatus: PillDay.Status?
        if let record = dayRecord, let recorded = Self.recordedStatus(record.status, actionType: actionType) {
            resolvedStatus = recorded
        } else if let due {
            resolvedStatus = scheduledStatus(for: due.type, on: day, hasNoTrackingContext: hasNoTrackingContext)
        } else {
            resolvedStatus = nil
        }

        var snapshot = PillScheduleSnapshot(
            date: day,
            pack: pack,
            cycleDayIndex: pack.cycleDayIndex(on: day, calendar: Calendar.current),
            dueAction: due,
            status: resolvedStatus,
            actionType: actionType
        )
        if due?.type.isPassiveActive == true {
            snapshot.isLapsedWear = isLapsedWear(on: day, cycleDay: snapshot.cycleDayIndex + 1, pack: pack)
        }

        cache(snapshot: snapshot, forPackID: pack.id, epochDay: dayEpoch)
        return snapshot
    }

    /// Whether a wearing day follows a put-on that never happened as far as Pillie
    /// knows: the task that put this patch or ring on was missed and not yet logged
    /// late by this day, or she marked it as a break.
    private func isLapsedWear(on day: Date, cycleDay: Int, pack: PillPack) -> Bool {
        guard let method = RoutineDialMethod(pack.method),
              let putOnDay = (1...cycleDay).last(where: { RoutineDialDay.day($0, method: method).task == .putOn }),
              let taskDate = Calendar.current.date(byAdding: .day, value: putOnDay - cycleDay, to: day),
              // A pack that began mid-cycle has no record of the put-on before it: assume it is on.
              pack.elapsedCycleDays(on: taskDate) >= 0,
              let task = scheduleSnapshot(for: taskDate, in: pack) else { return false }
        switch task.status {
        case .breakDay:
            return true
        case .missed:
            guard let caughtUpAt = dayRecord(forPackID: pack.id, epochDay: epochDay(for: taskDate))?.caughtUpAt else {
                return true
            }
            return day < reminderClock.liveDay(at: caughtUpAt)
        case .taken, .upcoming, .noData, nil:
            return false
        }
    }

    /// The status a stored record pins, or nil when the schedule decides.
    /// Older builds could persist `.taken` for a break record, which rendered
    /// the no-action day green; the action semantic is authoritative, so a
    /// no-pill break always reads as a break. A sugar pill reads taken once
    /// logged and is otherwise a break, never a miss.
    private static func recordedStatus(_ status: PillDay.Status, actionType: PillDay.ActionType?) -> PillDay.Status? {
        guard let actionType, actionType.isBreakType else {
            return status == .upcoming ? nil : status
        }
        guard actionType.requiresUserAction else { return .breakDay }
        switch status {
        case .taken: return .taken
        case .upcoming: return nil
        case .missed, .breakDay, .noData: return .breakDay
        }
    }

    /// The status of a day with no deciding record. A sugar pill is due while
    /// its dose window is open and closes as a break day, never as missed.
    private func scheduledStatus(
        for type: PillDay.ActionType,
        on day: Date,
        hasNoTrackingContext: Bool
    ) -> PillDay.Status {
        if type.isBreakType && !type.requiresUserAction {
            return hasNoTrackingContext ? .noData : .breakDay
        }
        if type.isPassiveActive {
            return hasNoTrackingContext ? .noData : (isDoseWindowOpen(for: day) ? .upcoming : .taken)
        }
        if isDoseWindowOpen(for: day) { return .upcoming }
        if hasNoTrackingContext { return .noData }
        return type.isBreakType ? .breakDay : .missed
    }

    /// The run of completed tasks, as `currentStreak` counted before wearing days
    /// joined it. The Home Review Prompt's thresholds are written in tasks.
    var completedTaskStreak: Int {
        taskStreak(from: today)
    }

    private func taskStreak(from day: Date) -> Int {
        guard let routine = activePack?.method else { return 0 }
        let resetCutoff = streakResetDate.map { Calendar.current.startOfDay(for: $0) }
        let carried = streakCarry?.tasks ?? 0
        var streak = 0
        for snapshot in dueSnapshotsBackwards(from: day, routine: routine) {
            if let resetCutoff, snapshot.date < resetCutoff { return streak + carried }
            if streak == 0, snapshot.date == startOfDaySafe(day), snapshot.status == .upcoming { continue }
            guard snapshot.countsTowardAdherence else { continue }
            guard snapshot.status == .taken else { return streak }
            streak += 1
        }
        return streak + carried
    }

    /// Adherence-enforcing days from `date` backwards, each read from the pack that owns
    /// it, so the walk crosses into earlier packs. It ends before the first pack or where
    /// a pack of another method takes over: a method switch starts a new routine.
    private func dueSnapshotsBackwards(from date: Date, routine: ContraceptiveMethod) -> some Sequence<PillScheduleSnapshot> {
        let calendar = Calendar.current
        return sequence(first: calendar.startOfDay(for: date)) { calendar.date(byAdding: .day, value: -1, to: $0) }
            .lazy
            .map { self.scheduleSnapshot(for: $0) }
            .prefix { $0?.pack.method == routine }
            .compactMap { $0 }
            .filter { $0.dueAction?.type.enforcesAdherence == true }
    }

    private func epochDay(for date: Date) -> Int {
        Int(startOfDaySafe(date).timeIntervalSince1970)
    }

    private func persist() {
        try? modelContext.save()
    }

    private func scheduleStoreCommit() {
        // Keep taps responsive by committing persistence after immediate UI updates.
        DispatchQueue.main.async { [weak self] in
            self?.persist()
        }
    }

    private func scheduleNotificationResync(reason: String = "dose-toggle") {
        // Defer expensive reminder recomputation off the immediate tap frame.
        DispatchQueue.main.async { [weak self] in
            guard let self else { return }
            NotificationManager.shared.requestReschedule(from: self, reason: reason)
        }
    }

    private func cycleLengthFor(
        method: ContraceptiveMethod,
        regimen: PillPack.PillRegimenPreset,
        customRegimen: PackRegimen?
    ) -> Int {
        switch method {
        case .pill:
            return regimen.resolvedRegimen(custom: customRegimen).totalDays
        case .patch, .ring:
            return 28
        }
    }

    private static func normalizedAutoReminderInterval(_ value: Int) -> Int {
        autoReminderIntervalOptions.contains(value) ? value : FollowUpDefaults.calm.intervalMinutes
    }

    private static func normalizedAutoReminderRetryLimit(_ value: Int) -> Int {
        autoReminderRetryLimitOptions.contains(value) ? value : FollowUpDefaults.calm.retryLimit
    }

    private static func normalizedRefillReminderThreshold(_ value: Int) -> Int {
        refillReminderThresholdOptions.contains(value) ? value : 5
    }

    private static func normalizedPatchRestockReminderThreshold(_ value: Int) -> Int {
        patchRestockReminderThresholdOptions.contains(value) ? value : 1
    }
}
